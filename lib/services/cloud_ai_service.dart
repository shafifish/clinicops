import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/ai/ai_payload.dart';
import 'ai_service.dart';

/// Gives the signed-in user's ID token, or null when nobody is signed in.
typedef IdTokenProvider = Future<String?> Function();

/// Real AiService: calls the generateAiDraft Cloud Function. The app never
/// talks to Gemini directly and never holds the key (NFR6).
///
/// It speaks the callable-function web protocol directly (POST {"data": ...}
/// with the user's ID token), so it works on every platform the app builds
/// for and needs no extra Firebase plugin.
class CloudAiService implements AiService {
  CloudAiService({
    required this.endpoint,
    required this.idToken,
    http.Client? client,
    this.timeout = const Duration(seconds: 35),
  }) : _client = client ?? http.Client();

  final Uri endpoint;
  final IdTokenProvider idToken;
  final Duration timeout;
  final http.Client _client;

  /// Address of the function in the Firebase Local Emulator Suite. The
  /// [projectId] must be the same one the emulator was started with.
  static Uri emulatorEndpoint({
    required String host,
    required String projectId,
    int port = 5001,
    String region = 'us-central1',
  }) =>
      Uri.parse('http://$host:$port/$projectId/$region/generateAiDraft');

  @override
  Future<String> generate(AiPayload payload) async {
    final token = await idToken();
    if (token == null || token.isEmpty) {
      throw AiServiceException(_messageFor('unauthenticated'));
    }

    final http.Response response;
    try {
      response = await _client
          .post(
            endpoint,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'data': payload.toJson()}),
          )
          .timeout(timeout);
    } on TimeoutException {
      rethrow; // DraftController shows the "took too long" message (NFR11)
    } on Exception {
      throw AiServiceException(_messageFor(null));
    }

    final body = _decode(response.body);
    if (response.statusCode == 200 && body is Map) {
      final result = body['result'];
      if (result is Map && result['text'] is String) {
        return result['text'] as String;
      }
      throw AiServiceException('The AI service sent an unexpected reply.');
    }

    String? reason;
    if (body is Map && body['error'] is Map) {
      final error = body['error'] as Map;
      final details = error['details'];
      if (details is Map && details['reason'] is String) {
        reason = details['reason'] as String;
      }
    }
    throw AiServiceException(_messageFor(reason));
  }

  Object? _decode(String text) {
    try {
      return jsonDecode(text);
    } on FormatException {
      return null;
    }
  }

  /// Plain wording for staff. The server's reason is in error.details.reason.
  String _messageFor(String? reason) {
    switch (reason) {
      case 'ai-busy':
        return 'The AI is busy right now. Try again in a moment.';
      case 'limit-reached':
        return 'You have used all your AI requests for today.';
      case 'timeout':
        return 'The AI took too long. Try again.';
      case 'invalid-reply':
        return 'The AI reply could not be used because it did not match the '
            'records. Try again.';
      case 'unauthenticated':
        return 'Please sign in again.';
      case 'no-records':
        return 'There are no records to summarise.';
    }
    return 'The AI service could not be reached. Try again.';
  }
}
