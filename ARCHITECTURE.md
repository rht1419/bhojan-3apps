# Bhojan — System Architecture (Module 1 + Module 2)

This document describes **how the Bhojan codebase is structured today**: backend (NestJS), database (Prisma → PostgreSQL), supporting services (Redis, Bull queues), and frontend (single Flutter app hosting User, Vendor, and Admin surfaces). It separates **Module 1** (platform foundation) from **Module 2** (Discovery / DISC).

**Contract references (Module 2):** Treat **`BHOJAN_MODULE2_DISC_API_CONTRACTS.md`** (repo root) as the **single source of truth** for DISC endpoints, EP numbering, request/response shapes, and auth rules. For **who owns which EP** in implementation, see **`END_POINT_FOR_EACH.md`** (secondary; must match the contracts file).

---

## 1. Executive summary

| Layer | Technology | Role |
|--------|------------|------|
| API | NestJS (Node) | REST APIs, guards, validation, global envelope |
| Data | Prisma ORM → PostgreSQL | Single database, shared schema; tenant/site scoping in queries |
| Cache / sessions | Redis | Discovery caching; JWT blacklist check |
| Jobs | Bull (Redis) | Bulk employee upload; audit export |
| Mobile/Web client | Flutter + Riverpod + GoRouter | One repo; three route trees (user / vendor / admin) |

**Module 1** delivers identity, tenants, employees/roster, vendor onboarding skeleton, admin operations, RBAC, audit, OTP, and shared user profile concerns.

**Module 2 (DISC)** delivers tenant **sites**, **tenant ↔ vendor mappings**, employee/guest **discovery** (vendors, menu, search, promotions, recent vendors), **menu constraints** per tenant, **favourites**, **ratings**, **promotions** (+ analytics), and admin tooling for mappings and promotions.

**Important gap for production clarity:** There is **no `Order` model** in Prisma today. Ratings use `order_id` as a **string** (UUID-shaped for API validation). Full order lifecycle integration is a future module; ratings logic resolves `vendor_id` from existing rating rows or optional body fields as implemented in `ratings.service.ts`.

---

## 2. High-level architecture

```mermaid
flowchart TB
  subgraph clients["Flutter client (single app)"]
    U[User routes - discovery + auth + profile]
    V[Vendor routes - auth + menu + hours]
    A[Admin routes - employees + vendors + discovery admin]
  end

  subgraph api["NestJS API"]
    MW[TenantMiddleware - JWT decode to req]
    AUTH[AuthModule]
    TEN[TenantsModule]
    VND[VendorModule]
    ADM[AdminModule]
    MNU[MenuModule]
    DSC[DiscoveryModule]
    FAV[FavouritesModule]
    RTG[RatingsModule]
    OTP[OtpModule]
    AUD[AuditModule]
  end

  subgraph data["Data & infra"]
    PG[(PostgreSQL)]
    RD[(Redis)]
    BQ[Bull queues]
  end

  clients -->|HTTPS REST + Bearer JWT| api
  AUTH --> PG
  TEN --> PG
  VND --> PG
  ADM --> PG
  ADM --> BQ
  MNU --> PG
  DSC --> PG
  DSC --> RD
  FAV --> PG
  RTG --> PG
  OTP --> RD
  JWT[JwtStrategy] --> RD
```

---

## 3. Backend application shape

### 3.1 Bootstrap (`backend/src/main.ts`)

- Global **validation pipe** (`globalValidationPipe`).
- Global **exception filter** (`HttpExceptionFilter`) for consistent errors.
- Global **response interceptor** (`ResponseInterceptor`): successful controller returns are wrapped as `{ success: true, data: ... }` unless the payload already contains `success` (e.g. some auth responses).
- **CORS** allows configured localhost origins (extend for staging/production).
- Listens on `PORT` (default **3000**).

### 3.2 Root module (`backend/src/app.module.ts`)

Imports (order reflects dependency layout):

