import 'dart:async';

import 'package:clinicops/domain/ai/ai_payload.dart';
import 'package:clinicops/services/ai_service.dart';

class FakeAiService implements AiService {
  FakeAiService(this.reply);

  String reply;
  Object? error;
  Duration delay = Duration.zero;
  int calls = 0;
  AiPayload? lastPayload;

  @override
  Future<String> generate(AiPayload payload) async {
    calls++;
    lastPayload = payload;
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (error != null) throw error!;
    return reply;
  }
}
