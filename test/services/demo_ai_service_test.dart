import 'package:clinicops/domain/ai/ai_draft.dart';
import 'package:clinicops/domain/ai/ai_payload_builder.dart';
import 'package:clinicops/domain/ai/reply_checker.dart';
import 'package:clinicops/domain/report/report.dart';
import 'package:clinicops/services/demo_ai_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = DemoAiService(delay: Duration.zero);
  const builder = AiPayloadBuilder();
  const checker = ReplyChecker();

  final stock = <Map<String, Object?>>[
    {'medicine': 'Paracetamol 500mg', 'expected': 50, 'counted': 48, 'difference': -2},
    {'medicine': 'ORS sachet', 'expected': 75},
  ];
  final activities = <Map<String, Object?>>[
    {'time': '09:15', 'type': 'Delivery', 'description': 'Boxes checked in.'},
  ];
  final tasks = <Map<String, Object?>>[
    {'title': 'Recount ORS', 'status': 'Pending', 'due': '2026-11-12', 'priority': 'High'},
  ];

  for (final language in AiLanguage.values) {
    test('daily text passes the reply check (${language.code})', () async {
      final payload = builder.build(
        kind: ReportKind.daily,
        date: DateTime(2026, 11, 14),
        language: language,
        stock: stock,
        activities: activities,
        tasks: tasks,
      );
      final text = await service.generate(payload);
      expect(checker.check(text, payload).isOk, isTrue, reason: text);
    });

    test('handover text passes the reply check (${language.code})', () async {
      final payload = builder.build(
        kind: ReportKind.handover,
        date: DateTime(2026, 11, 14),
        language: language,
        stock: [stock.first],
        tasks: tasks,
        note: 'Fridge checked at 11',
      );
      final text = await service.generate(payload);
      expect(checker.check(text, payload).isOk, isTrue, reason: text);
    });
  }

  test('Malay text uses the Malay headings', () async {
    final payload = builder.build(
      kind: ReportKind.daily,
      date: DateTime(2026, 11, 14),
      language: AiLanguage.bahasaMalaysia,
      stock: stock,
      activities: activities,
      tasks: tasks,
    );
    final text = await service.generate(payload);
    expect(text, contains('Stok'));
    expect(text, contains('Aktiviti'));
    expect(text, contains('Tugasan'));
  });

  test('it never adds a number that is not in the records', () async {
    final payload = builder.build(
      kind: ReportKind.daily,
      date: DateTime(2026, 11, 14),
      language: AiLanguage.english,
      stock: stock,
    );
    final text = await service.generate(payload);
    expect(checker.unsupportedNumbers(text, payload), isEmpty);
  });
}
