'use strict';

/**
 * Real Gemini call. The key and model come from the server environment only
 * (NFR6): the key is a Firebase secret, the model is a deploy parameter.
 */
async function callGemini(prompt, { apiKey, model }) {
  const { GoogleGenAI } = require('@google/genai'); // loaded only when used
  const ai = new GoogleGenAI({ apiKey });
  const res = await ai.models.generateContent({ model, contents: prompt });
  return res.text;
}

module.exports = { callGemini };
