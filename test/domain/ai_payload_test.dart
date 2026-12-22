import 'package:clinicops/domain/ai/ai_draft.dart';
import 'package:clinicops/domain/ai/ai_payload_builder.dart';
import 'package:clinicops/domain/report/report.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const builder = AiPayloadBuilder();

  // UT-20
  test('UT-20 payload keeps only allowed fields', () {
    final p = builder.build(
      kind: ReportKind.daily,
      date: DateTime(2026, 11, 14),
      language: AiLanguage.english,
      stock: [
        {
          'medicine': 'Paracetamol 500mg',
          'expected': 50,
          'counted': 48,
          'author': 'Siti',
          'email': 'siti@x.com',
        },
      ],
      activities: [
        {
          'time': '09:15',
          'type': 'Delivery',
          'description': 'Boxes checked',
          'author': 'Siti',
          'uid': 'u1',
        },
      ],
      tasks: [
        {
          'title': 'Recount ORS',
          'status': 'Pending',
          'due': DateTime(2026, 11, 12),
          'priority': 'High',
          'assignee': 'Siti',
        },
      ],
    );
    final json = p.toJson().toString();
    expect(json.contains('author'), isFalse);
    expect(json.contains('email'), isFalse);
    expect(json.contains('uid'), isFalse);
    expect(json.contains('assignee'), isFalse);
    expect(json.contains('siti'), isFalse);
    expect(json.contains('Siti'), isFalse);
    expect(p.stock.first.keys, ['medicine', 'expected', 'counted']);
    expect(p.tasks.first['due'], '2026-11-12');
  });

  test('long text is clipped', () {
    final p = builder.build(
      kind: ReportKind.handover,
      date: DateTime(2026, 11, 14),
      language: AiLanguage.english,
      note: 'a' * 900,
    );
    expect(p.note!.length, AiPayloadBuilder.maxTextLength);
  });

  test('empty payload is detected (no AI request, FR11/FR12)', () {
    final p = builder.build(
      kind: ReportKind.handover,
      date: DateTime(2026, 11, 14),
      language: AiLanguage.english,
      note: '   ',
    );
    expect(p.isEmpty, isTrue);
  });

  test('difference is passed through when the app supplies it', () {
    final p = builder.build(
      kind: ReportKind.daily,
      date: DateTime(2026, 11, 14),
      language: AiLanguage.english,
      stock: [
        {
          'medicine': 'Loratadine 10mg',
          'expected': 20,
          'counted': 22,
          'difference': 2,
        },
      ],
    );
    expect(p.stock.first['difference'], 2);
  });
}
