'use strict';
const C = require('./config');
const { isNoteOnly } = require('./prompt');

function numbersIn(value, found) {
  if (value === null || value === undefined) return;
  if (Array.isArray(value)) return value.forEach((v) => numbersIn(v, found));
  if (typeof value === 'object') return Object.values(value).forEach((v) => numbersIn(v, found));
  for (const m of String(value).matchAll(/\d+/g)) found.add(parseInt(m[0], 10));
}

/**
 * Highest whole number a reply may use just for counting the records: the
 * size of the LARGEST section (stock, activities or tasks), not the total.
 * The total would let far too many invented quantities through (a day with 20
 * stock rows, 5 activities and 10 tasks would allow every number up to 35).
 * The app's ReplyChecker.rowCeiling must give the same answer.
 */
function rowCeiling(p) {
  return Math.max(p.stock.length, p.activities.length, p.tasks.length);
}

/**
 * Server-side mirror of the app's ReplyChecker: empty reply, missing headings,
 * numbers that are not in the source data (NFR4).
 * Returns { ok, problems }.
 */
function checkReply(reply, p) {
  const problems = [];
  const text = (reply || '').trim();
  if (!text) return { ok: false, problems: ['Reply is empty'] };
  const lower = text.toLowerCase();
  const h = C.HEADINGS[p.language];

  if (!isNoteOnly(p)) {
    const need = (key, present) => {
      if (present && !lower.includes(h[key].toLowerCase())) problems.push(`Missing section: ${h[key]}`);
    };
    if (p.kind === 'daily') {
      need('stock', p.stock.length > 0);
      need('activities', p.activities.length > 0);
      need('tasks', p.tasks.length > 0);
    } else {
      need('tasks', p.tasks.length > 0);
      need('discrepancies', p.stock.length > 0);
    }
  }

  const allowed = new Set();
  numbersIn({ date: p.date, stock: p.stock, activities: p.activities, tasks: p.tasks, note: p.note }, allowed);
  // A summary may count the rows it was given ("3 tasks are still open"), so
  // whole numbers from 0 up to the size of the largest section are allowed
  // too. Any other number that is not in the records is still rejected (NFR4).
  for (let n = 0; n <= rowCeiling(p); n += 1) allowed.add(n);
  const cleaned = text.replace(/^\s*\d+[.)]\s/gm, '');
  const bad = [];
  for (const m of cleaned.matchAll(/\d+/g)) {
    const n = parseInt(m[0], 10);
    if (!allowed.has(n) && !bad.includes(n)) bad.push(n);
  }
  if (bad.length) problems.push(`Numbers not in the records: ${bad.join(', ')}`);
  return { ok: problems.length === 0, problems };
}

module.exports = { checkReply, rowCeiling };
