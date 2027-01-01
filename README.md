# 🧾 DhanPusthak — Smart Ledger & Daily Finance App

[![Download APK](https://img.shields.io/badge/Download-Latest%20Release%20APKs-4F46E5?style=for-the-badge&logo=android)](https://github.com/oprasannakumar/daily_finance_app/releases/latest)
[![Latest Release](https://img.shields.io/github/v/release/oprasannakumar/daily_finance_app?style=for-the-badge&color=00D2B4)](https://github.com/oprasannakumar/daily_finance_app/releases/latest)
[![Flutter](https://img.shields.io/badge/Flutter-3.47.7-02569B?style=for-the-badge&logo=flutter)](https://flutter.dev)
[![Google Sheets API](https://img.shields.io/badge/Google%20Sheets-API%20v4-34A853?style=for-the-badge&logo=googlesheets)](https://developers.google.com/sheets/api)
[![Gemini & Groq AI](https://img.shields.io/badge/AI-Gemini%20%26%20Groq-4285F4?style=for-the-badge&logo=google)](https://ai.google.dev/)
[![License](https://img.shields.io/badge/License-MIT-blue.svg?style=for-the-badge)](LICENSE)

An intelligent, offline-first personal finance tracker, debt ledger, encrypted vault, EMI manager, and itemized invoice studio built with Flutter. It uses **Drift SQLite** for fast local transaction storage, optional JSON backups in the Android File Manager, and **Google Sheets** synchronization (dual-spreadsheet architecture). It also supports **AI Voice / SMS / UPI Auto-Fill** (Gemini & Groq), **AES-256 encrypted vault** storage, app-level 4-digit PIN/biometric lock, and a **4-edge quick-switch floating pill**.

---

## 🆕 Latest Updates

### Version 3.0.0

- **Unified Portfolio & Investments Studio (`Investments & Portfolio`)**:
  - Dedicated standalone **Investments & Portfolio** screen accessible from the **Command Hub**, **Side Pill**, and **Investment** sub-FAB, with **Net Worth** integration across the Dashboard.
  - **4-Table Unified Portfolio Architecture** (`portfolio_holdings`, `portfolio_transactions`, `market_prices`, plus non-destructive migration of existing investments):
    - **Asset Classes & Sub-Types**: Supports **FD** (`Regular FD`, `Tax-Saver FD (5Y)`), **RD**, **Mutual Funds**, **Stocks / Equity**, **Gold** (`Physical Gold`, `Sovereign Gold Bond (SGB)`, `Digital Gold`, `Gold ETF`), **PPF**, **NPS** (`Tier 1`, `Tier 2`), and **Other** — with nominee, status (`Active`, `Matured`, `Closed`, `Locked`), ISIN/PRAN/RTA/Sector/Purity/Weight/Auto-Renew metadata.
    - **Unified Ledger & Portfolio XIRR**: Record Buy/Deposit/SIP, Sell/Redeem/SWP, Interest Credit, Dividend, Split/Bonus, and TDS transactions; computes overall **Portfolio XIRR (%)** and per-holding XIRR.
  - **Live Market Quotes & Auto-Refresh**: Live NSE/BSE stock quotes (Yahoo Finance) and AMFI Mutual Fund NAVs (MFAPI) with Day P&L, 15-second auto-refresh during Indian market hours, and alphabetical grouped holdings with per-lot breakdown.
  - **SIP & SWP Mandates with Step-Up, FIFO & XIRR**:
    - Unified swipeable **Holding | SIP | SWP** form (`TabBar` + `TabBarView`) with pill-chip selectors for Frequency, Step-Up Type (`%` / `₹`), Step-Up Frequency (`Half-Yearly` / `Yearly`), and Status.
    - Swipeable **Holdings | SIP & SWP** view with 1-tap **Execute** (auto-fetches live NAV), **Skip**, **Pause/Resume**, **0.005% Stamp Duty**, **FIFO STCG / LTCG** tax breakdown, and due-date alerts in **Alerts & Reminders**.
- **Monthly Average Balance (MAB) & Bank Account Cards**:
  - Real-time **MAB** calculation across the current month, required daily balance hints to meet targets, and AI support for MAB queries.
- **Google Sheets & Local Backup Upgrades**:
  - Full backup and restore for **Investments**, **SIP/SWP Plans**, **MF Transactions**, **Portfolio Holdings**, **Portfolio Transactions**, and **Market Prices**.
- **Side Pill Drag-to-Reorder**:
  - Re-enabled smooth drag-handle reordering in the **Reorder Side Pill Menu** sheet.

### Version 2.3.0

- **DhanPusthak AI Assistant (Hybrid Local + Gemini + Grok)**:
  - Ask natural-language questions about expenses, income, bank/wallet/jar balances, credit card limits & bill/due dates, cash denominations, denomination breakdown for cash-only spends, active EMIs, upcoming 30-day obligations, and borrower balances.
  - **Voice Input & Natural Voice Replies**: Speak queries hands-free and hear spoken answers with automatic neural/network voice selection.
  - **Telugu (`TE`) & English (`EN`) Support**: Toggle languages or auto-detect Telugu text/replies with spoken-number normalization.
  - **Engine Switcher**: Switch seamlessly between **Local** (100% offline), **Gemini**, and **Grok** using your existing app API keys.
- **1×1 Circular Home Screen AI Widget (`₹ AI`)**:
  - Dedicated app-icon-sized home screen widget that launches a **Biometric/PIN-locked** floating Voice AI overlay without opening the full app.
- **Global `+` Speed-Dial FAB & `New EMI` Sub-FAB**:
  - Quick-access `+` Speed-Dial FAB across all screens (except Smart Entry, Vault, and Jars) with a new **New EMI** shortcut that opens the Credit Card EMI conversion sheet.
- **Account (`NEFT / IMPS / RTGS`) Payment Type**:
  - Replaced `Net` with `Account` in `Select Type`, with an inline `None / NEFT / IMPS / RTGS` transfer-mode picker while preserving compatibility with existing `Net` logs.
- **Recurring EMI Tenure & Completion Prompt**:
  - Added optional **Tenure** and **Paid** fields to Recurring rules, auto-appending `(X/Y)` to logged descriptions, showing `X/Y` progress in **Next 30 Days Obligations**, and prompting for one-click deletion when the final installment completes.
- **Next 30 Days Obligations Breakdown**:
  - Clearly separates **Credits (`+₹`, green)** from **Debits (`-₹`, red)** with `Total credits`, `Total debits`, and `Estimated balance after dues`.

### Version 2.1.192

- **Drift SQLite local database**: Synced transactions are stored locally in `dhanpusthak.sqlite` for faster startup and reliable offline access.
- **DhanPusthak File Manager backup**: Saves `dhanpusthak_backup.json` locally under `DhanPusthak` (with an Android 11+ scoped-storage fallback under `Download/DhanPusthak`).
- **Optional automatic backup sync**: Auto-backup can be enabled from the app controls, or any backup can be written immediately with **Backup Now**.
- **Full local restore**: Restore transactions, balances, vault data, and preferences from a JSON backup file.
- **Redesign and app security**: Updated the app accent palette to Royal Indigo, improved PIN setup, waited for the launch overlay before biometric prompts, and prevented repeated prompts after a biometric dismissal.
- **UPI app selection**: The Payment Mode picker now exposes the selected UPI app inline for UPI and credit-card transactions.
- **Better SMS review**: Added SMS filter chips, ignore/log status controls, full SMS previews, duplicate-bank-SMS filtering, and direct SMS parsing.
- **Bill receipt extraction**: Improved OCR and AI charge/fee extraction, including decimal totals and multi-column PhonePe receipts.
- **Rebranded experience**: The app now uses the DhanPusthak name, Navy + Royal Indigo visual language, and an animated stitched-book splash.

---

## 📥 Direct Download & Installation

Download the split-ABI Android release APK for your device:

- **[ARM64 (64-bit)](https://github.com/oprasannakumar/daily_finance_app/releases/latest/download/DhanPusthak-arm64-v8a-Release.apk)** — recommended for modern phones
- **[ARMv7 (32-bit)](https://github.com/oprasannakumar/daily_finance_app/releases/latest/download/DhanPusthak-armeabi-v7a-Release.apk)** — for compatible older devices

*All versions are available under [GitHub Releases](https://github.com/oprasannakumar/daily_finance_app/releases).*

---

## 🌟 Comprehensive Feature Set

### 1. ⚡ Smart Entry Form
- **Natural Language Voice Input**: Dictate transactions hands-free using `speech_to_text`.
- **Dual AI Narration & SMS/UPI Parsing**: Powered by **Gemini** and **Groq** APIs with a zero-latency local rule & mapping fallback (`AccountNumberMapping` & `PurposeMapping`) to auto-fill Amount, Flow, Purpose, Spent For, and Account.
- **SMS, Bill & Share Auto-Fill**: Parse copied banking SMS/UPI notifications, scanned bills, or text shared from other apps; duplicate bank SMS alerts are filtered and SMS review supports logged/ignored status.
- **UPI App-aware Payment Modes**: Select UPI apps inline for UPI and credit-card transactions, with payment-type-filtered account selectors.
- **Dual-Flow & Self Transfer Accounting**: Log **Withdraw** (Expense), **Deposit** (Income), or **Self Transfer** (account-to-account transfers such as Bank → Cash ATM withdrawal or Bank → Wallet) as balanced double-entry rows.
- **Multi-Account Split Payments & Charges**: Split a single payment across multiple modes (`UPI`, `Credit`, `Debit Card`, `Net`, `Cash` with 3×3 denomination grid, `Wallets`, `Rewards`, `Charges`), with payment-type-filtered Account selectors and inline `Other` custom account entry.
- **Jars Tagging, Templates & Recurring Logs**: Allocate transactions to pooled Jars, save reusable Templates, or schedule Recurring logs (with due-bell notifications).
- **Multi-Edit & Bulk Edit**: Edit multiple queued/selected transactions sequentially in the form or bulk-update `Flow`, `Purpose`, `Spent For`, `Payment Type`, and `Account` at once.
- **Linked Refunds**: Match a refund to its original transaction, auto-fill refund details, and unlink it when needed.

---

### 2. 📊 Financial Health & Liquidity Dashboard
- **Pinned Net Liquidity & Allocation Hero Card**: Always computed from **Full Statement** and active **Bank Accounts**, **Cash In Hand**, **Wallets**, and **Credit Card Liabilities**.
- **Full Statement vs Monthly Sheet Switcher**: Toggle all dashboard analytics between `Full Statement` and `Monthly Sheet` while keeping `NET LIQUIDITY & ALLOCATION` anchored to Full Statement.
- **Telemetry Pulse & Cash Flow Grid**: Dual radial gauges for **Savings Rate** and **Credit Usage**, plus Month Inflow, Outflow, Net Savings, Daily Burn Rate, and Month-over-Month (MoM) deltas.
- **Interactive Trend Charts & Breakdowns**: Swipeable 6-Month / 5-Year Cash Flow line chart, Top Spending Purposes, Monthly Budgets progress, Payment Modes breakdown, 30-Day Upcoming Obligations, and Credit Cards & Dues Matrix.
- **Statement Export**: Export formatted **PDF** or **CSV/Excel** reports for any date range.

---

### 3. 💰 Balances & Limits
- **Complete Asset Coverage**: Tracks **Bank Accounts**, **Credit Cards**, **Cash In Hand**, **Wallets**, and **Rewards**.
- **Shared Credit Limit Groups**: Group multiple credit cards under a shared limit; displays total group limit, individual card vs group usage (`Used: ₹card / ₹group`), interest-free days, billing/due dates, `Mark Paid` / `Mark Unpaid`, and spend milestones.
- **Cash Denomination Audit**: Physical vs expected denomination grid (`₹500`, `₹200`, `₹100`, `₹50`, `₹20`, `₹10`, `₹5`, `₹2`, `₹1`) with audit status.
- **View / Edit Mode & Live Search**: Search across accounts and toggle edit mode to update opening balances, card limits, or billing cycles.

---

### 4. 📜 Transaction History
- **Faceted Search & Filters**: Filter by date range, amount, account, payment type, flow, purpose, or narration.
- **Multi-Select Bulk Edit & Form Edit**: Long-press any log to select multiple transactions and either **Bulk Edit** fields in one dialog (automatically protecting multi-payment-mode logs with an alert), apply an **Equal Share Split** across selected participants, or open them in **Multi-Edit Form** mode.

---

### 5. 🤝 Borrowers Ledger & Debt Settlement
- **3-Tab Workspace**: Switch between **Dashboard** (Pending / Settled borrower summaries & recovery progress), **Entries** (itemized loan logs with faceted filters & multi-select Bulk/Form Edit), and **Events** (grouped event tags).
- **Settle Up & Revoke**: Record a repayment transaction OR mark **"I'm Settling It (No Payment)"** (updates the `Loans` ledger without logging a `₹0` row to `Full Statement`), with 1-tap **Revoke** support.
- **Borrower PDF Statements**: Generate and share date-filtered PDF statements for any borrower.

---

### 6. 🏺 Jars (Pooled & Goal Funds)
- **Track Earmarked & Pooled Money**: Create Jars (e.g. *Apartment Maintenance*, *Emergency Fund*) with optional opening balances and target amounts.
- **Automatic In/Out Tracking**: Allocate Deposits or Withdrawals to any Jar directly from the Entry Form and inspect Jar-wise logs and progress bars.
- **Monthly Spending Targets**: Set a monthly outflow target for each Jar and monitor usage; high-usage targets appear in **Alerts & Reminders**.

---

### 7. 🔐 Encrypted Custom Vault
- **AES-256-CTR + HMAC-SHA256 Encryption**: Optional user-controlled security that encrypts sensitive form records on **both the device (`SharedPreferences`) and Google Sheets (`Config` sheet)**.
- **App Lock & Vault Unlock**: Use a 4-digit PIN or Fingerprint/Face (`local_auth`) with redesigned setup, Auto-Lock on inactivity (`30s` / `1m` / `5m`) and app backgrounding, and delayed biometric prompting after launch.
- **Per-Form or Vault-Wide Locking**: Lock only specific sensitive forms (e.g. *Bank Logins*) while keeping non-sensitive forms immediately accessible without authentication.
- **Configurable Form Rules**: Add conditional validation, show/hide rules, lock fields after save, default values, live formulas and date offsets, due/expiry alerts, value masking, and authentication prompts.
- **Vault Alerts & Payment Logging**: See due or expired Vault records in **Alerts & Reminders**, open the relevant form, and log a payment from a Vault record into finance.
- **Collapsible Overlay Forms Drawer**: Slide-out **VAULT FORMS** menu to switch forms without compressing entry cards.
- **Rich Reorderable Form Fields**: Build forms with drag-to-reorder fields of type `Text`, `Number`, `Date`, `Expiry Date`, `Secret`, `Dropdown` (themed `PopupSelectField`), `URL`, `Phone`, and `Notes`.
- **Smart Entry Actions**:
  - **Per-Record Date Repeat**: Set `Monthly`, `Quarterly`, `Half-Yearly`, `Yearly`, or `Custom` (days/months) repeat per entry while filling the form, with a 1-tap **Next** button and automatic alert colors when reaching `Expiry Date`.
  - **Tap-to-Copy**: Tap any field row to copy its value (with 30s automatic clipboard clear for `Secret` fields).
  - **One-Tap Call & Open Link**: Dial `Phone` numbers or launch `URL`s directly from the entry card.
  - **Pin to Top, Compact View & Per-Entry Collapse/Expand**.

---

### 8. 🧾 Invoice Studio & `Grocery_DB`
- **Itemized Invoice Creator**: Record store/dealer name, bill number, date, line items, quantities, and unit prices.
- **Multi-Recipient Item Splits**: Assign items on a single receipt to `Self` and borrowers; linking an invoice in the Entry Form auto-fills Narration, Amount, `Loan Given`, and Split shares.
- **Dealer Price Catalog**: Syncs historical unit prices by store to `"Dealer_Prices"` in `"Grocery_DB"`.

---

### 9. 💳 Credit Card EMI Manager
- **Full or Partial EMI Conversion**: Convert an entire card swipe or only a partial amount into an EMI plan.
- **Amortization & 18% GST**: Reducing-balance EMI schedule across 3–36 months with editable installment rows, processing fees, 1-tap installment payment toggles, and Google Sheets `"Active_EMIs"` sync.

---

### 10. 🧩 Command Hub & 4-Edge Quick-Switch Pill
- **Floating 4-Edge Quick-Switch Pill**: Drag anywhere on screen to snap to **Left**, **Right**, **Top**, or **Bottom** edges; tap or hold-and-slide through an adaptive vertical/horizontal dock (`Entry`, `History`, `Balances`, `Dashboard`, `EMIs`, `Jars`, `Vault`, `Borrowers`, `Invoices`, `Masters`, `API Keys`), with reorderable items, transparency slider, auto-hide, and 5s screenshot hide.
- **10-Workspace Command Hub**: Unified 2-column Bento launcher with quick statement export.

---

## 📖 Quick Usage Walkthroughs

### 1. Logging a Quick Expense (SMS / Voice / Manual)
1. Open the **Entry** form (today's date is pre-selected).
2. Tap **✨ Auto-Fill** (or paste/dictate text in **Narration**).
3. Review auto-filled **Flow**, **Purpose**, **Spent For**, and **Payment Breakdown**, then tap **Save**.

### 2. Using the Encrypted Vault
1. Open **Vault** from the Command Hub or Quick-Switch Side Pill.
2. Tap **Create Form Template** (`+`), name your form, add/reorder fields, and toggle **Lock & Encrypt This Form** if it holds sensitive data.
3. Tap the shield icon in the top bar anytime to enable/disable **Vault Security**, set your Master PIN/Passphrase, toggle **Biometric Unlock**, or configure **Auto-Lock**.
4. Tap **Add `<Form>`** to fill entries (including per-entry `Repeat` schedules on `Date` fields). Tap any field row to copy, or tap the phone icon to call.

### 3. Settling a Borrower Balance
1. Open **Borrowers** → select a borrower → tap **Settle Up** (or settle an individual entry).
2. Choose **Record Repayment** to log an actual cash/bank inflow, or **"I'm Settling It (No Payment)"** to clear the borrower balance cleanly without affecting `Full Statement` or account balances.

---

## 🗄️ Google Sheets Dual-Database Architecture

### 1. Primary Finance Spreadsheet
| Sheet Name | Purpose |
| :--- | :--- |
| **`Full Statement`** | Master transaction journal (all flows, split breakdowns, self-transfers, references, jar & settlement metadata) |
| **`Monthly Transaction`** | Personal P&L statement (personal shares & standard transactions) |
| **`Self Transfer`** | Dedicated account-to-account transfer log |
| **`Loans`** | Borrower-wise given/received debt ledger |
| **`Cash Matrix`** | Cash denomination inflow/outflow ledger |
| **`Credit Cards`** | Credit card spend & repayment log |
| **`Billing`** | Credit card statement billing & paid status |
| **`Account Balances`** | Live & opening balances across Banks, Cards, Cash, Wallets, and Rewards |
| **`Active_EMIs`** | Active EMI plans and full amortization schedules |
| **`Config`** | Purposes, Spent For, Accounts, Templates, Recurring rules, Jars, Account/Purpose Mappings, Vault Templates/Records (encrypted when enabled), and Vault Security metadata |

> Every appended log row across sheets automatically receives clean solid cell borders via Google Sheets `batchUpdate` (`updateBorders`).

### 2. `Grocery_DB` Spreadsheet
| Sheet Name | Purpose |
| :--- | :--- |
| **`Invoice`** | Itemized receipt lines with borrower attribution |
| **`Dealer_Prices`** | Historical item pricing catalog per dealer |

---

## 💾 Local Database & Backup

- **Drift SQLite**: The app caches synced transactions in `dhanpusthak.sqlite` for fast, offline-first reads and reliable restore/import behavior.
- **One JSON backup file**: `dhanpusthak_backup.json` contains transactions, preferences, balances, vault settings, and app data.
- **File Manager storage**: Backups are written to `DhanPusthak` and fall back to `Download/DhanPusthak` on Android versions with Scoped Storage restrictions.
- **Automatic or manual sync**: Enable optional auto-backup updates after data changes, or use **Backup Now** at any time.
- **Restore by file**: Select a DhanPusthak JSON backup from the File Manager to restore the complete local app state.

---

## 🏗️ Technical Stack

- **Framework**: Flutter / Dart (`>=3.7.0 <4.0.0`)
- **Local Persistence**: Drift SQLite (`dhanpusthak.sqlite`) + `shared_preferences`, `ValueNotifier` reactive state & offline sync queues
- **Local Backup**: Optional File Manager JSON auto-backup/restore via `dhanpusthak_backup.json`
- **Security & Auth**: `local_auth` (Biometric) + pure-Dart FIPS-197 **AES-256-CTR** & **HMAC-SHA256** (`crypto`) with PBKDF2-HMAC-SHA256 key derivation
- **AI & Cloud**: Gemini & Groq REST APIs, Google Sign-In (`google_sign_in`), Google Sheets API v4 (`http`)
- **Utilities & Hardware**: `speech_to_text`, `google_mlkit_text_recognition`, `image_picker`, `file_picker`, `flutter_contacts`, `url_launcher`, `pdf`, `printing`, `share_plus`, `quick_actions`

---

## 💻 Building from Source

```bash
# 1. Clone the repository
git clone https://github.com/oprasannakumar/daily_finance_app.git
cd daily_finance_app

# 2. Install dependencies
flutter pub get

# 3. Run static analysis
flutter analyze --no-fatal-infos

# 4. Run tests
flutter test

# 5. Build split-ABI Release APKs
flutter build apk --release --split-per-abi --android-skip-build-dependency-validation
```

Output APKs:
- `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
- `build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk`

---

## 📄 License
This project is open source under the [MIT License](LICENSE).
