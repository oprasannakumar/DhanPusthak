# Privacy Policy for DhanPusthak

**Effective Date:** January 2, 2027

DhanPusthak is an offline-first personal finance application. Your financial data belongs to you and is stored locally on your device by default.

## 1. Data We Process & Why
- **SMS Messages (`READ_SMS`, `RECEIVE_SMS`)**: Used solely to detect incoming bank/UPI transaction alerts and pre-fill transaction entries. SMS content is processed locally on your device.
- **Camera & Photos**: Used when you scan receipts or share payment screenshots for transaction extraction.
- **Contacts**: Used only when you explicitly pick a contact for split-expense or borrower tracking.
- **Google Account, Sheets & Drive**: Optional. If you connect a Google account, DhanPusthak uses `spreadsheets` and `drive.file` scopes to sync your transactions, balances, investments, SIP/SWP plans, and portfolio ledger to your own Google Sheet.
- **Live Market Data (Yahoo Finance & AMFI MFAPI)**: Optional. When you search for stocks/mutual funds or refresh live portfolio prices, only the public ticker symbol or AMFI scheme code is queried; no personal financial amounts, holdings, or identity data are transmitted.
- **Gemini / Groq AI Parsing**: Optional. If you supply your own API key and trigger AI parsing, the selected receipt image, SMS text, or financial query is sent directly to Google Gemini or Groq for extraction/response.
- **Encrypted Vault**: Optional passphrase-protected AES-256-CTR + HMAC-SHA256 storage for sensitive records.

## 2. Security
- App Lock PINs are hashed with salted PBKDF2-HMAC-SHA256 (100,000 iterations) and stored in Android Keystore via `flutter_secure_storage`.
- User-supplied AI API keys and Vault biometric key-wrap material are stored in Android Keystore.

## 3. Data Deletion
- Using **Delete Account & Local Data** in the app disconnects your Google account and erases all local transactions, settings, and Keystore secrets from your device.
- Any Google Sheet previously synced to your personal Google Drive remains in your Drive until you delete it from Google Drive.

## 4. Contact
For privacy questions or data deletion inquiries, contact **oprasannak@gmail.com** or open an issue in the DhanPusthak repository.
