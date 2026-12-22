import 'package:clinicops/domain/ai/ai_draft.dart';
import 'package:clinicops/domain/ai/ai_payload.dart';
import 'package:clinicops/domain/ai/ai_payload_builder.dart';
import 'package:clinicops/domain/ai/reply_checker.dart';
import 'package:clinicops/domain/report/report.dart';
import 'package:flutter_test/flutter_test.dart';

AiPayload payload([AiLanguage lang = AiLanguage.english]) =>
    const AiPayloadBuilder().build(
      kind: ReportKind.daily,
      date: DateTime(2026, 11, 14),
      language: lang,
      stock: [
        {'medicine': 'Loratadine 10mg', 'expected': 20, 'counted': 22}
      ],
      tasks: [
        {'title': 'Recount ORS', 'status': 'Pending', 'due': '2026-11-12', 'priority': 'High'}
      ],
    );

// A fuller day: 10 stock rows, 1 activity, 1 task. The largest section is 10
// but the total is 12, so a check that used the total would let 12 through.
// No number in the data is 12 or 13 (the date is 14 Nov).
AiPayload bigPayload() => const AiPayloadBuilder().build(
      kind: ReportKind.daily,
      date: DateTime(2026, 11, 14),
      language: AiLanguage.english,
      stock: [
        for (var i = 0; i < 10; i++)
          {
            'medicine': 'Medicine ${String.fromCharCode(65 + i)}',
            'expected': 100 + i * 10,
            'counted': 100 + i * 10,
            'difference': 0,
          },
      ],
      activities: [
        {'time': '09:15', 'type': 'Delivery', 'description': 'Boxes checked'}
      ],
      tasks: [
        {'title': 'Recount ORS', 'status': 'Pending', 'due': '2026-11-18', 'priority': 'High'}
      ],
    );

// A normal clinic day: 20 stock rows, 5 activities, 10 tasks (total 35, largest
// 20). The Paracetamol record says 48; a reply claiming 30 must be rejected.
AiPayload normalDayPayload() => const AiPayloadBuilder().build(
      kind: ReportKind.daily,
      date: DateTime(2026, 11, 14),
      language: AiLanguage.english,
      stock: [
        for (var i = 0; i < 20; i++)
          {
            'medicine': i == 0 ? 'Paracetamol' : 'Medicine ${i}x',
            'expected': i == 0 ? 48 : 100 + i,
            'counted': i == 0 ? 48 : 100 + i,
            'difference': 0,
          },
      ],
      activities: [
        for (var i = 0; i < 5; i++)
          {'time': '09:15', 'type': 'Delivery', 'description': 'Boxes checked'},
      ],
      tasks: [
        for (var i = 0; i < 10; i++)
          {'title': 'Recount ORS', 'status': 'Pending', 'due': '2026-11-18', 'priority': 'High'},
      ],
    );

void main() {
  const checker = ReplyChecker();

  // UT-21
  test('UT-21 empty reply is rejected', () {
    expect(checker.check('   ', payload()).isOk, isFalse);
  });

  test('UT-21 reply missing an expected section is rejected', () {
    final r = checker.check('Stock: Loratadine 10mg expected 20, counted 22.', payload());
    expect(r.isOk, isFalse);
    expect(r.problems.single, contains('Tasks'));
  });

  test('UT-21 valid reply passes', () {
    const reply = 'Daily report 14 Nov 2026\n'
        'Stock: Loratadine 10mg expected 20, counted 22.\n'
        'Tasks: Recount ORS is pending, due 12 Nov.';
    expect(checker.check(reply, payload()).isOk, isTrue);
  });

  test('NFR4 invented quantity is rejected', () {
    const reply = 'Stock: Loratadine 10mg expected 20, counted 25.\nTasks: Recount ORS.';
    final r = checker.check(reply, payload());
    expect(r.isOk, isFalse);
    expect(r.problems.join(), contains('25'));
  });

  test('counting the rows is allowed, other invented numbers are not', () {
    // the payload has 1 stock row and 1 task, so the largest section is 1;
    // 2 and 3 are not in the data
    const counted = 'Stock: Loratadine 10mg expected 20, counted 22.\n'
        'Tasks: Recount ORS. 1 item in total.';
    expect(checker.check(counted, payload()).isOk, isTrue);
    const invented = 'Stock: Loratadine 10mg expected 20, counted 22.\n'
        'Tasks: Recount ORS. 3 items in total.';
    expect(checker.check(invented, payload()).isOk, isFalse);
  });

  test('row-count ceiling is the largest section, not the total', () {
    final big = bigPayload();
    expect(ReplyChecker.rowCeiling(big), 10); // the total would be 12
    const base = 'Stock: Ten medicines were counted, none different.\n'
        'Activities: Delivery at 09:15.\n'
        'Tasks: Recount ORS is pending.\n';
    expect(checker.check('${base}There are 10 stock rows.', big).isOk, isTrue);
    final r = checker.check('${base}There are 12 items in total.', big);
    expect(r.isOk, isFalse);
    expect(r.problems.join(), contains('12'));
  });

  test('a normal day: invented quantity 30 is rejected, counting 20 rows is fine', () {
    final day = normalDayPayload();
    expect(ReplyChecker.rowCeiling(day), 20); // the total would be 35
    const base = 'Stock: Paracetamol expected 48, counted 48.\n'
        'Activities: Delivery at 09:15.\n'
        'Tasks: Recount ORS is pending.\n';
    expect(checker.check('${base}20 stock rows were counted.', day).isOk, isTrue);
    final r = checker.check(base.replaceFirst('counted 48', 'counted 30'), day);
    expect(r.isOk, isFalse);
    expect(r.problems.join(), contains('30'));
  });

  test('row-count ceiling for the small payload is 1', () {
    expect(ReplyChecker.rowCeiling(payload()), 1);
  });

  test('list numbering is not treated as a quantity', () {
    const reply = '1. Stock: Loratadine 10mg expected 20, counted 22.\n2. Tasks: Recount ORS.';
    expect(checker.check(reply, payload()).isOk, isTrue);
  });

  test('Bahasa Malaysia headings are used for ms drafts', () {
    const reply = 'Stok: Loratadine 10mg dijangka 20, dikira 22.\nTugasan: Kira semula ORS.';
    expect(checker.check(reply, payload(AiLanguage.bahasaMalaysia)).isOk, isTrue);
    expect(checker.check('Stock: 20 22\nTasks: x', payload(AiLanguage.bahasaMalaysia)).isOk, isFalse);
  });
}
