# Bhojan Backend

NestJS REST API for the Bhojan corporate food ordering platform.

## Setup

```bash
npm install
cp .env.example .env   # see Environment Variables below
npx prisma db push
npm run start:dev
```

Server runs on **http://localhost:3000**.

## Environment Variables

| Variable | Description |
|----------|-------------|
| `DATABASE_URL` | Supabase PostgreSQL pooler connection string (port 6543) |
| `DIRECT_URL` | Supabase direct DB connection string (port 5432, used by Prisma migrations) |
| `REDIS_URL` | Upstash / local Redis URL |
| `JWT_SECRET` | Secret for 15-minute access tokens |
| `JWT_REFRESH_SECRET` | Secret for 7-day refresh tokens |
| `FAST2SMS_API_KEY` | Fast2SMS key for phone OTPs |
| `SENDGRID_API_KEY` | SendGrid key for activation emails |
| `SENDGRID_FROM_EMAIL` | Verified sender address |
| `FRONTEND_URL` | Flutter deep-link base (for email links) |
| `PORT` | HTTP port (default 3000) |

## Scripts

```bash
npm run start:dev     # watch mode
npm run start:prod    # production
npm run build         # compile TypeScript
npm run test          # Jest unit / integration tests
npm run test:pw       # Playwright E2E tests (requires server running on :3000)
npm run test:e2e      # end-to-end tests
npm run test:cov      # coverage report
npx prisma studio     # DB GUI
```

## API Modules

### Module 1 — Auth & Administration

| Module | Routes | Notes |
|--------|--------|-------|
| User Auth | `POST /auth/*` | EP-01–16, JWT + OTP |
| Vendor Auth | `POST /vendor/auth/*` | EP-17–19 + self-reg |
| Admin Auth | `POST /admin/auth/*` | EP-20–21, role-based |
| Admin Vendors | `GET/POST /admin/vendors/*` | EP-27–29 + complete-reg |
| Admin Employees | `POST /admin/employees/*` | EP-24, 26 |
| Admin Delegation | `GET/POST /admin/delegations/*` | EP-30–32 |
| Admin Sessions | `GET /admin/sessions/*` | EP-33–34 |
| Audit Logs | `GET /admin/audit-logs` | EP-22–23 |
| Tenants | `GET /tenants/*` | EP-35–37 |

### Module 2 — Discovery

| Module | Routes | Notes |
|--------|--------|-------|
| Vendor Discovery | `GET /discovery/vendors` | EP-50, Redis-cached 120s per site |
| Menu | `GET /discovery/menu` | EP-51, tenant-scoped constraints |
| Item Detail | `GET /discovery/items/:id` | EP-53 |
| Search | `GET /discovery/search` | EP-52 |
| Recent Vendors | `GET /discovery/recent-vendors` | EP-54, USER only |
| Promotions | `GET/POST /discovery/promotions/*` | EP-55–56 |
| Default Tenant | `GET/PATCH /auth/profile/default-tenant` | EP-95/95b; employees locked to roster tenant |
| Default Location | `PATCH /auth/profile/default-location` | EP-98; employees locked to roster tenant |
| Sites | `GET /tenants/:id/sites` | EP-96 |
| Site Vendors | `GET /tenants/:id/sites/:id/vendors` | EP-97, subsidy badge |
| Admin Sites | `POST/PATCH/DELETE /admin/tenants/:id/sites/*` | EP-99–101 |
| Admin Vendor Mapping | `GET/POST/PATCH/DELETE /admin/tenants/:id/vendors/*` | EP-72–76 |
| Admin Promotions | `GET/POST/PATCH/DELETE /admin/discovery/promotions/*` | EP-85–89 |

> **Employee tenant lock (v1.6):** Accounts with `is_employee = true` are bound to their roster
> `tenant_id` at signup. `EP-95` and `EP-98` return `403 EMPLOYEE_TENANT_LOCKED` if the
> requested `tenant_id` differs from the employee's bound tenant. Site/vendor changes within
> the same tenant are still allowed.

## Vendor Self-Registration Endpoints (no auth required)

```
POST /vendor/auth/register     { business_name, email, phone, category }
POST /vendor/auth/request-otp  { phone }
POST /vendor/auth/verify-otp   { phone, otp }  → returns access_token + refresh_token
```

## Key Files

```
src/
├── vendor/
│   ├── controllers/vendor.controller.ts
│   ├── services/vendor.service.ts
│   └── dto/
├── admin/
│   ├── controllers/admin-vendor.controller.ts
│   ├── services/admin-vendor.service.ts
│   └── dto/
├── auth/services/jwt.service.ts
├── otp/services/otp.service.ts
└── prisma/schema.prisma
```

## Database

PostgreSQL managed on Supabase. Schema managed with Prisma.

To apply schema changes:
```bash
npx prisma db push          # non-interactive (CI / dev)
npx prisma migrate dev      # interactive with migration file
npx prisma generate         # regenerate client after schema edits
```
