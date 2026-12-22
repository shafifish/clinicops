'use strict';

// Limits from SRS v2.2: NFR13 (20 AI drafts per user per day; a request that
// fails is given back),
// NFR11 (30 second timeout), FR-SUS-02 (keep requests small).
module.exports = {
  DAILY_LIMIT: 20,
  TIMEOUT_MS: 30000,
  MAX_TEXT: 500,
  MAX_ROWS: 100,
  // Clinic is in Kuching (UTC+8). The daily limit resets at local midnight.
  UTC_OFFSET_HOURS: 8,

  // Row fields allowed through (privacy allow-list, NFR12). Must match
  // AiPayloadBuilder in the Flutter app. `difference` is calculated by the app
  // (FR3); the AI must never calculate it (BR-09).
  STOCK_KEYS: ['medicine', 'expected', 'counted', 'difference'],
  ACTIVITY_KEYS: ['time', 'type', 'description'],
  TASK_KEYS: ['title', 'status', 'due', 'priority'],

  // Section headings the AI must use. Must match ReplyChecker in the app.
  HEADINGS: {
    en: { stock: 'Stock', activities: 'Activities', tasks: 'Tasks', discrepancies: 'Discrepancies' },
    ms: { stock: 'Stok', activities: 'Aktiviti', tasks: 'Tugasan', discrepancies: 'Percanggahan' },
  },
};
