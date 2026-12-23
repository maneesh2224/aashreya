# Customer app: one-time setup

Customers open the customer app (`/my/` on the website), log in with the phone number on their record and a 6-digit PIN, and see only their own loans. It needs a small online database, because customers must never reach the office data in OneDrive. A free Supabase project is enough.

## What goes to the online database

For each customer with a 10-digit phone number: name, phone number, and for each open loan (and loans closed in the last 12 months) the loan number, date, loan amount, principal now, interest and penal interest due, amount to close, due date, rate, gold weight, number of items and the last payment. Also the company name and phone. Nothing else: no address, ID numbers, Aadhaar data, documents or photos.

PINs are kept only as bcrypt hashes. After 5 wrong PINs a number is locked for 15 minutes, then longer after each further wrong PIN (up to 24 hours), and one network can try at most 30 wrong PINs an hour.

The office data in OneDrive stays the only real record, so this database needs no backup: the office app sends the figures again every day.

## Steps (about 10 minutes, on a computer)

1. Go to supabase.com and sign up (free plan, no card needed).
2. Make a **New project**. Name: `aashreya-customers`. Choose a strong database password and keep it safe. Region: **Mumbai** (South Asia).
3. When the project is ready, open **SQL Editor**, then **New query**. Paste all of `setup/customer-app.sql`, then press **Run**.
4. The result shows one line, **office_sync_key**. Copy it now: it is shown only this once.
5. Open **Project Settings > API Keys** (or **Data API**). Copy the **Project URL** (like `https://abcd1234.supabase.co`) and the **publishable** key (older projects call it the **anon public** key). Never use the **secret** or **service_role** key.
6. In Gold Loan Manager, as an administrator: **Settings > Customer app**. Paste the Project URL, the public key and the office sync key, then press **Save and test**.
7. Press **Print QR poster for the counter**. New pledge tickets and receipts show the QR code; pledge tickets also show the customer's first PIN until they set their own.

To give a customer a new PIN (forgotten PIN): **Customers > App PIN > Make a new PIN** (administrators only).

## Free plan limits (supabase.com, December 2026)

- $0 a month, 500 MB database (enough for many thousands of customers), up to 2 free projects.
- A free project is paused after a week with too little activity. The office app updates it every time it is open, so this should not happen while the office uses the app daily. If it is paused, open the project on supabase.com and restore it; the data is kept.
