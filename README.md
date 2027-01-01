# AASHREYA FINANCE — Gold Loan Manager

The whole app is one file: **`index.html`**. There is no other copy to work from.

- **Website:** https://maneesh2224.github.io/aashreya/ (GitHub Pages serves `index.html` from this repository).
- **Office computer file:** `AASHREYA Gold Loan Manager.html` in the OneDrive *AASHREYA FINANCE* folder is the same `index.html` under another name. The file checks the website every 30 minutes. When a newer version is uploaded here, it shows **"A newer version is on the website"** and can update itself (the old file is kept in `backups`).
- **Data** is never in this repository. It lives in the OneDrive *AASHREYA FINANCE* folder (`gold-loan-data.json`, `photos`, `backups`).

## Releasing a new version
1. Change `index.html` and set `const APP_BUILD='DD-MM-YYYY HH:MM'` to the current date and time.
2. Run the checks (below). All must pass.
3. Upload `index.html` here (Add file › Upload files › Commit changes).
4. Open the website and tap **Load new version**. The office computer file offers its own update within 30 minutes (or press Settings › App version › Check for a newer version).

## Automatic checks (`tests/`)
```
cd tests
npm install
npx playwright install chromium
npm test
```
`npm test` runs every `tests/t*.js` file against `../index.html` in a headless browser with a test data folder, and prints `Total: N passed, 0 failed`. Screenshots go to `tests/out/` (not uploaded).

| File | Checks |
|---|---|
| t23.js | customer list fits the screen, search |
| twa.js | PDF to WhatsApp |
| tnav.js | left menu, sub-menus, phone menu, printing |
| t24.js | sub-accounts, permission table, repledge of chosen items |
| t25.js | dashboard, accounts closed for entries, Aadhaar QR on the customer |
| t26.js | change history, day-end cash tally, watch list, auction notices, backup test, phone camera, update check |
| t27.js | photo Remove buttons; chart of accounts: hiding sub-accounts, fixed assets listed, search, type from code; ledger lines open their entry |
| t28.js | searchable dropdowns everywhere |
| t29.js | safe merging between computers (old copies cannot delete records), find and put back missing records |
