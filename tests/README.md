# Automatic checks

Run from this folder:

```
npm install
npx playwright install chromium
npm test
```

Each `t*.js` file opens `../index.html` in a headless Chrome with a test data folder (nothing touches real data), works through the screens and prints PASS/FAIL lines. `run-all.js` runs them all and ends with `Total: N passed, 0 failed`.

Test pictures: `qr-good.png` and `qr-bad.png` are fake Aadhaar Secure QR codes signed with the test certificate `testcert.pem` (made by `mkqr.py`). They contain no real person's data.
