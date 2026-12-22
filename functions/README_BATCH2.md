Batch 2: Cloud Function for FR11/FR12 (AI backend). Copy the `functions/` folder into the repo root.
Run the tests (no install needed, uses only Node 22):  cd functions && npm test
Before deploying (needs Firebase project, Blaze plan with budget alert):
  firebase functions:secrets:set GEMINI_API_KEY
  set the GEMINI_MODEL parameter when prompted (model NOT decided yet)
  npm install   (inside functions/)
Do not commit any API key. Deploy only after the team agrees (one person deploys).
