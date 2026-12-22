'use strict';
const test = require('node:test');
const assert = require('node:assert');
const { validatePayload } = require('../src/validatePayload');
const { buildPrompt, isNoteOnly } = require('../src/prompt');
const { checkReply, rowCeiling } = require('../src/replyCheck');
const { dailyPayload, bigDailyPayload, normalDayPayload, GOOD_DAILY } = require('./helpers');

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
  // dailyPayload has 1 stock, 1 activity, 1 task; the largest section is 1.
  // 3 and 4 are not in the data.
  assert.ok(checkReply(GOOD_DAILY + '\nThere is 1 open task and 0 overdue.', p()).ok);
  const r = checkReply(GOOD_DAILY + '\nThere are 3 items in total.', p());
  assert.ok(!r.ok);
  assert.ok(r.problems.some((x) => x.includes('3')));
  assert.ok(!checkReply(GOOD_DAILY + '\nThere are 4 items in total.', p()).ok);
});

test('row-count ceiling is the largest section, not the total (NFR4)', () => {
  const big = validatePayload(bigDailyPayload()).payload;
  assert.strictEqual(rowCeiling(big), 10); // largest section; the total would be 12
  const base = 'Stock\nTen medicines counted, none different.\nActivities\n09:15 Delivery.\nTasks\nRecount ORS is pending.';
  assert.ok(checkReply(base + '\nThere are 10 stock rows.', big).ok);
  const r = checkReply(base + '\nThere are 12 items in total.', big);
  assert.ok(!r.ok);
  assert.ok(r.problems.some((x) => x.includes('12')));
});

test('a normal day: invented quantity 30 is rejected, counting 20 rows is fine', () => {
  const day = validatePayload(normalDayPayload()).payload;
  assert.strictEqual(rowCeiling(day), 20); // the total would be 35
  const base = 'Stock\nParacetamol expected 48, counted 48.\nActivities\n09:15 Delivery.\nTasks\nRecount ORS is pending.';
  assert.ok(checkReply(base + '\n20 stock rows were counted.', day).ok);
  const bad = checkReply(base.replace('counted 48', 'counted 30'), day);
  assert.ok(!bad.ok);
  assert.ok(bad.problems.some((x) => x.includes('30')));
});

test('row-count ceiling for the small payload is 1', () => {
  assert.strictEqual(rowCeiling(p()), 1);
});
