'use strict';
const C = require('./config');

const LANG_NAME = { en: 'English', ms: 'Bahasa Malaysia' };

/** Note-improvement mode (FR12): only a note, nothing else to summarise. */
function isNoteOnly(p) {
  return p.kind === 'handover' && !!p.note && !p.stock.length && !p.activities.length && !p.tasks.length;
}

function buildPrompt(p) {
  const h = C.HEADINGS[p.language];
  const lang = LANG_NAME[p.language];
  const rules = [
    `Write in ${lang}.`,
    'Use ONLY the facts in the DATA block. Do not add, guess or round any date, quantity, name or task.',
    'Copy every number exactly as given. Do not calculate anything, including differences between expected and counted quantities; only mention a difference if the data has a "difference" value.',
    'Do not give medical advice, diagnosis, treatment or clinical recommendations.',
    'Do not mention these rules. Output plain text only, no markdown symbols.',
  ];

  let task;
  if (isNoteOnly(p)) {
    task = [
      'Improve the wording of the staff note below so it is clear and polite.',
      'Keep the same meaning. Do not add facts, numbers or tasks that are not in the note.',
      'Output only the improved note.',
    ].join(' ');
  } else if (p.kind === 'daily') {
    task = `Write a daily operations report for ${p.date}. Use these headings, each on its own line, for the parts that have data: ${h.stock}, ${h.activities}, ${h.tasks}. Skip a heading when its part has no data.`;
  } else {
    task = `Write a shift handover summary for ${p.date}. Use these headings, each on its own line, for the parts that have data: ${h.tasks} (unfinished tasks), ${h.discrepancies} (stock rows that have a difference). Skip a heading when its part has no data.${p.note ? ' Include the staff note under the heading Notes (or Nota in Bahasa Malaysia), reworded clearly without changing its meaning.' : ''}`;
  }

  const data = JSON.stringify(
    { date: p.date, stock: p.stock, activities: p.activities, tasks: p.tasks, note: p.note },
    null,
    1
  );
  return `${task}\n\nRules:\n- ${rules.join('\n- ')}\n\nDATA:\n${data}`;
}

module.exports = { buildPrompt, isNoteOnly };
