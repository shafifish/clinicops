'use strict';
const C = require('./config');
const { validatePayload } = require('./validatePayload');
const { buildPrompt } = require('./prompt');
const { checkReply } = require('./replyCheck');
const { dayKey } = require('./usageStore');

function withTimeout(promise, ms) {
  let timer;
  const timeout = new Promise((_, reject) => {
    timer = setTimeout(() => reject(Object.assign(new Error('timeout'), { code: 'timeout' })), ms);
  });
  return Promise.race([promise, timeout]).finally(() => clearTimeout(timer));
}

/**
 * Core of the AI feature (FR11, FR12). No Firebase imports, so it can be
 * tested directly. deps = { gemini(prompt) -> text, usage, log(entry), now() }.
 *
 * Returns { ok: true, text } or { ok: false, code, message, problems? } where
 * code is one of: unauthenticated, invalid-argument, no-records,
 * limit-reached, timeout, ai-busy, ai-failed, invalid-reply.
 *
 * Nothing here writes a report. Nothing is stored except a usage counter and
 * a log row with no report text (NFR13).
 */
async function generateDraft({ payload, uid, deps, timeoutMs = C.TIMEOUT_MS, limit = C.DAILY_LIMIT }) {
  const start = deps.now();
  const kind = payload && typeof payload === 'object' ? payload.kind : undefined;
  const finish = async (status, result) => {
    try {
      await deps.log({ time: new Date(start).toISOString(), uid: uid || null, type: kind || null, status, ms: deps.now() - start });
    } catch (_) {
      // a failed log row must not break the user's request
    }
    return result;
  };

  if (!uid) return finish('unauthenticated', { ok: false, code: 'unauthenticated', message: 'Sign in first' });

  const v = validatePayload(payload);
  if (!v.ok) return finish(v.code, { ok: false, code: v.code, message: v.message });

  const quota = await deps.usage.consume(uid, dayKey(start), limit);
  if (!quota.allowed) {
    return finish('limit-reached', { ok: false, code: 'limit-reached', message: 'Daily AI limit reached' });
  }

  // The request is reserved before the AI is called, so two requests at the
  // same moment cannot both slip under the limit. If no usable draft comes
  // out, it is given back: only successful drafts count towards the 20 a day.
  const giveBack = async () => {
    try {
      await deps.usage.release(uid, dayKey(start));
    } catch (_) {
      // best effort: a failed refund must not hide the real result
    }
  };

  let reply;
  try {
    reply = await withTimeout(Promise.resolve(deps.gemini(buildPrompt(v.payload))), timeoutMs);
  } catch (e) {
    const code = e && e.code === 'timeout' ? 'timeout' : e && e.code === 'busy' ? 'ai-busy' : 'ai-failed';
    const message = { timeout: 'AI took too long', 'ai-busy': 'AI is busy, try again soon', 'ai-failed': 'AI service failed' }[code];
    await giveBack();
    return finish(code, { ok: false, code, message });
  }

  const verdict = checkReply(reply, v.payload);
  if (!verdict.ok) {
    await giveBack();
    return finish('invalid-reply', { ok: false, code: 'invalid-reply', message: 'AI reply rejected', problems: verdict.problems });
  }
  return finish('ok', { ok: true, text: reply.trim() });
}

module.exports = { generateDraft };
