'use strict';
const test = require('node:test');
const assert = require('node:assert');
const { generateDraft } = require('../src/generate');
const { MemoryUsageStore, dayKey } = require('../src/usageStore');
const { makeDeps, dailyPayload, GOOD_DAILY, NOW } = require('./helpers');

test('success returns the text, uses one request and logs without report text', async () => {
  const { deps, calls } = makeDeps(GOOD_DAILY);
  const r = await generateDraft({ payload: dailyPayload(), uid: 'u1', deps });
  assert.strictEqual(r.ok, true);
  assert.strictEqual(r.text, GOOD_DAILY);
  assert.strictEqual(calls.gemini, 1);
  assert.strictEqual(calls.logs.length, 1);
  assert.deepStrictEqual(Object.keys(calls.logs[0]).sort(), ['ms', 'status', 'time', 'type', 'uid']);
  assert.strictEqual(calls.logs[0].status, 'ok');
  assert.ok(!JSON.stringify(calls.logs[0]).includes('Loratadine'));
});

test('not signed in -> unauthenticated, no AI call', async () => {
  const { deps, calls } = makeDeps(GOOD_DAILY);
  const r = await generateDraft({ payload: dailyPayload(), uid: undefined, deps });
  assert.strictEqual(r.code, 'unauthenticated');
  assert.strictEqual(calls.gemini, 0);
});

test('no records -> no AI call and no quota used', async () => {
  const usage = new MemoryUsageStore();
  const { deps, calls } = makeDeps(GOOD_DAILY, { usage });
  const r = await generateDraft({ payload: { kind: 'handover', date: '2026-11-14', language: 'en' }, uid: 'u1', deps });
  assert.strictEqual(r.code, 'no-records');
  assert.strictEqual(calls.gemini, 0);
  assert.strictEqual(usage.counts.size, 0);
});

test('20th request allowed, 21st refused and never calls the AI (NFR13)', async () => {
  const usage = new MemoryUsageStore();
  usage.counts.set(`u1_${dayKey(NOW)}`, 19);
  const { deps, calls } = makeDeps(GOOD_DAILY, { usage });
  assert.strictEqual((await generateDraft({ payload: dailyPayload(), uid: 'u1', deps })).ok, true);
  const r = await generateDraft({ payload: dailyPayload(), uid: 'u1', deps });
  assert.strictEqual(r.code, 'limit-reached');
  assert.strictEqual(calls.gemini, 1);
  assert.strictEqual(usage.counts.get(`u1_${dayKey(NOW)}`), 20);
});

test('limit is per user', async () => {
  const usage = new MemoryUsageStore();
  usage.counts.set(`u1_${dayKey(NOW)}`, 20);
  const { deps } = makeDeps(GOOD_DAILY, { usage });
  assert.strictEqual((await generateDraft({ payload: dailyPayload(), uid: 'u2', deps })).ok, true);
});

test('day key follows Kuching time (UTC+8)', () => {
  assert.strictEqual(dayKey(Date.UTC(2026, 10, 14, 16, 30)), '2026-11-15'); // 00:30 MYT next day
  assert.strictEqual(dayKey(Date.UTC(2026, 10, 14, 15, 30)), '2026-11-14');
});

test('AI failure -> ai-failed', async () => {
  const { deps } = makeDeps(GOOD_DAILY, { error: new Error('boom') });
  assert.strictEqual((await generateDraft({ payload: dailyPayload(), uid: 'u1', deps })).code, 'ai-failed');
});

test('busy AI (503/429) -> ai-busy straight away, not a timeout', async () => {
  const { deps, calls } = makeDeps(GOOD_DAILY, { error: Object.assign(new Error('busy'), { code: 'busy' }) });
  const r = await generateDraft({ payload: dailyPayload(), uid: 'u1', deps });
  assert.strictEqual(r.code, 'ai-busy');
  assert.strictEqual(r.message, 'AI is busy, try again soon');
  assert.strictEqual(calls.logs[0].status, 'ai-busy');
});

