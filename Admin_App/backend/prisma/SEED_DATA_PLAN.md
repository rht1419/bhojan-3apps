# Bhojan — Fresh multi-tenant seed data plan (v2)

**Status:** Planning document only. **Do not run** `prisma db seed` or reset the database until you approve this file and say to implement.

**Goal:** Replace ad-hoc / overlapping seed data with **10 named IT tenants**, each with **its own vendor roster** (no vendor reused across tenants via `TenantVendorMapping`), **5–10 employees per tenant**, **10 guest users**, full **menus**, **schedules**, **promotional banners**, and supporting rows required for Module 2 discovery (sites, settings, mappings).

---

## 1. Canonical tenant list (exactly 10)

| # | Company (display name)     | `company_code` | Suggested `domain` (unique)   | Suggested `schema_name`   | Primary campus / city (for `TenantSettings.config` & sites) |
|---|----------------------------|----------------|-------------------------------|---------------------------|----------------------------------------------------------------|
| 1 | Capgemini                | CAPG           | `capgemini.bhojan.seed`       | `capgemini_campus`        | Bengaluru — Manyata                                          |
| 2 | Infosys                  | INFY           | `infosys.bhojan.seed`         | `infosys_campus`          | Bengaluru — Electronic City                                  |
| 3 | Tata Consultancy Services| TCS            | `tcs.bhojan.seed`             | `tcs_campus`              | Mumbai — Powai                                               |
| 4 | Wipro                    | WIPR           | `wipro.bhojan.seed`           | `wipro_campus`            | Bengaluru — Whitefield                                       |
| 5 | HCL Technologies         | HCL            | `hcl.bhojan.seed`             | `hcl_campus`                | Noida — Sector 126                                           |
| 6 | Accenture                | ACCN           | `accenture.bhojan.seed`       | `accenture_campus`        | Bengaluru — Outer Ring Road                                  |
| 7 | IBM                      | IBM            | `ibm.bhojan.seed`             | `ibm_campus`                | Bengaluru — EGL                                              |
| 8 | Cognizant                | CTS            | `cognizant.bhojan.seed`       | `cognizant_campus`        | Chennai — Sholinganallur                                     |
| 9 | Tech Mahindra            | TECHM          | `techmahindra.bhojan.seed`    | `techm_campus`             | Pune — Hinjewadi                                             |
| 10| LTIMindtree               | LTIM           | `ltimindtree.bhojan.seed`     | `ltim_campus`              | Mumbai — Airoli                                              |

**Removed from the “big 10” product slice (not in this plan):** `NovaNest`, `ZenMatrix`, and any duplicate “Infosys Bangalore / Wipro Whitefield” **real-looking** domains if you standardise on `*.bhojan.seed` only — avoids clashing with real SSO/email assumptions during demos.

---

## 2. Per-tenant counts (vendors & employees)

### 2.1 Vendors per tenant (exclusive to that tenant)

Each row is the number of **distinct** `VendorProfile` records that exist **only** for that tenant: one `User` (role `VENDOR`) + one `VendorProfile` + mapped **only** via `TenantVendorMapping` to that `tenant_id` (and that tenant’s `TenantSite`). **No** `TenantVendorMapping` row may point the same `vendor_id` at a second tenant.

| `company_code` | Planned vendor count | Notes |
|----------------|----------------------|--------|
| CAPG           | 8                    | Mix veg / South Indian / café / salad / global |
| INFY           | 7                    | High diversity cuisines                                         |
| TCS            | 10                   | Largest campus set                                              |
| WIPR           | 6                                                    |
| HCL            | 9                                                    |
| ACCN           | 8                                                    |
| IBM            | 7                                                    |
| CTS            | 10                                                   |
| TECHM          | 5                    | Minimum bound                                                   |
| LTIM           | 8                                                    |

**Total vendor businesses:** **78** (78 vendor users + 78 `VendorProfile` rows).

**Naming convention:** `{Company} — {Stall name}` e.g. `TCS — Powai Dosa House`, `Accenture — ORR Salad Co.` so UI clearly shows **company + vendor**.

### 2.2 Employees per tenant

| Rule | Value |
|------|--------|
| Role | `USER`, `is_employee: true`, `is_verified: true` |
| Count per tenant | **7** (within your 5–10 range; implementer may pick 5 or 10 per tenant if you prefer) |
| `employee_id` pattern | `{CODE}-EMP-{NNN}` e.g. `CAPG-EMP-001` … `CAPG-EMP-007` |
| `phone` pattern | Unique E.164; e.g. `+9198{tenantIndex}{employeeIndex}{pad}` — document final series in seed code |
| `email` | `{employee_id_lowercase}@{domain}` or `emp{nn}@{domain}` |

**Total tenant employees:** 10 × 7 = **70** `USER` employees.

### 2.3 Guest users (global)

