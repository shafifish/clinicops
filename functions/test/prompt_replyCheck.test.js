'use strict';
const test = require('node:test');
const assert = require('node:assert');
const { validatePayload } = require('../src/validatePayload');
const { buildPrompt, isNoteOnly } = require('../src/prompt');
const { checkReply, rowCeiling } = require('../src/replyCheck');
const { dailyPayload, bigDailyPayload, GOOD_DAILY } = require('./helpers');

const p = () => validatePayload(dailyPayload()).payload;

test('prompt carries the rules, headings and data but no private fields', () => {
  const t = buildPrompt(p());
  for (const s of ['Write in English', 'Do not calculate anything', 'Do not give medical advice', 'Stock, Activities, Tasks', 'Loratadine 10mg']) {
    assert.ok(t.includes(s), s);
  }
  assert.ok(!t.includes('Siti'));
});

test('Bahasa Malaysia prompt uses Malay headings', () => {
  const t = buildPrompt(validatePayload({ ...dailyPayload(), language: 'ms' }).payload);
  assert.ok(t.includes('Bahasa Malaysia'));
  assert.ok(t.includes('Stok, Aktiviti, Tugasan'));
});

test('note-only handover switches to note improvement mode (FR12)', () => {
  const np = validatePayload({ kind: 'handover', date: '2026-11-14', language: 'en', note: 'ors recount not done pls' }).payload;
  assert.ok(isNoteOnly(np));
  assert.ok(buildPrompt(np).includes('Improve the wording'));
  assert.ok(checkReply('Please note the ORS recount is not done yet.', np).ok);
  assert.ok(!checkReply('The ORS recount of 30 boxes is not done.', np).ok); // invented number
});

test('good reply passes', () => {
  assert.deepStrictEqual(checkReply(GOOD_DAILY, p()), { ok: true, problems: [] });
});

test('empty reply, missing section and invented number are rejected', () => {
  assert.ok(!checkReply('  ', p()).ok);
  const noTasks = 'Stock\nexpected 20 counted 22 difference 2\nActivities\n09:15 Delivery';
  assert.ok(checkReply(noTasks, p()).problems.some((x) => x.includes('Tasks')));
  const invented = GOOD_DAILY.replace('counted 22', 'counted 25');
  assert.ok(checkReply(invented, p()).problems.some((x) => x.includes('25')));
});

test('list numbering is not treated as a quantity', () => {
  const r = GOOD_DAILY.replace('Stock\n', '1. Stock\n').replace('Activities\n', '2. Activities\n').replace('Tasks\n', '3. Tasks\n');
  assert.ok(checkReply(r, p()).ok);
});

test('counting the rows is allowed, other invented numbers are not (NFR4)', () => {
  // dailyPayload has 3 rows (1 stock, 1 activity, 1 task); 3 is not in the data
  assert.ok(checkReply(GOOD_DAILY + '\nThere are 3 items in total.', p()).ok);
  assert.ok(checkReply(GOOD_DAILY + '\nThere are 2 open tasks and 0 overdue.', p()).ok);
  const r = checkReply(GOOD_DAILY + '\nThere are 4 items in total.', p());
  assert.ok(!r.ok);
  assert.ok(r.problems.some((x) => x.includes('4')));
});

test('row-count ceiling is the total of all three sections, not the largest (NFR4)', () => {
  const big = validatePayload(bigDailyPayload()).payload;
  assert.strictEqual(rowCeiling(big), 12); // 10 + 1 + 1, the largest section is only 10
  const base = 'Stock\nTen medicines counted, none different.\nActivities\n09:15 Delivery.\nTasks\nRecount ORS is pending.';
  assert.ok(checkReply(base + '\nThere are 12 items in total.', big).ok); // 12 is above the largest section
  assert.ok(checkReply(base + '\nThere are 10 stock rows.', big).ok);
  const r = checkReply(base + '\nThere are 13 items in total.', big);
  assert.ok(!r.ok);
  assert.ok(r.problems.some((x) => x.includes('13')));
});

test('row-count ceiling for the small payload is 3', () => {
  assert.strictEqual(rowCeiling(p()), 3);
});
