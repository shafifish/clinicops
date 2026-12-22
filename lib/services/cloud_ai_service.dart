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
  })  : _client = client ?? http.Client(),
        _ownsClient = client == null;

  final Uri endpoint;
  final IdTokenProvider idToken;
  final Duration timeout;
  final http.Client _client;
  final bool _ownsClient;

  /// Closes the HTTP client, but only if this service created it. A client
  /// that was passed in belongs to the caller. The app keeps one service for
  /// its whole run, so this matters mainly for tests and for any code that
  /// creates a service for a short time. Calling it twice is safe.
  void close() {
    if (_ownsClient) _client.close();
  }

  static final _hostPattern = RegExp(r'^[A-Za-z0-9]([A-Za-z0-9.-]*[A-Za-z0-9])?$');
  static final _namePattern = RegExp(r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?$');

  /// Address of the function in the Firebase Local Emulator Suite. The
  /// [projectId] must be the same one the emulator was started with.
  ///
  /// The values come from a run setting, so they are checked first. [host]
  /// must be a plain host name or IPv4 address such as 127.0.0.1 or 10.0.2.2:
  /// no "http://", no port and no path. Throws [ArgumentError] otherwise, so a
  /// typo fails at start-up with a clear message and not as a vague network
  /// error later.
  static Uri emulatorEndpoint({
    required String host,
    required String projectId,
    int port = 5001,
    String region = 'us-central1',
  }) {
    if (!_hostPattern.hasMatch(host)) {
      throw ArgumentError.value(
        host,
        'host',
        'Use a host name or IPv4 address such as 127.0.0.1 '
            '(no http://, port or path)',
      );
    }
    if (port < 1 || port > 65535) {
      throw ArgumentError.value(port, 'port', 'Must be from 1 to 65535');
    }
    if (!_namePattern.hasMatch(projectId)) {
      throw ArgumentError.value(projectId, 'projectId', 'Not a valid project id');
    }
    if (!_namePattern.hasMatch(region)) {
      throw ArgumentError.value(region, 'region', 'Not a valid region');
    }
    return Uri(
      scheme: 'http',
      host: host,
      port: port,
      pathSegments: [projectId, region, 'generateAiDraft'],
    );
  }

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