| Module | Purpose |
|--------|---------|
| `ConfigModule` | Environment variables |
| `JwtModule` | JWT signing/verification (global) |
| `BullModule` | Redis-backed job queues |
| `ScheduleModule` | Cron (e.g. delegation auto-revoke) |
| `PrismaModule` | DB access |
| `RedisModule` | Cache + token blacklist |
| `OtpModule` | OTP flows |
| `AuditModule` | Audit logging |
| `AuthModule` | User/guest auth, profile, password, contact, upgrade, deletion |
| `TenantsModule` | Tenant-scoped sites listing + admin site CRUD surfaces |
| `VendorModule` | Vendor-side registration/auth entrypoints |
| `AdminModule` | Ops admin: vendors, employees, delegation, discovery admin, analytics, processors |
| `MenuModule` | Vendor menu CRUD + operating hours |
| `DiscoveryModule` | User/guest discovery APIs + site vendor aggregation |
| `FavouritesModule` | User favourite vendors |
| `RatingsModule` | User ratings + vendor rating summaries |

### 3.3 Request pipeline: authentication & tenant context

1. **`TenantMiddleware`** (applied to `*`): If `Authorization: Bearer <jwt>` is present, it **verifies** the JWT and attaches to the request:
   - `req.userId` ← `payload.sub`
   - `req.tenantId` ← `payload.tenant_id`
   - `req.userRole` ← `payload.role`  
   Failures are **non-blocking** here; route guards enforce auth where required.

2. **`JwtAuthGuard` + Passport `JwtStrategy`**:
   - Extracts Bearer token.
   - Rejects if token is on Redis **`blacklist:<token>`** (logout/revocation path).

3. **`RolesGuard` + `@Roles(...)`**: Enforces allowed roles per handler (e.g. discovery for `GUEST` + `USER`, ratings for `USER`, vendor menus for `VENDOR`, admin routes for ops roles).

**JWT payload** carries identity and tenant membership as encoded claims (see `JwtPayload` / token issuance in `auth` services). Database remains the source of truth for permissions (`RolePermission`) and user state.

---

## 4. Module 1 — Platform foundation (detailed)

Module 1 is **everything that must exist before a tenant can onboard employees and vendors credibly**: identities, tenant boundary, roster, admin tooling, audit trail, and vendor account lifecycle entrypoints.

### 4.1 Domain areas (backend)

| Area | Nest module | Typical responsibilities |
|------|-------------|---------------------------|
| User & guest authentication | `AuthModule` (`/auth/*`) | Register, OTP verify, login (OTP request + password), refresh, logout, profile updates, password reset, contact change, guest→employee upgrade, account deletion, **default tenant** and **default location** patches used by Module 2 |
| Tenants & sites (read + admin CRUD) | `TenantsModule` (`/tenants/*`, `/admin/tenants/*`) | List sites for a tenant; admin creates/updates/deletes sites |
| Vendor onboarding / vendor auth entry | `VendorModule` (`/vendor/auth/*`) | Vendor-specific registration/login flows (paired with `VendorProfile` + documents in DB) |
| Operations admin | `AdminModule` (`/admin/*`) | Vendor pipeline, employee roster & **bulk upload** (Bull processor), delegation, discovery mapping & promotions ( overlaps Module 2 admin), audit export jobs |
| RBAC | Prisma `RolePermission` | Matrix of role × app-module permissions; seeded in `prisma/seed.ts` |
| Audit | `AuditModule` | Structured audit events for security/compliance narratives |
| OTP | `OtpModule` | OTP generation/verification backing auth flows |

### 4.2 Core Module 1 data concepts (Prisma)

- **`Tenant`**: Company/campus customer; unique `domain`; optional `schema_name` field (not separate DB in current implementation).
- **`TenantSettings`**: Subsidy and discovery-oriented settings (`subsidy_type`, `ordering_windows`, `is_discovery_enabled`, `allowed_meal_types`, etc.).
- **`User`**: All personas (SUPER_ADMIN, TECH_ADMIN, OPS_ADMIN, VENDOR, USER, GUEST). Links optionally to `tenant_id`; guests may have `tenant_id` null.
- **`UserProfile`**: Extended profile fields + preferences JSON.
- **`VendorProfile`**: Business-facing vendor record; **Module 2 discovery fields** (`cuisine`, `banner_url`, `avg_rating`, `rating_count`, `is_open`, `accepts_orders`) live here too — shared between Module 1 vendor lifecycle and Module 2 display.
- **`VendorDocument`**: KYC-style uploads for vendors.
- **`EmployeeRoster`**: Tenant-scoped roster rows for bulk validation / employee proofs.
- **`Session`**: Refresh tokens / session tracking.
- **`Delegation`**: Time-bound delegation between admins.
- **`AuditLog`**, **`BulkUploadLog`**, contact upgrade/deletion artifacts — operational footprint.

