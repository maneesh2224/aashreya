# Instructions for Claude (and any other assistant) working on this repository

This is the AASHREYA FINANCE gold loan app. Two Claude sessions edit it (Claude and "Claude Duet"); the owner uploads the result.

1. **Always start from the latest `index.html` in this repository.** Never from an older copy, a download or the office computer file. Several people add features; starting from an old file deletes their work.
2. **Keep every existing feature.** Add or change only what was asked. Do not remove menus, settings, permissions, reports or data fields.
3. **Data compatibility:** the data file (`gold-loan-data.json`) is shared by many computers and phones. Only add new fields or collections (add new collections to `COLS`); never rename or delete existing ones.
4. **Bump the version:** set `const APP_BUILD='DD-MM-YYYY HH:MM'` (date and time of the change). The office computer file only updates to a *newer* build.
5. **Run the tests before handing over:** `cd tests && npm install && npx playwright install chromium && npm test`. All must pass. Add a test file `tests/tNN.js` (same style as the others) for every new feature. Fix the app, not the test, unless the test expectation is out of date.
6. **Secrets:** never put passwords, the customer-app office sync key or Microsoft tokens in this repository or in chat.
7. The app is one self-contained file. Libraries load from cdn.jsdelivr.net (fallback cdnjs). Keep it that way.
8. The user speaks English and Malayalam. Customer-facing letters and WhatsApp messages are in both languages.
