'use strict';
const C = require('./config');

/** Calendar day in the clinic's time zone, as YYYY-MM-DD. */
function dayKey(nowMs) {
  return new Date(nowMs + C.UTC_OFFSET_HOURS * 3600 * 1000).toISOString().slice(0, 10);
}

/** For tests and local runs. Same interface as the Firestore store. */
class MemoryUsageStore {
  constructor() {
    this.counts = new Map();
  }
  async consume(uid, day, limit) {
    const key = `${uid}_${day}`;
    const used = this.counts.get(key) || 0;
    if (used >= limit) return { allowed: false, used };
    this.counts.set(key, used + 1);
    return { allowed: true, used: used + 1 };
  }
  /** Gives one request back (never below zero). */
  async release(uid, day) {
    const key = `${uid}_${day}`;
    const used = this.counts.get(key) || 0;
    if (used > 0) this.counts.set(key, used - 1);
  }
}

/** Real store: one document per user per day in `aiUsage`. Clients cannot touch it (rules deny). */
class FirestoreUsageStore {
  constructor(db) {
    this.db = db;
  }
  async consume(uid, day, limit) {
    const ref = this.db.collection('aiUsage').doc(`${uid}_${day}`);
    return this.db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      const used = snap.exists ? snap.data().count || 0 : 0;
      if (used >= limit) return { allowed: false, used };
      tx.set(ref, { uid, day, count: used + 1 }, { merge: true });
      return { allowed: true, used: used + 1 };
    });
  }
  /** Gives one request back (never below zero). */
  async release(uid, day) {
    const ref = this.db.collection('aiUsage').doc(`${uid}_${day}`);
    await this.db.runTransaction(async (tx) => {
      const snap = await tx.get(ref);
      const used = snap.exists ? snap.data().count || 0 : 0;
      if (used > 0) tx.set(ref, { uid, day, count: used - 1 }, { merge: true });
    });
  }
}

module.exports = { dayKey, MemoryUsageStore, FirestoreUsageStore };
