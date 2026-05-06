# BHOJAN – MODULE 2 · DISC (Discovery) · API Contracts

> **Authoritative spec:** This document is the **single source of truth** for Module 2 discovery-related REST APIs. Implementations and Flutter constants should match it; see the [Changelog](#changelog) for the active version.
>
> **Endpoint numbering continues from Module 1** (EP-01 … EP-49).
> All Module 2 endpoints start at **EP-50**.
>
> **Auth notation**
> `Bearer` = valid JWT required.
> Roles listed are the **minimum** required role; higher roles always inherit access.
> `GUEST | USER` = either role accepted.
>
> **ID semantics (important)**
> In all Module 2 contracts, every `vendor_id` refers to `vendor_profiles.id` (not `users.id`).

---

## Contents

| Section | Endpoints |
|---------|-----------|
| [§1 Discovery – User/Guest](#1-discovery--userguest) | EP-50 → EP-57 |
| [§2 Favourites – User/Guest](#2-favourites--userguest) | EP-58 → EP-60 |
| [§3 Vendor Menu Management](#3-vendor-menu-management) | EP-61 → EP-67, X-01 → X-02 |
| [§4 Ratings & Reviews](#4-ratings--reviews) | EP-68 → EP-71, X-03 |
| [§5 Admin – Tenant-Vendor Mapping](#5-admin--tenant-vendor-mapping) | EP-72 → EP-76 |
| [§6 Admin – Tenant Discovery Config](#6-admin--tenant-discovery-config) | EP-77 → EP-78 |
| [§7 Admin – Menu Curation](#7-admin--menu-curation) | EP-79 → EP-82 |
| [§8 Admin – Vendor Visibility Controls](#8-admin--vendor-visibility-controls) | EP-84 |
| [§9 Admin – Promotions Management](#9-admin--promotions-management) | EP-85 → EP-89 |
| [§10 Admin – Ratings Moderation](#10-admin--ratings-moderation) | EP-90 → EP-92 |
| [§11 Admin – Discovery Analytics](#11-admin--discovery-analytics) | EP-93 → EP-94 |
| [§12 User – Default Tenant](#12-user--default-tenant) | EP-95 |
| [§13 Tenant Sites (Floors/Locations)](#13-tenant-sites-floorslocations) | EP-96 → EP-101 |
| [Changelog](#changelog) | — |

---

## 1 · Discovery – User/Guest

### EP-50 `GET /discovery/vendors`
List all vendors assigned and visible for a tenant, enriched with rating, open status, subsidy, and featured state.

**Auth:** `Bearer` — `GUEST | USER`

**Query Params:**

| Param | Type | Required | Description |
|-------|------|----------|-------------|
| `tenant_id` | `uuid` | ✅ | Tenant to scope the list |
| `site_id` | `uuid` | ✅ | Floor / location to filter vendors by |
| `food_type` | `VEG\|NON_VEG\|VEGAN\|JAIN` | ❌ | Food type filter |
| `is_open` | `boolean` | ❌ | Only open vendors |
| `sort_by` | `rating\|display_order` | ❌ | Sort by avg rating DESC, or explicit display order |
| `page` | `number` | ❌ | Page number (default 1) |

**Redis Cache:** `site_vendors:{site_id}` — TTL 120s
Kill-switch: if `tenant_settings.is_discovery_enabled = false` → returns `[]`

**Response `200`:**
```json
{
  "data": [
    {
      "vendor_profile_id": "uuid",
      "business_name": "Green Bites",
      "cuisine": "North Indian",
      "logo_url": "https://cdn.../logo.jpg",
      "banner_url": "https://cdn.../banner.jpg",
      "is_open": true,
      "avg_rating": 4.2,
      "rating_count": 87,
      "is_featured": true,
      "display_order": 1,
      "subsidy_per_meal": 80,
      "subsidy_type": "FLAT",
      "accepts_orders": true
    }
  ],
  "total": 6,
  "page": 1
}
```

**Sort order:** open → featured → `display_order` → `avg_rating DESC`
Closed vendors appended at the bottom with `is_open: false`.

---

### EP-51 `GET /discovery/menu`
Full menu for a vendor scoped to a tenant. Applies per-tenant constraints (`menu_constraints`). Cached in Redis.

**Auth:** `Bearer` — `GUEST | USER`

**Query Params:**

| Param | Type | Required |
|-------|------|----------|
| `vendor_profile_id` | `uuid` | ✅ |
| `tenant_id` | `uuid` | ✅ |

**Redis Cache:** `menu:{vendor_id}:{tenant_id}` — TTL 300s
**Supabase Realtime:** Client subscribes to channel `menu:{vendor_profile_id}` (same UUID as the `vendor_profile_id` query param) for live OOS events. Broadcast event name: `oos`. Payload: `{ "vendor_id": "<vendor_profiles.id>", "item_id": "<uuid>", "is_available": <boolean> }` (`vendor_id` is the vendor profile UUID; see `menu-realtime.service.ts`).
**Flutter env:** Bundled `frontend/assets/app.env.example` is loaded at runtime; set `SUPABASE_URL` + `SUPABASE_ANON_KEY` (public anon key from Supabase Dashboard) there for non-secret defaults, or prefer `--dart-define=SUPABASE_URL` / `--dart-define=SUPABASE_ANON_KEY` (overrides file). Local `assets/app.env` is gitignored and not loaded. Realtime is off until both URL and anon key resolve non-empty and `Supabase.initialize` succeeds.

**Response `200`:**
```json
[
  {
    "category_name": "Mains",
    "display_order": 1,
    "items": [
      {
        "id": "uuid",
        "name": "Paneer Butter Masala",
        "description": "Creamy north Indian curry",
        "base_price": 180,
        "food_type": "VEG",
        "image_url": "https://...",
        "is_available": true,
        "attributes": {
          "calories_kcal": 480,
          "protein_g": 18,
          "is_healthy": false,
          "spice_level": 2
        },
        "variants": [
          { "id": "uuid", "name": "Half", "price_delta": -40 },
          { "id": "uuid", "name": "Full", "price_delta": 0 }
        ],
        "addons": [
          { "id": "uuid", "name": "Extra Butter", "price": 20, "is_required": false }
        ],
        "max_qty_per_item": 2
      }
    ]
  }
]
```

> **Note:** `vendor_profile_id` is **not** included in item objects (items are scoped to the vendor by the query param). If you need the vendor ID, use `vendor_profile_id` from the query parameter.

Constraint rules applied server-side:
- `is_visible = false` → item excluded from response
- `force_oos = true` → `is_available` overridden to `false`
- `max_qty_per_item` → included in item object if set

---

### EP-52 `GET /discovery/search`
Search vendors and menu items within a tenant, with filters and sort options.

**Auth:** `Bearer` — `GUEST | USER`

**Query Params:**

| Param | Type | Required | Description |
|-------|------|----------|-------------|
| `q` | `string` | ✅ | Search term |
| `tenant_id` | `uuid` | ✅ | Tenant scope |
| `category_id` | `uuid[]` | ❌ | Filter by menu category |
| `min_rating` | `3\|4\|4.5` | ❌ | Minimum avg rating |
| `veg_only` | `boolean` | ❌ | Only VEG items |
| `is_open` | `boolean` | ❌ | Only open vendors |
| `sort_by` | `price_asc\|price_desc\|low_calorie\|high_protein` | ❌ | Sort order |
| `page` | `number` | ❌ | Pagination (default 1) |

**DB:** `ILIKE %q%` with `pg_trgm` index on `business_name` and `menu_items.name`.
Calorie/protein sort uses `(attributes->>'calories_kcal')::int` with GIN index.

**Response `200`:**
```json
{
  "vendors": [
    { "id": "uuid", "business_name": "...", "cuisine": "...", "avg_rating": 4.1, "is_open": true }
  ],
  "items": [
    { "id": "uuid", "name": "...", "base_price": 120, "vendor_name": "...", "food_type": "VEG" }
  ],
  "total_vendors": 2,
  "total_items": 5
}
```

---

### EP-53 `GET /discovery/items/:id`
Single item detail. **Fallback only** — normally data is preloaded from `EP-51` menu cache.

**Auth:** `Bearer` — `GUEST | USER`

**Response `200`:** Full item object (same shape as EP-51 item, including variants and addons).

---

### EP-54 `GET /discovery/recent-vendors`
Returns the top N vendors the user recently ordered from, scoped to the selected tenant.

**Auth:** `Bearer` — `USER` (not applicable for GUEST — no order history)

**Query Params:**

| Param | Type | Required | Default |
|-------|------|----------|---------|
| `tenant_id` | `uuid` | ✅ | — |
| `limit` | `number` | ❌ | 5 |

**Module Dependency Note:** This endpoint is order-history driven and depends on Module 3 order tables.
Until Module 3 ships, backend may return an empty array (`[]`) as a temporary/stub behavior.

**DB (Module 3 target):** `GROUP BY vendor_id ORDER BY MAX(created_at) DESC` on `order_history` joined with `tenant_vendor_mapping` (visibility check).

**Response `200`:**
```json
[
  {
    "vendor_profile_id": "uuid",
    "business_name": "Green Bites",
    "logo_url": "https://...",
    "last_ordered_at": "2026-04-20T12:30:00Z",
    "is_open": true
  }
]
```

---

### EP-55 `GET /discovery/promotions`
Active promotional banners for the selected tenant.

**Auth:** `Bearer` — `GUEST | USER`

**Query Params:**

| Param | Type | Required |
|-------|------|----------|
| `tenant_id` | `uuid` | ✅ |

**Filter:** `is_active = true AND start_at <= NOW() AND end_at >= NOW()`
**Sort:** `display_order ASC`

**Response `200`:**
```json
[
  {
    "id": "uuid",
    "title": "Lunch Special – 20% Off",
    "image_url": "https://...",
    "cta_text": "Order Now",
    "target_type": "VENDOR",
    "target_id": "uuid"
  }
]
```

---

### EP-56 `POST /discovery/promotions/:promotion_id/click`
Track a user click on a promotion banner.

**Auth:** `Bearer` — `GUEST | USER`

**Response `201`:** `{ "success": true }`

Inserts a row into `promotion_events` with `event_type = CLICK`.

---

### EP-95b `GET /discovery/default-tenant`
Read the authenticated user's currently stored default tenant.

**Auth:** `Bearer` — `GUEST | USER`

**Response `200`:**
```json
{ "default_tenant_id": "uuid | null" }
```

> **Companion to EP-95 (PATCH):** EP-95 *sets* the default tenant; this GET *reads* it back. Used on app startup to auto-select the last-used tenant without requiring a full profile fetch.

---

### EP-57 `GET /tenants/:id/settings` *(Module 1 EP-36 — reused)*
Returns tenant settings including Module-2 fields (`subsidy_type`, `ordering_windows`, `is_discovery_enabled`, `allowed_meal_types`).
No change to endpoint path or auth; response extended with new fields.

---

## 2 · Favourites – User/Guest

### EP-58 `GET /discovery/favourites/vendors`
List the authenticated user's favourite vendors.

**Auth:** `Bearer` — `GUEST | USER`

**Response `200`:**
```json
[
  {
    "vendor_profile_id": "uuid",
    "business_name": "Green Bites",
    "logo_url": "https://...",
    "cuisine": "North Indian",
    "avg_rating": 4.2,
    "favourited_at": "2026-04-15T08:00:00Z"
  }
]
```

---

### EP-59 `POST /discovery/favourites/vendors`
Add a vendor to favourites.

**Auth:** `Bearer` — `GUEST | USER`

**Body:**
```json
{ "vendor_profile_id": "uuid" }
```

**Response `201`:** `{ "success": true }`
**Error `409`:** Already in favourites.

---

### EP-60 `DELETE /discovery/favourites/vendors/:vendor_id`
Remove a vendor from favourites.

**Auth:** `Bearer` — `GUEST | USER`

**Response `200`:** `{ "success": true }`

---

## 3 · Vendor Menu Management

### EP-61 `GET /vendor/menu/items`
List all menu items for the authenticated vendor, grouped by category.

**Auth:** `Bearer` — `VENDOR`

**Response `200`:** Same shape as EP-51 but without tenant constraint filtering (vendor sees all own items including hidden/OOS).

---

### EP-62 `GET /vendor/menu/categories`
List all categories the vendor has created.

**Auth:** `Bearer` — `VENDOR`

**Response `200`:**
```json
[
  { "id": "uuid", "name": "Starters", "display_order": 1, "is_active": true, "item_count": 4 }
]
```

---

### EP-63 `POST /vendor/menu/categories`
Create a new menu category.

**Auth:** `Bearer` — `VENDOR`

**Body:**
```json
{ "name": "Beverages", "display_order": 3 }
```

**Validation:** `name` required, unique per vendor.
**Response `201`:** Created category object.

---

### EP-64 `POST /vendor/menu/items`
Add a new menu item.

**Auth:** `Bearer` — `VENDOR`

**Body:**
```json
{
  "name": "Paneer Butter Masala",
  "category_id": "uuid",
  "base_price": 180,
  "food_type": "VEG",
  "description": "Creamy curry",
  "attributes": {
    "calories_kcal": 480,
    "protein_g": 18,
    "is_healthy": false,
    "spice_level": 2
  },
  "variants": [
    { "name": "Half", "price_delta": -40 },
    { "name": "Full", "price_delta": 0 }
  ],
  "addons": [
    { "name": "Extra Butter", "price": 20, "is_required": false }
  ]
}
```

**Validation:** `base_price > 0`, `food_type` must be valid `FoodType` enum, `category_id` must belong to this vendor.
**Side-effects:** Invalidates Redis `menu:{vendor_id}:*`.
**Response `201`:** Created item object.

---

### EP-65 `PATCH /vendor/menu/items/:id`
Update an existing menu item (partial update).

**Auth:** `Bearer` — `VENDOR`

**Body:** Any subset of EP-64 body fields.
**Side-effects:** Invalidates Redis `menu:{vendor_id}:*`.
**Response `200`:** Updated item object.

---

### EP-66 `PATCH /vendor/menu/items/:id/availability`
Toggle item availability. Triggers a Supabase Realtime broadcast so user apps see OOS instantly.

**Auth:** `Bearer` — `VENDOR`

**Body:**
```json
{ "is_available": false }
```

**Side-effects:**
- `UPDATE menu_items SET is_available = ?`
- Supabase Realtime broadcast: `channel=menu:{vendor_id}` (see ID semantics), event `oos`, payload `{ vendor_id, item_id, is_available }`
- Invalidates Redis `menu:{vendor_id}:*`
- Audit log: `ITEM_AVAILABILITY_CHANGED`

**Response `200`:** `{ "success": true, "item_id": "uuid", "is_available": false }`

---

### EP-67 `DELETE /vendor/menu/items/:id`
Soft-delete a menu item (`is_active = false`).

**Auth:** `Bearer` — `VENDOR`

**Response `200`:** `{ "success": true }`
**Side-effects:** Invalidates Redis `menu:{vendor_id}:*`.

---

### X-01 `GET /vendor/hours`
Read the authenticated vendor's weekly schedule.

**Auth:** `Bearer` — `VENDOR`

**Response `200`:**
```json
{
  "timezone": "UTC",
  "hours": [
    { "day_of_week": 0, "open_time": "03:30", "close_time": "11:30", "is_closed": false },
    { "day_of_week": 1, "open_time": "03:30", "close_time": "11:30", "is_closed": false }
  ]
}
```

**Note:** Backend returns UTC (`HH:MM`). Frontend converts to IST for display.

---

### X-02 `PUT /vendor/hours`
Upsert full weekly schedule for authenticated vendor.

**Auth:** `Bearer` — `VENDOR`

**Body:**
```json
{
  "timezone": "IST",
  "hours": [
    { "day_of_week": 0, "open_time": "09:00", "close_time": "17:00", "is_closed": false },
    { "day_of_week": 1, "open_time": "09:00", "close_time": "17:00", "is_closed": false },
    { "day_of_week": 2, "open_time": "09:00", "close_time": "17:00", "is_closed": false },
    { "day_of_week": 3, "open_time": "09:00", "close_time": "17:00", "is_closed": false },
    { "day_of_week": 4, "open_time": "09:00", "close_time": "17:00", "is_closed": false },
    { "day_of_week": 5, "open_time": "09:00", "close_time": "17:00", "is_closed": true },
    { "day_of_week": 6, "open_time": "09:00", "close_time": "17:00", "is_closed": true }
  ]
}
```

**Behavior:** Frontend sends IST; backend normalizes and stores UTC in `vendor_schedules`.
**Response `200`:** `{ "success": true }`

---

## 4 · Ratings & Reviews

### EP-68 `POST /orders/:order_id/ratings`
Submit a rating (and optional review) for a delivered order.

**Auth:** `Bearer` — `USER`

**Eligibility check:** Order must exist, belong to `jwt.sub`, and have status `DELIVERED`.
**Upsert behaviour:** If a rating for this `order_id` already exists for the user it is updated (not duplicated).

**Body:**
```json
{
  "rating": 4,
  "review": "Great food, slightly late delivery."
}
```

**Validation:** `rating` integer 1–5, `review` optional max 500 chars.
**Side-effects:** Recomputes `avg_rating` and `rating_count` for vendor (async job or inline aggregation).
**Response `201`:** `{ "success": true, "rating_id": "uuid" }`

---

### EP-69 `PUT /orders/:order_id/ratings`
Edit an existing rating.

**Auth:** `Bearer` — `USER`

**Body:** Same as EP-68.
**Response `200`:** `{ "success": true }`

---

### EP-70 `GET /orders/ratings/me`
List all ratings the authenticated user has submitted.

**Auth:** `Bearer` — `USER`

**Response `200`:**
```json
[
  {
    "rating_id": "uuid",
    "order_id": "uuid",
    "vendor_name": "Green Bites",
    "rating": 4,
    "review": "Great food",
    "created_at": "2026-04-20T13:00:00Z"
  }
]
```

---

### EP-71 `GET /vendor/discovery/ratings/summary`
Vendor's own rating summary.

**Auth:** `Bearer` — `VENDOR`

**Response `200`:**
```json
{
  "avg_rating": 4.2,
  "total_ratings": 87,
  "breakdown": { "5": 40, "4": 30, "3": 10, "2": 5, "1": 2 }
}
```

### X-03 `GET /vendor/discovery/ratings/reviews`
Paginated review feed for the authenticated vendor.

**Auth:** `Bearer` — `VENDOR`

**Query Params:** `page` (default 1), `filter_rating` (1–5, optional)

**Response `200`:**
```json
[
  {
    "rating_id": "uuid",
    "rating": 5,
    "review": "Loved the biryani!",
    "user_name": "Riya K.",
    "created_at": "2026-04-19T14:00:00Z"
  }
]
```

---

## 5 · Admin – Tenant-Vendor Mapping

### EP-72 `GET /admin/tenants/:id/vendors`
All vendors currently assigned to a tenant with their mapping config.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Response `200`:**
```json
[
  {
    "mapping_id": "uuid",
    "vendor_profile_id": "uuid",
    "business_name": "Green Bites",
    "cuisine": "North Indian",
    "logo_url": "...",
    "display_order": 1,
    "is_featured": true,
    "is_visible": true
  }
]
```

---

### EP-73 `GET /admin/tenants/:id/vendors/unassigned`
Vendors not yet mapped to the specified tenant.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Response `200`:** Array of `{ vendor_profile_id, business_name, cuisine, logo_url }`.

---

### EP-74 `POST /admin/tenant-vendor-mapping`
Assign a vendor to a tenant.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Body:**
```json
{
  "tenant_id": "uuid",
  "vendor_profile_id": "uuid",
  "site_id": "uuid",
  "display_order": 1,
  "is_featured": false,
  "is_visible": true
}
```

> `site_id` is optional — specifies which floor/location this vendor is assigned to.

**Error `409`:** Mapping already exists.
**Side-effects:** Invalidates Redis `site_vendors:{site_id}` (or all affected sites). Audit log: `VENDOR_ASSIGNED`.
**Response `201`:** Created mapping object.

---

### EP-75 `PATCH /admin/tenant-vendor-mapping/:id`
Update mapping config (display order, featured, visibility).

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Body:** Partial — any of `{ display_order?, is_featured?, is_visible? }`.
> `is_visible: false` is the canonical tenant-scoped hide operation (previously tracked as EP-83).
**Side-effects:** Invalidates Redis `site_vendors:{site_id}` (or all affected sites).
**Response `200`:** Updated mapping object.

---

### EP-76 `DELETE /admin/tenant-vendor-mapping/:id`
Remove a vendor from a tenant (hard delete of mapping row).

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Side-effects:** Invalidates Redis `site_vendors:{site_id}` (or all affected sites). Audit log: `VENDOR_REMOVED`.
**Response `200`:** `{ "success": true }`

---

## 6 · Admin – Tenant Discovery Config

### EP-77 `GET /admin/tenants/:id/settings` *(Module 1 EP-36 — extended)*
Returns full `tenant_settings` including new Module-2 fields.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Response extensions (new fields):**
```json
{
  "subsidy_type": "FLAT",
  "ordering_windows": [
    { "slot": "lunch", "from": "11:00", "to": "14:00" }
  ],
  "is_discovery_enabled": true,
  "allowed_meal_types": ["BREAKFAST", "LUNCH", "DINNER"]
}
```

---

### EP-78 `PATCH /admin/tenants/:id/settings`
Update discovery configuration for a tenant.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Body (all optional):**
```json
{
  "subsidy_per_meal": 80,
  "subsidy_type": "FLAT",
  "ordering_windows": [
    { "slot": "lunch", "from": "11:00", "to": "14:00" }
  ],
  "is_discovery_enabled": true,
  "allowed_meal_types": ["LUNCH"]
}
```

**Side-effects:**
- Invalidates Redis `tenant_settings:{tenant_id}` and `site_vendors:{site_id}` (or all affected sites)
- Audit log: `TENANT_SETTINGS_UPDATED`

**Response `200`:** Updated `tenant_settings` object.

---

## 7 · Admin – Menu Curation

### EP-79 `GET /admin/menu-curation`
All menu items for a vendor at a tenant, with constraint state merged in.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Query Params:**

| Param | Type | Required |
|-------|------|----------|
| `tenant_id` | `uuid` | ✅ |
| `vendor_id` | `uuid` | ✅ |

**Response `200`:** Array of items, each with a `constraint` object:
```json
{
  "item_id": "uuid",
  "vendor_profile_id": "uuid",
  "name": "Paneer Butter Masala",
  "food_type": "VEG",
  "base_price": 180,
  "constraint": {
    "id": "uuid",
    "is_visible": true,
    "force_oos": false,
    "max_qty_per_item": null
  }
}
```
If no constraint row exists, `constraint` defaults to `{ is_visible: true, force_oos: false, max_qty_per_item: null }`.

---

### EP-80 `POST /admin/menu-curation`
Create a constraint override for an item at a tenant.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Body:**
```json
{
  "tenant_id": "uuid",
  "vendor_id": "uuid",
  "item_id": "uuid",
  "is_visible": false,
  "force_oos": false,
  "max_qty_per_item": 2
}
```

**Side-effects:** Invalidates Redis `menu:{vendor_id}:{tenant_id}`. Audit log: `MENU_CURATED`.
**Response `201`:** Created constraint object.

---

### EP-81 `PATCH /admin/menu-curation/:id`
Update an existing constraint.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Body:** Partial — any of `{ is_visible?, force_oos?, max_qty_per_item? }`.
**Side-effects:** Invalidates Redis `menu:{vendor_id}:{tenant_id}`.
**Response `200`:** Updated constraint object.

---

### EP-82 `DELETE /admin/menu-curation/:id`
Remove a constraint (resets item to vendor defaults for this tenant).

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Side-effects:** Invalidates Redis `menu:{vendor_id}:{tenant_id}`.
**Response `200`:** `{ "success": true }`

---

## 8 · Admin – Vendor Visibility Controls

### EP-84 `PATCH /admin/vendors/:id` *(Module 1 EP-27 extended)*
Platform-wide vendor hide/unhide.

**Body:**
```json
{ "is_active": false }
```

**Side-effects:** Invalidates Redis `site_vendors:*` (all sites). Vendor hidden platform-wide.

> **Full suspend** uses `POST /admin/vendors/:id/suspend` (EP-28, Module 1).

---

## 9 · Admin – Promotions Management

### EP-85 `GET /admin/discovery/promotions`
All promotions for a tenant.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Query Params:** `tenant_id` (required), `is_active` (optional boolean filter)

**Response `200`:** Array of promotion objects including `start_at`, `end_at`, `display_order`, and `event_count`.

---

### EP-86 `POST /admin/discovery/promotions`
Create a new promotional banner.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Body:**
```json
{
  "tenant_id": "uuid",
  "title": "Lunch Special",
  "image_url": "https://cdn.../banner.jpg",
  "cta_text": "Order Now",
  "target_type": "VENDOR",
  "target_id": "uuid",
  "start_at": "2026-05-01T00:00:00Z",
  "end_at": "2026-05-31T23:59:59Z",
  "display_order": 1
}
```

**Validation:** `start_at < end_at`, `image_url` required, `target_type` must be valid enum.
**Response `201`:** Created promotion object. Audit log: `PROMOTION_CREATED`.

---

### EP-87 `PATCH /admin/discovery/promotions/:id`
Update an existing promotion.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Body:** Partial — any promotion fields.
**Response `200`:** Updated promotion object. Audit log: `PROMOTION_UPDATED`.

---

### EP-88 `DELETE /admin/discovery/promotions/:id`
Delete a promotion.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Response `200`:** `{ "success": true }`. Audit log: `PROMOTION_DELETED`.

---

### EP-89 `GET /admin/discovery/promotions/:id/analytics`
Click and impression metrics for a promotion.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Response `200`:**
```json
{
  "promotion_id": "uuid",
  "title": "Lunch Special",
  "impressions": 1200,
  "clicks": 340,
  "ctr_percent": 28.3
}
```

---

## 10 · Admin – Ratings Moderation

### EP-90 `GET /admin/discovery/ratings/flags`
Flagged reviews pending moderation.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Response `200`:**
```json
[
  {
    "flag_id": "uuid",
    "rating_id": "uuid",
    "rating": 1,
    "review": "...",
    "vendor_name": "Green Bites",
    "flagged_by": "user@example.com",
    "reason": "Abusive language",
    "flagged_at": "2026-04-18T10:00:00Z"
  }
]
```

---

### EP-91 `PATCH /admin/discovery/ratings/:id/moderate`
Hide or unhide a review.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Body:**
```json
{
  "is_hidden": true,
  "hidden_reason": "Violates community guidelines"
}
```

**Side-effects:**
- Updates `vendor_ratings.is_hidden`, `hidden_reason`, `hidden_by`, `hidden_at`
- Triggers async recomputation of vendor `avg_rating` + `rating_count`
- Audit log: `RATING_MODERATED`

**Response `200`:** `{ "success": true }`

---

### EP-92 `GET /admin/discovery/ratings/summary`
Rating summary for a specific vendor (admin view, includes hidden count).

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Query Params:** `vendor_id` (required)

**Response `200`:**
```json
{
  "vendor_id": "uuid",
  "avg_rating": 4.1,
  "total_ratings": 90,
  "hidden_count": 3,
  "breakdown": { "5": 42, "4": 28, "3": 12, "2": 5, "1": 3 }
}
```

---

## 11 · Admin – Discovery Analytics

### EP-93 `GET /admin/discovery/analytics`
Aggregate discovery engagement metrics for a tenant over a date range.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Query Params:**

| Param | Type | Required |
|-------|------|----------|
| `tenant_id` | `uuid` | ❌ (omit = all tenants, SUPER_ADMIN only) |
| `from` | `ISO date` | ✅ |
| `to` | `ISO date` | ✅ |

**Response `200`:**
```json
{
  "tenant_id": "uuid",
  "period": { "from": "2026-04-01", "to": "2026-04-30" },
  "favourites_added": 320,
  "repeat_vendor_sessions": 145,
  "promotion_impressions": 4800,
  "promotion_clicks": 960,
  "promotion_ctr_percent": 20.0,
  "top_vendors": [
    { "vendor_profile_id": "uuid", "business_name": "Green Bites", "order_count": 78 }
  ]
}
```

---

### EP-94 `GET /admin/discovery/analytics/export`
Export discovery analytics as CSV.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Query Params:** Same as EP-93 + `format=csv`

**Response `200`:** `Content-Type: text/csv`
**Headers:** `Content-Disposition: attachment; filename="discovery_analytics_{tenant_id}_{date}.csv"`

---

## 12 · User – Default Tenant

### EP-95 `PATCH /auth/profile/default-tenant`
Set or update the authenticated user's default tenant (GUEST convenience preference).

**Auth:** `Bearer` — `GUEST | USER`

**Body:**
```json
{ "tenant_id": "uuid" }
```

**Validation:** Tenant must exist and be `is_active = true`.
**DB:** `UPDATE users SET default_tenant_id = ? WHERE id = jwt.sub`
**Audit log:** `DEFAULT_TENANT_SET`

**Response `200`:**
```json
{ "success": true, "default_tenant_id": "uuid" }
```

**Employees:** Accounts with `is_employee = true` are bound to their roster tenant at signup. They may still change site/floor and vendor **inside** that tenant (via EP-98 with their own `tenant_id`); they **must not** switch company via EP-95 or EP-98.

**Errors:**
| HTTP | Code | Reason |
|------|------|--------|
| 403 | `EMPLOYEE_TENANT_LOCKED` | Employees cannot change their tenant. |

**Why EP-95 still exists (along with EP-98):**
- EP-95 is retained for tenant-only quick-switch UX.
- EP-98 is the full location preference save (`tenant + site + vendor`).

---

## Redis Key Reference — Module 2

| Key Pattern | TTL | Invalidated By |
|-------------|-----|----------------|
| `site_vendors:{site_id}` | 120s | EP-50, EP-74, EP-75, EP-76, EP-78, EP-84, EP-97 |
| `menu:{vendor_id}:{tenant_id}` | 300s | EP-64, EP-65, EP-66, EP-67, EP-80, EP-81, EP-82 |
| `tenant_settings:{tenant_id}` | 300s | EP-78 |
| `discovery_promotions:{tenant_id}:{site_id\|'all'}` | 60s | EP-86, EP-87, EP-88 |
| `tenant_sites:{tenant_id}` | 300s | EP-99, EP-100, EP-101 |

---

## Database Extensions Summary

| Table | New Fields Added |
|-------|-----------------|
| `users` | `default_tenant_id`, `default_site_id`, `default_vendor_id` (nullable FKs) |
| `vendor_profiles` | `cuisine`, `description`, `banner_url`, `accepts_orders`, `avg_rating` (Decimal, cached by DB trigger), `rating_count` (Int, cached by DB trigger), `is_open` (Boolean, updated by DB trigger) |
| `tenant_settings` | `subsidy_type`, `ordering_windows`, `is_discovery_enabled`, `allowed_meal_types` |
| `tenant_vendor_mapping` | `site_id` (nullable FK → tenant_sites) |
| `promotions` | `site_id` (nullable — if set, banner shown only on that floor) |

| New Table | Purpose |
|-----------|---------|
| `tenant_sites` | 🆕 Physical floor/building/location within a company campus (e.g. "Capgemini B6 - 1st Floor") |
| `tenant_vendor_mapping` | Admin-controlled vendor assignment per tenant + site (floor) |
| `vendor_schedules` | Operating hours per vendor per day (UTC) |
| `menu_categories` | Vendor menu sections |
| `menu_items` | Individual items with JSONB attributes |
| `item_variants` | Size/price variants per item |
| `item_addons` | Optional extras per item |
| `menu_constraints` | Admin per-tenant item visibility/OOS/qty overrides |
| `vendor_ratings` | User ratings + reviews (one per order) |
| `rating_flags` | Flagged reviews for moderation |
| `user_favourites` | Bookmarked vendors per user |
| `promotions` | Admin-created discovery banners (tenant or site-scoped) |
| `promotion_events` | Click/impression tracking |

---

## 13 · Tenant Sites (Floors/Locations)

> **What is a Site?**
> A Site is a physical floor, building, or area within a company campus.
> Example: "Capgemini B6 - 1st Floor", "Capgemini B2", "Wipro Cafeteria Gate 3".
> Users pick their Site after picking their company. Then they see vendors (food counters) assigned to that Site.

### EP-96 `GET /tenants/:tenantId/sites`
List all active sites (floors/locations) for a tenant. Used to populate the location/floor dropdown.

**Auth:** `Bearer` — `GUEST | USER`

**Path Params:** `tenantId` — uuid of the tenant (company)

**Redis Cache:** `tenant_sites:{tenantId}` — TTL 300s

**Response `200`:**
```json
{
  "data": [
    {
      "id": "uuid",
      "name": "Capgemini B6 - 1st Floor",
      "city": "Mumbai",
      "building": "B6",
      "floor": "1st Floor",
      "display_order": 1,
      "vendor_count": 3
    },
    {
      "id": "uuid",
      "name": "Capgemini B2",
      "city": "Mumbai",
      "building": "B2",
      "floor": null,
      "display_order": 2,
      "vendor_count": 2
    }
  ]
}
```

**Errors:**
| HTTP | Code | Reason |
|------|------|--------|
| 404 | `TENANT_NOT_FOUND` | tenantId does not exist |

---

### EP-97 `GET /tenants/:tenantId/sites/:siteId/vendors`
List all food counters (vendors) assigned to a specific site/floor, enriched with rating, open status, and subsidy.

**Auth:** `Bearer` — `GUEST | USER`

**Query Params:**
| Param | Type | Required | Description |
|-------|------|----------|-------------|
| `food_type` | `VEG\|NON_VEG\|VEGAN\|JAIN` | ❌ | Filter by food type |
| `is_open` | `boolean` | ❌ | Only open vendors |
| `sort_by` | `rating` | ❌ | Sort by avg rating DESC |

**Redis Cache:** `site_vendors:{siteId}` — TTL 120s

**Response `200`:**
```json
{
  "data": {
    "site": {
      "id": "uuid",
      "name": "Capgemini B6 - 1st Floor",
      "city": "Mumbai"
    },
    "vendors": [
      {
        "vendor_profile_id": "uuid",
        "business_name": "Meet By Sodexo",
        "cuisine": "Multi-Cuisine",
        "logo_url": "https://...",
        "banner_url": "https://...",
        "avg_rating": 4.8,
        "rating_count": 120,
        "is_open": true,
        "is_featured": false,
        "subsidy_badge": {
          "applicable": false,
          "amount": 0,
          "label": null
        }
      }
    ]
  }
}
```

**Notes:**
- The example above shows `applicable: false` (GUEST role — no subsidy). For `USER` role with an active subsidy configured on the tenant, `applicable: true` and `amount` will reflect the configured `subsidy_per_meal`.
- `is_open` derived from `vendor_schedules` in IST
- Only vendors with `is_visible = true` in `tenant_vendor_mapping` are returned

**Errors:**
| HTTP | Code | Reason |
|------|------|--------|
| 404 | `SITE_NOT_FOUND` | siteId does not exist under this tenant |

---

### EP-98 `PATCH /auth/profile/default-location`
Save a user's preferred site + vendor (cafeteria) as their default. Called when user checks "Set this as my default cafeteria".

**Auth:** `Bearer` — `GUEST | USER`

**Request Body:**
| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `tenant_id` | `uuid` | ✅ | Selected company |
| `site_id` | `uuid` | ✅ | Selected floor/location |
| `vendor_profile_id` | `uuid` | ❌ | Preferred food counter (`vendor_profiles.id`) |

**Response `200`:**
```json
{
  "success": true,
  "data": {
    "default_tenant_id": "uuid",
    "default_site_id": "uuid",
    "default_vendor_id": "uuid | null",
    "message": "Default location saved."
  }
}
```

**DB Fields Touched:** `users.default_tenant_id`, `users.default_site_id`, `users.default_vendor_id`

**Side-effect:** `tenant_sites:{tenantId}` and `site_vendors:{siteId}` cache keys are NOT invalidated (read-only preference save).

**Employees:** Same rule as EP-95 — `tenant_id` in the body must match the employee’s bound `tenant_id`; site/vendor changes within that tenant are allowed.

**Errors:**
| HTTP | Code | Reason |
|------|------|--------|
| 403 | `EMPLOYEE_TENANT_LOCKED` | Employees cannot change their tenant. |

---

### EP-99 `POST /admin/tenants/:tenantId/sites`
Admin creates a new site (floor/location) for a tenant.

**Auth:** `Bearer` — `ADMIN`

**Request Body:**
| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `name` | `string` | ✅ | e.g. "Capgemini B6 - 1st Floor" |
| `city` | `string` | ❌ | e.g. "Mumbai" |
| `building` | `string` | ❌ | e.g. "B6" |
| `floor` | `string` | ❌ | e.g. "1st Floor" |
| `address` | `string` | ❌ | Full postal address |
| `display_order` | `number` | ❌ | Sort order in dropdown (default 0) |

**Response `201`:**
```json
{
  "success": true,
  "data": { "id": "uuid", "name": "Capgemini B6 - 1st Floor" }
}
```

**Validation:** `name` must be unique within the tenant.

**Cache impact:** Invalidates Redis key `tenant_sites:{tenantId}`.

---

### EP-100 `PATCH /admin/tenants/:tenantId/sites/:siteId`
Admin updates an existing site.

**Auth:** `Bearer` — `ADMIN`

**Request Body:** Same fields as EP-99 (all optional).

**Response `200`:** Updated site object.

**Side-effect:** Invalidates `tenant_sites:{tenantId}` Redis cache.

---

### EP-101 `DELETE /admin/tenants/:tenantId/sites/:siteId`
Admin soft-deletes a site (`is_active = false`). Existing vendor mappings are preserved but vendors become undiscoverable via this site.

**Auth:** `Bearer` — `ADMIN`

**Response `200`:**
```json
{ "success": true, "message": "Site deactivated." }
```

**Side-effect:** Invalidates `tenant_sites:{tenantId}` and `site_vendors:{siteId}` Redis cache keys.

---

## Changelog

| Date | Version | Change |
|------|---------|--------|
| 2026-04-29 | 1.0 | Initial Module 2 DISC API contracts (EP-50 to EP-95) |
| 2026-04-29 | 1.1 | Added §13 Tenant Sites (EP-96 → EP-101). Added `TenantSite` model. Updated `TenantVendorMapping` with `site_id`. Updated `users` with `default_site_id` + `default_vendor_id`. Updated `promotions` with `site_id`. Renamed EP-95 body field to use `/default-location` for full 3-level preference save. |
| 2026-04-30 | 1.2 | EP-50: Added `site_id` as required query param. Updated Redis cache key to `vendor_list:{tenant_id}:{site_id}`. DB Extensions: Added `avg_rating`, `rating_count`, `is_open` to `vendor_profiles` new fields list. |
| 2026-04-30 | 1.3 | Contract consistency pass: added vendor hours endpoints (EP-102, EP-103); renumbered reviews feed to EP-104 (from EP-71b); merged EP-83 behavior into EP-75 (`is_visible: false`); clarified EP-54 Module 3 dependency/stub behavior; removed `estimated_wait_mins` from EP-97; clarified EP-95 vs EP-98 coexistence; standardized discovery vendor cache key to `site_vendors:{site_id}`; added global note that Module 2 `vendor_id` means `vendor_profiles.id`. |
| 2026-04-30 | 1.4 | Field name alignment pass (cross-checked against Prisma schema): `subsidy_amount` → `subsidy_per_meal` (EP-50); all vendor list responses now use `vendor_profile_id` instead of `id`/`vendor_id` (EP-50, EP-54, EP-58, EP-59, EP-72, EP-73, EP-74, EP-79, EP-97, EP-93); EP-50 `sort_by` extended with `display_order` option; EP-51 items now include `vendor_profile_id` and renamed `max_qty` → `max_qty_per_item`; EP-74 body now includes optional `site_id`; EP-97 subsidy_badge example corrected to GUEST (applicable:false, amount:0); added `tenant_sites:{tenant_id}` to Redis key reference table; added cache invalidation note on EP-99. |
| 2026-05-01 | 1.5 | Implementation audit pass (cross-checked against running service + Playwright test suite — 54/54 passing): (1) EP-51 query param corrected `vendor_id` → `vendor_profile_id`; (2) EP-51 items response: removed `vendor_profile_id` (service never returns it — use query param); (3) EP-56 response corrected `200` → `201` (NestJS POST default); (4) Added `GET /discovery/default-tenant` as EP-95b (read companion to EP-95 PATCH — existed in controller, was undocumented); (5) EP-97 `subsidy_badge.label` corrected to `null` for GUEST (was incorrectly shown as `"₹0 subsidy"`); (6) EP-98 body field corrected `vendor_id` → `vendor_profile_id`; (7) Redis key corrected `discovery_promotions:{tenant_id}` → `discovery_promotions:{tenant_id}:{site_id\|'all'}`; (8) Code bug fixed: `discovery.service.ts` was returning `max_qty` instead of `max_qty_per_item` for menu item constraints (v1.4 had already renamed this in the contract). |
| 2026-05-01 | 1.6 | **Employee tenant lock:** `PATCH /auth/profile/default-tenant` (EP-95) and `PATCH /auth/profile/default-location` (EP-98) return **403** with `EMPLOYEE_TENANT_LOCKED` when `is_employee = true` and the request `tenant_id` does not match the user’s bound roster `tenant_id`. Non-employees unchanged. |
| 2026-05-02 | 1.7 | EP-51 / EP-66: Documented Supabase Realtime channel `menu:{vendor_profile_id}`, broadcast event `oos`, full payload (`vendor_id`, `item_id`, `is_available`). Added Flutter client env reference (bundled `assets/app.env.example`, `--dart-define` overrides; `assets/app.env` gitignored / not loaded). |
| 2026-05-05 | 1.8 | Endpoint numbering overlap fix for Module 3 readiness: Module 2 extensions previously labeled EP-102/103/104 are now labeled `X-01` (`GET /vendor/hours`), `X-02` (`PUT /vendor/hours`), and `X-03` (`GET /vendor/discovery/ratings/reviews`). Path/auth/behavior unchanged. EP-102 onward is reserved for Module 3/5/6 contracts. |