### 4.3 Background processing

- **Bull queues** registered in `AdminModule`: `employee-bulk-upload`, `audit-export`.
- **Cron**: `ScheduleModule` enabled for periodic tasks (e.g. delegation expiry).

---

## 5. Module 2 — Discovery (DISC) (detailed)

Module 2 answers: *“For this **tenant** and **site**, which **vendors** are visible, what do they serve, what promotions apply, what can be searched, and how do favourites/ratings behave?”*

### 5.1 Primary control plane: mappings & sites

- **`TenantSite`**: A physical/logical location inside a tenant (building/floor naming).
- **`TenantVendorMapping`**: **Authoritative join** for discovery:
  - `(tenant_id, site_id, vendor_id)` uniqueness
  - `is_visible`, `is_featured`, `display_order`
  - `vendor_id` references **`VendorProfile.id`** (not `User.id`)

**Isolation rule:** User-facing discovery queries **filter by `tenant_id` and usually `site_id`**. A vendor only appears for a tenant if a mapping row exists (and `is_visible`).

### 5.2 Menu & constraints

- **`MenuCategory`**, **`MenuItem`**, **`ItemVariant`**, **`ItemAddon`**: Owned by `VendorProfile.id`.
- **`MenuConstraint`**: Per-**tenant** overrides for a given vendor item (`is_visible`, `force_oos`, `max_qty_per_item`). Applied when serving menu through discovery (`DiscoveryService.getMenu` merges constraints).

### 5.3 Schedules & “open” state

- **`VendorSchedule`**: Per weekday open/close (stored as UTC HH:MM strings in schema comments; service layer handles presentation expectations).
- **`VendorProfile.is_open`**: Cached/open flag (updated via DB triggers per project conventions).

### 5.4 Promotions

- **`Promotion`**: Tenant-scoped; optional `site_id` (null → all sites).
- **`PromotionEvent`**: Click/impression-style telemetry.

### 5.5 Favourites & ratings

- **`UserFavourite`**: `(user_id, vendor_id)` unique; `vendor_id` → `VendorProfile.id`.
- **`VendorRating`**: `(user_id, order_id)` unique when `order_id` present; ties to `VendorProfile.id`. Flags → **`RatingFlag`** for moderation.

### 5.6 Discovery service behaviour (conceptual)

Implemented in `DiscoveryService`:

- **Vendor list**: Loads `TenantVendorMapping` for **`tenant_id` + `site_id`**, respects visibility, optional filters (`food_type`, `is_open`, sort).
- **Redis caching**: Vendor list keys like `site_vendors:<siteId>` when filters are default; menu keys `menu:<vendorId>:<tenantId>`; search keys scoped by tenant/site/query.
- **Site validation**: Ensures `TenantSite` belongs to `tenant_id` before returning vendors.
- **Guest vs employee**: `getSiteVendors` can adjust subsidy badge exposure by role (guest sees no subsidy).

### 5.7 HTTP surface (Module 2 user/guest)

| Concern | Controller base | Notes |
|---------|-----------------|-------|
| Discovery | `GET /discovery/*` | vendors, menu, search, item detail, promotions, click tracking, recent vendors, default-tenant |
| Site-scoped vendors | `GET /tenants/:tenantId/sites/:siteId/vendors` | Wraps site metadata + vendor list + subsidy behaviour |
| Sites listing | `GET /tenants/:tenantId/sites` | Location picker data |
| Favourites | `/discovery/favourites/vendors` | list/add/delete |
| Ratings | `/orders/ratings/me`, `/orders/:order_id/ratings` | USER role |

Admin Module 2 endpoints live under `/admin/discovery/*`, `/admin/tenant-vendor-mapping*`, tenant site admin routes, and analytics (`/admin/discovery/analytics/*`). Vendor-facing discovery ratings summaries live under `/vendor/discovery/ratings/*`.

---

## 6. Frontend architecture

