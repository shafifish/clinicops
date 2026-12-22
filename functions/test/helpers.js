'use strict';
const { MemoryUsageStore } = require('../src/usageStore');

const NOW = Date.UTC(2026, 10, 14, 3, 0, 0); // 14 Nov 2026 11:00 MYT

function makeDeps(reply, opts = {}) {
  const calls = { gemini: 0, prompts: [], logs: [] };
  const deps = {
    now: () => NOW,
    usage: opts.usage || new MemoryUsageStore(),
    gemini: async (prompt) => {
      calls.gemini += 1;
      calls.prompts.push(prompt);
      if (opts.delayMs) await new Promise((r) => setTimeout(r, opts.delayMs));
      if (opts.error) throw opts.error;
      return reply;
    },
    log: async (e) => {
      if (opts.logFails) throw new Error('log down');
      calls.logs.push(e);
    },
  };
  return { deps, calls };
}

const dailyPayload = () => ({
  kind: 'daily',
  date: '2026-11-14',
  language: 'en',
  stock: [{ medicine: 'Loratadine 10mg', expected: 20, counted: 22, difference: 2, author: 'Siti', email: 'x@y.com' }],
  activities: [{ time: '09:15', type: 'Delivery', description: 'Boxes checked', author: 'Siti' }],
  tasks: [{ title: 'Recount ORS', status: 'Pending', due: '2026-11-12', priority: 'High', assignee: 'Siti' }],
});

// A fuller day: 10 stock rows, 1 activity, 1 task. The total is 12 rows but the
// largest section is only 10, so a check that used the largest section would
// get this wrong. No number in the data is 12 or 13 (the date is 14 Nov).
const bigDailyPayload = () => ({
  kind: 'daily',
  date: '2026-11-14',
  language: 'en',
  stock: ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J'].map((letter, i) => ({
    medicine: `Medicine ${letter}`,
    expected: 100 + i * 10,
    counted: 100 + i * 10,
    difference: 0,
  })),
  activities: [{ time: '09:15', type: 'Delivery', description: 'Boxes checked' }],
  tasks: [{ title: 'Recount ORS', status: 'Pending', due: '2026-11-18', priority: 'High' }],
});

const GOOD_DAILY =
  'Stock\nLoratadine 10mg expected 20, counted 22, difference 2.\nActivities\n09:15 Delivery: Boxes checked.\nTasks\nRecount ORS is pending, due 12 Nov, High priority.';

module.exports = { makeDeps, dailyPayload, bigDailyPayload, GOOD_DAILY, NOW };