test('Gemini errors are classified: 503 and 429 are busy, others are not', () => {
  const { toAiError } = require('../src/gemini');
  assert.strictEqual(toAiError(Object.assign(new Error('x'), { status: 503 })).code, 'busy');
  assert.strictEqual(toAiError(Object.assign(new Error('x'), { status: 429 })).code, 'busy');
  assert.strictEqual(toAiError(new Error('{"error":{"status":"UNAVAILABLE"}}')).code, 'busy');
  assert.strictEqual(toAiError(Object.assign(new Error('x'), { status: 404 })).code, 'ai-failed');
  assert.strictEqual(toAiError(undefined).code, 'ai-failed');
  assert.ok(!toAiError(new Error('secret-looking text')).message.includes('secret'));
});

test('slow AI -> timeout (NFR11)', async () => {
  const { deps } = makeDeps(GOOD_DAILY, { delayMs: 200 });
  const r = await generateDraft({ payload: dailyPayload(), uid: 'u1', deps, timeoutMs: 20 });
  assert.strictEqual(r.code, 'timeout');
});

test('invalid reply is rejected with reasons, text is not returned', async () => {
  const { deps } = makeDeps('Stock only.');
  const r = await generateDraft({ payload: dailyPayload(), uid: 'u1', deps });
  assert.strictEqual(r.code, 'invalid-reply');
  assert.strictEqual(r.text, undefined);
  assert.ok(r.problems.length > 0);
});

test('a failing log write does not break the request', async () => {
  const { deps } = makeDeps(GOOD_DAILY, { logFails: true });
  assert.strictEqual((await generateDraft({ payload: dailyPayload(), uid: 'u1', deps })).ok, true);
});

test('extra private fields never reach the AI prompt', async () => {
  const { deps, calls } = makeDeps(GOOD_DAILY);
  await generateDraft({ payload: dailyPayload(), uid: 'u1', deps });
  assert.ok(!calls.prompts[0].includes('Siti') && !calls.prompts[0].includes('x@y.com'));
});

test('only successful drafts use up the 20 a day: failures are given back', async () => {
  const cases = [
    ['ai-failed', { error: new Error('boom') }, {}],
    ['ai-busy', { error: Object.assign(new Error('busy'), { code: 'busy' }) }, {}],
    ['timeout', { delayMs: 200 }, { timeoutMs: 20 }],
    ['invalid-reply', null, {}],
  ];
  for (const [code, opts, extra] of cases) {
    const usage = new MemoryUsageStore();
    const { deps } = makeDeps(opts ? GOOD_DAILY : 'Stock only.', { usage, ...(opts || {}) });
    const r = await generateDraft({ payload: dailyPayload(), uid: 'u1', deps, ...extra });
    assert.strictEqual(r.code, code);
    assert.strictEqual(usage.counts.get(`u1_${dayKey(NOW)}`), 0, code);
  }
});

test('a successful draft uses exactly one request', async () => {
  const usage = new MemoryUsageStore();
  const { deps } = makeDeps(GOOD_DAILY, { usage });
  await generateDraft({ payload: dailyPayload(), uid: 'u1', deps });
  assert.strictEqual(usage.counts.get(`u1_${dayKey(NOW)}`), 1);
});

test('giving a request back never goes below zero', async () => {
  const usage = new MemoryUsageStore();
  await usage.release('u1', dayKey(NOW));
  assert.strictEqual(usage.counts.get(`u1_${dayKey(NOW)}`) || 0, 0);
});

test('a failing refund does not hide the real result', async () => {
  const usage = new MemoryUsageStore();
  usage.release = async () => {
    throw new Error('store down');
  };
  const { deps } = makeDeps(GOOD_DAILY, { usage, error: new Error('boom') });
  const r = await generateDraft({ payload: dailyPayload(), uid: 'u1', deps });
  assert.strictEqual(r.code, 'ai-failed');
});
