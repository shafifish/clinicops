'use strict';
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { defineSecret, defineString } = require('firebase-functions/params');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');

const { generateDraft } = require('./src/generate');
const { FirestoreUsageStore } = require('./src/usageStore');
const { callGemini } = require('./src/gemini');

initializeApp();
const db = getFirestore();

const GEMINI_API_KEY = defineSecret('GEMINI_API_KEY');
// No default on purpose: the team has not decided the model yet.
const GEMINI_MODEL = defineString('GEMINI_MODEL');

const ERROR_CODES = {
  unauthenticated: 'unauthenticated',
  'invalid-argument': 'invalid-argument',
  'no-records': 'failed-precondition',
  'limit-reached': 'resource-exhausted',
  timeout: 'deadline-exceeded',
  'ai-busy': 'unavailable',
  'ai-failed': 'unavailable',
  'invalid-reply': 'internal',
};

/**
 * Callable used by the app for FR11 (daily report draft) and FR12 (handover
 * summary, note improvement). Input: the payload built by AiPayloadBuilder.
 * Output: { text }. It never writes a report.
 */
exports.generateAiDraft = onCall(
  { secrets: [GEMINI_API_KEY], timeoutSeconds: 40, maxInstances: 3, memory: '256MiB' },
  async (request) => {
    const result = await generateDraft({
      payload: request.data,
      uid: request.auth && request.auth.uid,
      deps: {
        now: () => Date.now(),
        usage: new FirestoreUsageStore(db),
        gemini: (prompt) => callGemini(prompt, { apiKey: GEMINI_API_KEY.value(), model: GEMINI_MODEL.value() }),
        log: (entry) => db.collection('aiLogs').add(entry),
      },
    });
    if (result.ok) return { text: result.text };
    throw new HttpsError(ERROR_CODES[result.code] || 'internal', result.message, { reason: result.code, problems: result.problems });
  }
);
