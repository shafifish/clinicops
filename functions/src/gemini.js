'use strict';

/**
 * Real Gemini call. The key and model come from the server environment only
 * (NFR6): the key is a Firebase secret, the model is a deploy parameter.
 */
async function callGemini(prompt, { apiKey, model }) {
  const { GoogleGenAI } = require('@google/genai'); // loaded only when used
  const ai = new GoogleGenAI({ apiKey });
  try {
    const res = await ai.models.generateContent({ model, contents: prompt });
    return res.text;
  } catch (e) {
    throw toAiError(e);
  }
}

/**
 * Gemini answers 503 (overloaded) or 429 (free-tier rate limit) when it is
 * busy. Mark those so the app can say "busy, try again" straight away.
 * Only the code is passed on: the original message is never shown to users.
 */
function toAiError(e) {
  const status = e && (e.status !== undefined ? e.status : e.code);
  const text = e && e.message ? String(e.message) : '';
  const busy =
    status === 503 || status === 429 || /UNAVAILABLE|RESOURCE_EXHAUSTED/.test(text);
  return Object.assign(new Error(busy ? 'busy' : 'ai-failed'), { code: busy ? 'busy' : 'ai-failed' });
}

module.exports = { callGemini, toAiError };
