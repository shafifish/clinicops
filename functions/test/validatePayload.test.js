'use strict';
const test = require('node:test');
const assert = require('node:assert');
const { validatePayload } = require('../src/validatePayload');
const { dailyPayload } = require('./helpers');

test('drops fields that are not on the allow-list (NFR12)', () => {
  const r = validatePayload(dailyPayload());
  assert.ok(r.ok);
  const json = JSON.stringify(r.payload);
  for (const bad of ['author', 'email', 'assignee', 'Siti', 'x@y.com']) assert.ok(!json.includes(bad), bad);
  assert.deepStrictEqual(Object.keys(r.payload.stock[0]), ['medicine', 'expected', 'counted', 'difference']);
});

test('rejects bad kind, language and dates', () => {
  for (const patch of [{ kind: 'weekly' }, { language: 'fr' }, { date: '14/11/2026' }, { date: '2026-02-31' }]) {
    const r = validatePayload({ ...dailyPayload(), ...patch });
    assert.strictEqual(r.ok, false);
    assert.strictEqual(r.code, 'invalid-argument');
  }
  assert.strictEqual(validatePayload(null).ok, false);
});

test('nothing to summarise -> no-records', () => {
  const r = validatePayload({ kind: 'handover', date: '2026-11-14', language: 'en', note: '   ' });
  assert.deepStrictEqual([r.ok, r.code], [false, 'no-records']);
});

test('long text is clipped and too many rows are refused', () => {
  const r = validatePayload({ kind: 'handover', date: '2026-11-14', language: 'ms', note: 'a'.repeat(900) });
  assert.strictEqual(r.payload.note.length, 500);
  const many = Array.from({ length: 101 }, () => ({ title: 't' }));
  assert.strictEqual(validatePayload({ ...dailyPayload(), tasks: many }).ok, false);
});