### 6.1 Single Flutter application

- Entry: `frontend/lib/main.dart` → `MaterialApp.router` + `ProviderScope` (Riverpod).
- Routing: `frontend/lib/app/router.dart` — **one GoRouter** with three largely separated subtrees:
  - **User app**: auth → profile → **Module 2** (`/location-select`, vendor home, menu, search, favourites, ratings screens).
  - **Vendor app**: `/vendor/...` shell + menu/hours/profile/promotions.
  - **Admin app**: `/admin/...` shell + employees, vendors, audit, delegation, etc.

Vendor and admin branches bypass the user auth redirect logic (see `redirect` in `router.dart`).

### 6.2 Configuration

- `frontend/lib/core/config/app_config.dart`: `API_BASE_URL` (`--dart-define=API_BASE_URL=...`), default `http://localhost:3000`.
- Discovery-specific mock toggle: `frontend/lib/features/discovery/services/discovery_service.dart` — **`USE_MOCK`** (`--dart-define=USE_MOCK=false` for real backend).

### 6.3 Module 2 in the user UI (conceptual flow)

1. Authenticate (Module 1).
2. **Location selection**: loads sites (`/tenants/:id/sites`), may load default tenant (`/discovery/default-tenant`), saves default location (`PATCH /auth/profile/default-location`).
3. **Vendor home**: vendors + promotions + recent vendors — calls discovery + tenant site vendors endpoints.
4. **Menu / search / favourites / ratings**: respective discovery/favourites/orders routes.

---

## 7. Multi-tenancy & security model (as implemented)

- **Data model**: **One PostgreSQL database**, **shared schema**. Isolation is **logical**:
  - Tenant boundary on rows (`tenant_id` on mappings, sites, promotions, constraints, etc.).
  - User’s `tenant_id` (and guest `default_tenant_id`) participates in what they should request.
- **API boundary**: Discovery endpoints require the client to pass **`tenant_id` and `site_id`** (query or path) — controllers then **verify** site belongs to tenant where applicable.
- **Do not trust client alone for production hardening**: Recommended hardening (not all may be enforced everywhere yet) is to cross-check JWT tenant claims vs requested `tenant_id` for employee users on every Module 2 route.

**Vendor visibility:** A vendor appearing in tenant T requires **`TenantVendorMapping`** rows for T (per site). Global vendor catalog without mapping should not appear.

---

## 8. Observability & operations

- Request ingress logging exists in `main.ts` (debug-style line).
- **Audit logs** capture privileged actions (see `AuditAction` enum including Module 2 events).
- **Redis** TTLs configurable via env (e.g. `REDIS_VENDOR_LIST_TTL`, `REDIS_MENU_TTL` in discovery service).

---

## 9. Local development (quick reference)

| Component | Typical command / note |
|-----------|----------------------|
| Backend | `cd backend && npm run start:dev` |
| DB migrations / generate | Prisma commands in `backend/package.json` (`prisma:generate`, `prisma:push`, `seed`) |
| Seed demo data | `cd backend && npm run seed` |
| User app against real API | `flutter run ... --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=http://localhost:3000` |

Environment variables live in `backend/.env` (see `.env.example`). Database URLs target PostgreSQL (compatible with Supabase-hosted Postgres when configured).

---

## 10. Related documents

- **`BHOJAN_MODULE2_DISC_API_CONTRACTS.md`** (repo root) — **canonical Module 2 (DISC) API contract** (EP numbers, routes, bodies, errors). Always prefer this over spreadsheets or informal lists.
- `END_POINT_FOR_EACH.md` — contributor **ownership** only; must stay consistent with the contracts file above.
- `bhojan-module2-shreyas-postman-collection.json` — manual API testing collection.

---

## 11. Document maintenance

Update this file when:

- New Nest modules or major routes are added.
- Tenancy rules change (e.g. JWT vs query-param tenant enforcement).
- Order service is introduced (ratings should then join real `Order` rows).
- Frontend splits into multiple apps or adds a BFF.

---

*Generated from repository structure and implementation as of the current tree. For Module 2, **`BHOJAN_MODULE2_DISC_API_CONTRACTS.md`** is authoritative; code comments and `END_POINT_FOR_EACH.md` should match it (ownership split is secondary).*
