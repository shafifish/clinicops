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
    // the payload has 2 rows (1 stock, 1 task); 2 and 3 are not in the data
    const counted = 'Stock: Loratadine 10mg expected 20, counted 22.\n'
        'Tasks: Recount ORS. 2 items in total.';
    expect(checker.check(counted, payload()).isOk, isTrue);
    const invented = 'Stock: Loratadine 10mg expected 20, counted 22.\n'
        'Tasks: Recount ORS. 3 items in total.';
    expect(checker.check(invented, payload()).isOk, isFalse);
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