| Rule | Value |
|------|--------|
| Count | **10** users, role `GUEST`, `tenant_id: null` |
| Purpose | Discovery as guest; assign varied `default_tenant_id` / `default_site_id` / optional `default_vendor_id` across the 10 tenants so flows are testable |
| `phone` | 10 unique numbers (separate block from employees) e.g. `+9197GUEST01` … `+9197GUEST10` (final digits in implementation) |

---

## 3. Platform & tenant admin users (minimal but complete)

| Role           | Count | Purpose |
|----------------|-------|---------|
| `SUPER_ADMIN`  | 1     | Cross-tenant |
| `TECH_ADMIN`   | 1     | Infra / settings |
| `OPS_ADMIN`    | 1–10  | **Option A:** one global OPS on a neutral tenant. **Option B:** one `OPS_ADMIN` per tenant (10) for tenant-scoped admin UX tests — recommend **Option B** if you test Capgemini vs TCS admin panels often |

**Recommendation:** **10 × `OPS_ADMIN`**, each `tenant_id` set to the matching company, with phones/emails distinct. Adds **10** users on top of employees.

**Total “people” summary (order of magnitude):**

| Bucket | Count |
|--------|-------|
| Vendors | 78 |
| Employees (`USER`) | 70 |
| Guests | 10 |
| OPS_ADMIN (per tenant) | 10 (recommended) |
| SUPER_ADMIN + TECH_ADMIN | 2 |
| **Approx. total users** | **170** |

---

## 4. `TenantSite` (per tenant)

For each of the 10 tenants:

| Field | Plan |
|-------|------|
| Count | **1 primary site** minimum; **optional 2nd site** (“Annex tower”) for 4 tenants (e.g. TCS, INFY, CTS, ACCN) to test `site_id` on promotions and discovery |
| `name` | `{Company} — Main cafeteria` and optional `{Company} — Annex food court` |
| `city` / `building` / `floor` | Align with §1 campus column |
| `display_order` | 1, 2 |

All `TenantVendorMapping` rows must reference a valid `site_id` for that tenant (or `null` only if product explicitly allows unassigned — today prefer **always set `site_id`** to primary site for consistency).

---

## 5. `TenantSettings` (per tenant)

Each tenant gets one `TenantSettings` row:

| Field | Example / rule |
|-------|----------------|
| `subsidy_per_meal` | Vary slightly by tenant (e.g. ₹60–₹90) |
| `subsidy_per_day_limit` | ~2× per-meal |
| `subsidy_reset_cycle` | `DAILY` |
| `meal_window_start` / `meal_window_end` | e.g. `07:00`–`22:00` |
| `wallet_enabled` | Mix `true` / `false` across tenants |
| `subsidy_type` | Mostly `FLAT`; 1–2 tenants `PERCENTAGE` |
| `ordering_windows` | JSON array: lunch + dinner slots |
| `allowed_meal_types` | JSON: `["BREAKFAST","LUNCH","DINNER"]` |
| `is_discovery_enabled` | `true` for all |
| `config` | JSON `{ "campus": "<city label>" }` |

---

## 6. Vendors — data to create per vendor

For **each** of the 78 vendors:

| Entity / field | Rule |
|----------------|------|
| `User` | `role: VENDOR`, `tenant_id`: **optional** — can match host tenant or null per your product rule; **must** have unique `phone`, `email` |
| `VendorProfile` | `business_name` per naming in §2.1; `cuisine`, `category`, `description`, `banner_url` / `logo_url` (placeholder URLs OK); `is_verified: true`, `accepts_orders: true` |
| `VendorSchedule` | **7 rows** per vendor (`day_of_week` 0–6); not `is_closed` for weekdays; sensible `open_time` / `close_time` (UTC strings per existing seed convention) |
| `TenantVendorMapping` | Exactly **one** row: `(tenant_id, site_id, vendor_id)` for **that** tenant only; `is_visible: true`; vary `is_featured` / `display_order` |
| `MenuCategory` | **3–4** categories per vendor (e.g. Meals, Breakfast, Beverages, Snacks) — unique per `(vendor_id, name)` |
| `MenuItem` | **4–8** items per category; mix `FoodType` (`VEG`, `NON_VEG`, `VEGAN`); `base_price` realistic; `attributes` JSON with calories / spice_level where applicable |
| `ItemVariant` | At least **30%** of items get 1–2 variants (Half/Full) |
| `ItemAddon` | At least **20%** of items get 1 optional addon |
| `VendorDocument` | Optional: 1–2 rows `PENDING` for a subset (FSSAI / GST) — only if you want KYC-style UI |

**GST uniqueness:** Each vendor needs a **unique** `gstin` (and unique `fssai_number` if set) across all profiles.

---

## 7. Promotions (banners) — must not be missing

For **each** of the 10 tenants, create **at least 3** `Promotion` rows (more is fine):

