# Bhojan - First Time Setup Guide

This guide is for teammates who cloned or downloaded the project for the first time.

---

## 1) Prerequisites

Install these first:

- Node.js 20+ (recommended LTS)
- npm 10+
- PostgreSQL/Supabase database access
- Redis (local or remote)
- Flutter SDK 3.x (for frontend)
- Chrome (for Flutter web testing)

Check versions:

```bash
node -v
npm -v
flutter --version
```

---

## 2) Get the Code

Use one of these:

```bash
# Option A: clone
git clone https://github.com/valueworkers/Bhojan-app.git
cd Bhojan-app

# Option B: existing clone
git fetch origin
git checkout karthikkashyap-manager-patch-1
git pull
```

If you downloaded ZIP, extract and open the `Bhojan-app` folder as workspace root.

---

## 3) Backend First-Time Setup

### 3.1 Install dependencies

```bash
cd backend
npm install
```

Important:

- Do **not** run `npx prisma ...` before `npm install`.
- Running `npx prisma` without local deps can auto-download Prisma 7 and break this Prisma 5 schema.

### 3.2 Create `.env` (required)

`.env` is not committed to git.

```bash
# Windows PowerShell
Copy-Item .env.example .env

# macOS/Linux
cp .env.example .env
```

Now open `backend/.env` and fill at least:

- `DATABASE_URL`
- `REDIS_URL` (or `REDIS_HOST`/`REDIS_PORT` if used by your setup)
- `JWT_SECRET`
- `JWT_REFRESH_SECRET`

Optional but used in OTP/email flows:

- `FAST2SMS_API_KEY`
- `SENDGRID_API_KEY`
- `SENDGRID_FROM_EMAIL`
- `FRONTEND_URL`

### 3.3 Prisma setup

```bash
npm run prisma:generate
npm run prisma:push
```

If you need sample data:

```bash
npm run seed
```

### 3.4 Start backend

```bash
npm run start:dev
```

Expected:

- `Nest application successfully started`
- `Bhojan backend running on http://localhost:3000`

---

## 4) Frontend First-Time Setup

### 4.1 Install dependencies

```bash
cd ../frontend
flutter pub get
```

### 4.2 Verify API mode and env

Open `frontend/lib/core/config/app_config.dart` and set `useMockServices = false` when using the real backend.

API base URL and Supabase keys come from **`assets/app.env.example`** (bundled) and from **`--dart-define`** (wins over the file). Pass defines in your IDE run configuration or on the CLI so secrets are not committed. See `frontend/README.md` → Environment.

### 4.3 Run frontend

```bash
flutter run -d chrome
```

---

## 5) Smoke Test Checklist

After both services start:

1. Open app in browser.
2. Test OTP login.
3. Test guest signup.
4. Test employee signup using valid `employee_id` from DB roster.
5. Confirm home header shows user tenant (not hardcoded).

---

## 6) Common Errors and Fixes

### Error: `PrismaClientConstructorValidationError ... datasource "db" undefined`

Cause:

- `DATABASE_URL` missing in `backend/.env`.

Fix:

1. Copy `.env.example` to `.env`.
2. Fill `DATABASE_URL`.
3. Restart backend.

### Error: `P1012 ... datasource property url/directUrl is no longer supported`

Cause:

- Prisma 7 CLI was used on a Prisma 5 project (usually from running `npx prisma` before `npm install`).

Fix:

1. Install dependencies first: `npm install`.
2. Use project scripts instead of global `npx`:
   - `npm run prisma:generate`
   - `npm run prisma:push`

### Error: `EMPLOYEE_ID_NOT_FOUND`

Cause:

- Employee ID not present in active `employeeRoster`.

Fix:

- Use valid roster data (seeded/admin-uploaded), or seed DB first.

### Error: `EMPLOYEE_TENANT_LOCKED` (403)

Cause:

- An employee account tried to call `PATCH /auth/profile/default-tenant` or
  `PATCH /auth/profile/default-location` with a `tenant_id` different from their
  roster-assigned company.

Fix:

- Employees are bound to one company at signup. The `tenant_id` in the request body
  must match the employee's JWT `tenant_id`.
- Guests and regular users are not affected by this rule.

### OTP verify gives `VALIDATION_ERROR`

Fix:

- Ensure OTP is 6 digits.
- Ensure phone format is valid Indian number.
- Restart backend if recent DTO changes were pulled.

### Profile update gives `VALIDATION_ERROR`

Fix:

- Frontend must send custom settings under `preferences` object.

---

## 7) Useful Commands

Backend:

```bash
cd backend
npm run build
npm run test          # Jest unit / integration tests
npm run test:pw       # Playwright E2E tests (server must be running first)
npx prisma studio
```

Frontend:

```bash
cd frontend
flutter analyze
flutter test
```

---

## 8) Team Onboarding Rules

- Never commit `.env`.
- Always run `npm install` / `flutter pub get` after pulling.
- Run backend and frontend from separate terminals.
- If startup fails, verify env vars first before code changes.

---

## 9) Module Updates (ORD & NOTIF)

Summary of features and enhancements implemented from initial version to current patch:

### Module 3 & 5: Ordering System (ORD)
*   **Checkout & Multi-Payment**: Integrated Wallet payments with support for split payment logic (Wallet + UPI/Cash).
*   **Real-time Order Tracking**: Dynamic status lifecycle management (PLACED → ACCEPTED → READY → COMPLETED/CANCELLED) with instant feedback.
*   **Recurring Orders (Subscriptions)**: Implemented automated order generation for DAILY/WEEKLY subscriptions with pause/resume capability.
*   **Administrative Management**: Unified dashboards for Admins and Vendors to manage orders, handle cancellations with reasons, and view detailed status history.
*   **Tax & Subsidy Engine**: Dynamic tax rule application and tenant-specific subsidy calculations for corporate employees.

### Module 6: Notification Analytics (NOTIF)
*   **Multi-Channel Broadcast System**: Unified engine for PUSH (FCM), EMAIL (SendGrid), and SMS (Twilio/Fast2SMS) delivery.
*   **Advanced Segment Targeting**: Audience filtering by Tenant, Vendor, or specific User Roles (User/Vendor/Admin).
*   **Dynamic Reach Estimation**: Real-time audience size and reach percentage calculation in the composer before dispatching.
*   **Analytics Dashboard**: A state-of-the-art KPI dashboard showing real-time Sent, Delivered, Opened, and CTR metrics.
*   **Performance Trends**: Daily volume and engagement trend charts replacing all static placeholders with live database data.
*   **Channel Breakdown**: Detailed reporting per communication channel to analyze the effectiveness of Push vs. Email vs. SMS.
*   **Audit Logging**: Comprehensive delivery tracking for every single notification sent, including delivery/open timestamps.

