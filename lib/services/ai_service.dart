import '../domain/ai/ai_payload.dart';

class AiServiceException implements Exception {
  AiServiceException(this.message);
  final String message;
  @override
  String toString() => 'AiServiceException: $message';
}

/// The app talks to this interface only. The real version calls the Cloud
/// Function (never Gemini directly, NFR6). Returns the reply text.
abstract class AiService {
  Future<String> generate(AiPayload payload);
}