| # | `site_id` | `target_type` | Purpose |
|---|-----------|---------------|---------|
| A | `null`    | `VENDOR` or generic | Tenant-wide banner: “Welcome to {Company} on Bhojan” |
| B | Primary site UUID | `VENDOR` | CTA to a **specific** mapped vendor (`target_id` = that `VendorProfile.id`) |
| C | Primary or second site | `MENU_ITEM` or `MENU_CATEGORY` | Deep-link promo for a real `target_id` under a tenant-mapped vendor |

**Fields to set:** `title`, `image_url` (placeholder), `cta_text`, `start_at` / `end_at` (wide window, e.g. seed year + 1 year), `is_active: true`, `display_order`, `created_by` → an `OPS_ADMIN` or `SUPER_ADMIN` user for that tenant.

**Optional:** `PromotionEvent` rows are **not** required for initial seed (analytics can stay empty).

---

## 8. Favourites, ratings, roster (optional but recommended)

| Entity | Plan |
|--------|------|
| `UserFavourite` | For **5–10 employees** spread across tenants, insert **2 favourites** each pointing only to **vendors mapped to their tenant** (fixes cross-tenant favourite bugs) |
| `VendorRating` | Optional: **only** if you have `order_id` uniqueness satisfied; otherwise skip or use nullable `order_id` if schema allows — **check** `@@unique([user_id, order_id])` before seeding |
| `EmployeeRoster` | Optional mirror of employees for roster / bulk-upload demos (`tenant_id`, `employee_id`, `email`, `full_name`) |

---

## 9. Global seed prerequisites (non-tenant)

| Data | Action |
|------|--------|
| `RolePermission` | Keep existing matrix logic (seed all `AppModule` × roles as today) |
| `TenantSsoConfig` | **Skip** in v2 unless you need SSO demos (reduces secrets / noise) |
| Password | Single dev password e.g. `Test@1234` (bcrypt), documented in `README` / internal wiki only |

---

## 10. Database reset before applying this seed

When you approve implementation, the implementer should:

1. **Backup** any real data.
2. **Reset** dev DB: `npx prisma migrate reset` (drops data, reapplies migrations, runs `seed`) **or** truncate all tables in dependency-safe order — **same outcome: empty DB then new `seed.ts`**.
3. Replace `prisma/seed.ts` (or add `seed.v2.ts` + package.json script) so it **only** creates the v2 graph (no legacy Infosys-only vendors shared everywhere).

---

## 11. Verification checklist (after seed runs)

- [ ] Exactly **10** tenants with codes **CAPG, INFY, TCS, WIPR, HCL, ACCN, IBM, CTS, TECHM, LTIM** and unique `domain`.
- [ ] Vendor counts per tenant match §2.1; **no** `vendor_id` appears in `TenantVendorMapping` for **two** different `tenant_id`s.
- [ ] Each tenant has **≥1** `TenantSite`; mappings use those `site_id`s.
- [ ] Each tenant has **7** `USER` employees (or your final choice 5–10).
- [ ] **10** `GUEST` users exist with unique phones.
- [ ] Every vendor has schedules + categories + items; counts in §6.
- [ ] Every tenant has **≥3** promotions with valid `tenant_id`, dates, and `image_url`.
- [ ] `GET /discovery/default-tenant` and site/vendor discovery flows return **only** that tenant’s vendors when scoped correctly.
- [ ] Redis: flush or restart after reset so **no stale `favourites:*` keys** from old user IDs.

---

## 12. Parity with current `seed.ts` (optional demo rows)

If you still need **non–Module-2** demos, add **after** core data:

| Model | Suggestion |
|-------|------------|
| `Session` | Skip (tokens should be created by auth flows) or 1 short-lived dev session only |
| `Delegation` | 0–1 example between two admins |
| `ContactChangeRequest` | 0–1 `PENDING` example |
| `GuestUpgradeRequest` | 0–1 example guest → tenant |
| `BulkUploadLog` | 1 `COMPLETED` row per tenant with synthetic `gcs_path` |
| `AuditLog` | Small `createMany` of generic actions (optional) |
| `MenuConstraint` | 1–2 rows: hide one item for one tenant, or `force_oos` for OOS UI tests |
| `VendorRating` | Only if `order_id` nullable or you create synthetic `order_id` values that satisfy `@@unique([user_id, order_id])` — otherwise **omit** |

---

## 13. Out of scope for this plan (unless you ask later)

- Production PII or real company domains.
- Full `Order` / payment flows.
- SSO IdP secrets.
- Large binary uploads (use HTTPS placeholder images only).

---

## 14. Document change log

| Version | Date | Author | Notes |
|---------|------|--------|-------|
| v2 plan | 2026-05-02 | Product / eng | Initial multi-tenant exclusive roster + guests + promos |

---

**Next step:** Review tables §1–§7. When you are satisfied, say **“implement seed v2”** (or similar); then the repo `seed.ts` will be rewritten to match this plan **without** re-adding this checklist to runtime.
