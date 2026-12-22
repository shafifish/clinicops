'use strict';
const C = require('./config');

const KINDS = ['daily', 'handover'];
const LANGS = ['en', 'ms'];

function clip(s) {
  return String(s).slice(0, C.MAX_TEXT);
}

function cleanValue(v) {
  if (v === null || v === undefined) return null;
  if (typeof v === 'boolean') return v;
  if (typeof v === 'number') return Number.isFinite(v) ? v : null;
  return clip(v);
}

function pickRows(rows, allowed) {
  if (rows === undefined || rows === null) return [];
  if (!Array.isArray(rows)) throw new Error('rows must be a list');
  if (rows.length > C.MAX_ROWS) throw new Error('too many rows');
  return rows.map((row) => {
    if (typeof row !== 'object' || row === null || Array.isArray(row)) {
      throw new Error('each row must be an object');
    }
    const out = {};
    for (const key of allowed) {
      if (Object.prototype.hasOwnProperty.call(row, key)) out[key] = cleanValue(row[key]);
    }
    return out;
  });
}

/**
 * Never trust the app: re-check and re-filter the payload on the server.
 * Returns { ok: true, payload } or { ok: false, code, message }.
 * code 'no-records' means nothing to summarise, so no AI request is made.
 */
function validatePayload(input) {
  try {
    if (typeof input !== 'object' || input === null) throw new Error('payload missing');
    if (!KINDS.includes(input.kind)) throw new Error('bad kind');
    if (!LANGS.includes(input.language)) throw new Error('bad language');
    if (typeof input.date !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(input.date)) {
      throw new Error('bad date');
    }
    const d = new Date(`${input.date}T00:00:00Z`);
    if (Number.isNaN(d.getTime()) || d.toISOString().slice(0, 10) !== input.date) {
      throw new Error('bad date');
    }
    const payload = {
      kind: input.kind,
      date: input.date,
      language: input.language,
      stock: pickRows(input.stock, C.STOCK_KEYS),
      activities: pickRows(input.activities, C.ACTIVITY_KEYS),
      tasks: pickRows(input.tasks, C.TASK_KEYS),
      note: typeof input.note === 'string' && input.note.trim() ? clip(input.note.trim()) : undefined,
    };
    const empty = !payload.stock.length && !payload.activities.length && !payload.tasks.length && !payload.note;
    if (empty) return { ok: false, code: 'no-records', message: 'Nothing to summarise' };
    return { ok: true, payload };
  } catch (e) {
    return { ok: false, code: 'invalid-argument', message: e.message };
  }
}

module.exports = { validatePayload };
