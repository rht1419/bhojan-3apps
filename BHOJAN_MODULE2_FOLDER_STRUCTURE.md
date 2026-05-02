# Module 2 — DISC (Discovery) · Folder Structure

> **Root repo:** `Bhojan-app/`
> All paths below are relative to that root.
> Module 2 **extends** Module 1 — it adds new folders inside the exact same
> directory layout; nothing from Module 1 is removed or moved.

---

## Quick Legend

| Symbol | Meaning |
|--------|---------|
| `🆕`   | New file/folder added in Module 2 |
| `✏️`   | Existing Module 1 file that gets new code added |
| `—`    | Unchanged / reference only |

---

## 1 · Backend  `backend/`

```
backend/
├── prisma/
│   ├── schema.prisma              ✏️  Add Module-2 models (see §1.1)
│   └── seed.ts                    ✏️  Seed demo vendors, menus, schedules
│
└── src/
    │
    ├── discovery/                 🆕  New top-level NestJS module
    │   ├── discovery.module.ts
    │   ├── controllers/
    │   │   ├── discovery.controller.ts        🆕  GET /discovery/vendors
    │   │   │                                       GET /discovery/menu
    │   │   │                                       GET /discovery/search
    │   │   │                                       GET /discovery/recent-vendors
    │   │   │                                       GET /discovery/promotions
    │   │   │                                       POST /discovery/promotions/:id/click
    │   │   └── favourites.controller.ts       🆕  GET/POST/DELETE /discovery/favourites/vendors
    │   ├── services/
    │   │   ├── discovery.service.ts           🆕  Vendor list, search, enrichment logic
    │   │   ├── menu.service.ts                🆕  Menu fetch + constraint merge
    │   │   ├── search.service.ts              🆕  Full-text + filter + calorie sort
    │   │   ├── recent-vendors.service.ts      🆕  Order-history aggregation
    │   │   ├── favourites.service.ts          🆕  user_favourites CRUD
    │   │   └── promotions.service.ts          🆕  Active banner fetch + click tracking
    │   └── dto/
    │       ├── discovery-query.dto.ts         🆕  tenant_id, food_type, sort_by …
    │       ├── search-query.dto.ts            🆕  q, filters, pagination
    │       ├── favourite.dto.ts               🆕  vendor_id
    │       └── promotion-click.dto.ts         🆕  promotion_id
    │
    ├── menu/                      🆕  Vendor-facing menu management module
    │   ├── menu.module.ts
    │   ├── controllers/
    │   │   ├── vendor-menu.controller.ts      🆕  Full CRUD for vendor menu items
    │   │   └── vendor-hours.controller.ts     🆕  GET/PATCH /vendor/hours (operating hours)
    │   ├── services/
    │   │   ├── vendor-menu.service.ts         🆕  Items + categories + variants + add-ons
    │   │   ├── vendor-hours.service.ts        🆕  Schedule UPSERT, UTC↔IST conversion
    │   │   └── menu-realtime.service.ts       🆕  Supabase Realtime broadcast (OOS events)
    │   └── dto/
    │       ├── create-menu-item.dto.ts        🆕
    │       ├── update-menu-item.dto.ts        🆕
    │       ├── toggle-availability.dto.ts     🆕
    │       ├── create-category.dto.ts         🆕
    │       └── upsert-hours.dto.ts            🆕
    │
    ├── ratings/                   🆕  Ratings & reviews module
    │   ├── ratings.module.ts
    │   ├── controllers/
    │   │   ├── ratings.controller.ts          🆕  POST/PUT /orders/:id/ratings
    │   │   │                                       GET /orders/ratings/me
    │   │   └── vendor-ratings.controller.ts   🆕  GET /vendor/discovery/ratings/*
    │   ├── services/
    │   │   ├── ratings.service.ts             🆕  Submit + upsert rating, eligibility check
    │   │   └── ratings-aggregate.service.ts   🆕  avg_rating / rating_count recompute
    │   └── dto/
    │       ├── submit-rating.dto.ts           🆕
    │       └── moderate-rating.dto.ts         🆕
    │
    ├── admin/                     ✏️  Module 1 folder — add new controllers + services
    │   ├── controllers/
    │   │   ├── (existing Module 1 controllers) —
    │   │   ├── admin-tenant-vendor.controller.ts  🆕  POST/PATCH/DELETE tenant-vendor mapping
    │   │   ├── admin-menu-curation.controller.ts  🆕  GET/POST/PATCH/DELETE /admin/menu-curation
    │   │   ├── admin-promotions.controller.ts     🆕  CRUD /admin/discovery/promotions
    │   │   ├── admin-ratings.controller.ts        🆕  GET flags, PATCH moderate
    │   │   └── admin-discovery-analytics.controller.ts 🆕 Analytics + CSV export
    │   ├── services/
    │   │   ├── (existing Module 1 services) —
    │   │   ├── tenant-vendor-mapping.service.ts   🆕
    │   │   ├── menu-curation.service.ts           🆕
    │   │   ├── admin-promotions.service.ts        🆕
    │   │   ├── admin-ratings.service.ts           🆕
    │   │   └── discovery-analytics.service.ts     🆕
    │   └── dto/
    │       ├── (existing Module 1 DTOs) —
    │       ├── tenant-vendor-mapping.dto.ts       🆕
    │       ├── menu-curation.dto.ts               🆕
    │       ├── create-promotion.dto.ts            🆕
    │       └── moderate-rating.dto.ts             🆕
    │
    ├── vendor/                    ✏️  Module 1 folder — extend profile controller
    │   ├── controllers/
    │   │   └── vendor-profile.controller.ts   ✏️  Add cuisine, description, banner fields
    │   └── services/
    │       └── vendor-profile.service.ts      ✏️  Handle new Module-2 writable fields
    │
    ├── tenants/                   ✏️  Add discovery settings endpoints
    │   └── services/
    │       └── tenant-settings.service.ts     ✏️  Add ordering_windows, is_discovery_enabled
    │
    └── app.module.ts              ✏️  Register DiscoveryModule, MenuModule, RatingsModule
```

### 1.1 · New Prisma Models (added to `schema.prisma`)

```
tenant_vendor_mapping      🆕  tenant↔vendor link (display_order, is_featured, is_visible)
vendor_schedules           🆕  operating hours per day (UTC times)
menu_categories            🆕  category per vendor (name, display_order)
menu_items                 🆕  item (name, price, food_type, attributes JSONB)
item_variants              🆕  Half / Full etc.
item_addons                🆕  extras with price
menu_constraints           🆕  per-tenant item overrides (is_visible, force_oos, max_qty)
vendor_ratings             🆕  user ratings per order
user_favourites            🆕  bookmarked vendors
promotions                 🆕  admin-created banners
promotion_events           🆕  click / impression tracking

Additions to existing models:
users                      ✏️  + default_tenant_id (nullable FK → tenants)
vendor_profiles            ✏️  + banner_url, cuisine (renamed from category), description
tenant_settings            ✏️  + subsidy_type, ordering_windows, is_discovery_enabled,
                                  allowed_meal_types
```

---

## 2 · Frontend  `frontend/lib/`

```
frontend/lib/
│
├── features/                      (User App — Module 1 folder)
│   │
│   ├── discovery/                 🆕  New top-level User App discovery feature
│   │   ├── models/
│   │   │   ├── vendor.model.dart              🆕  VendorCard, VendorDetail
│   │   │   ├── menu.model.dart                🆕  MenuCategory, MenuItem, Variant, Addon
│   │   │   ├── promotion.model.dart           🆕  Promotion banner model
│   │   │   └── favourite.model.dart           🆕
│   │   ├── providers/
│   │   │   ├── tenant_provider.dart           🆕  Selected tenant_id Riverpod state
│   │   │   ├── vendor_list_provider.dart      🆕  GET /discovery/vendors
│   │   │   ├── menu_provider.dart             🆕  GET /discovery/menu (StreamNotifier)
│   │   │   ├── search_provider.dart           🆕  Debounced search state
│   │   │   ├── favourites_provider.dart       🆕  Optimistic toggle state
│   │   │   ├── recent_vendors_provider.dart   🆕  GET /discovery/recent-vendors
│   │   │   └── promotions_provider.dart       🆕  GET /discovery/promotions
│   │   ├── screens/
│   │   │   ├── tenant_selection_screen.dart   🆕  DISC-01
│   │   │   ├── vendor_list_screen.dart        🆕  DISC-02 + DISC-03
│   │   │   ├── vendor_menu_screen.dart        🆕  DISC-04
│   │   │   ├── search_screen.dart             🆕  DISC-05
│   │   │   ├── filter_bottom_sheet.dart       🆕  DISC-05 filter panel
│   │   │   └── item_detail_bottom_sheet.dart  🆕  DISC-06
│   │   ├── services/
│   │   │   └── discovery_service.dart         🆕  All /discovery/* API calls
│   │   └── widgets/
│   │       ├── vendor_card.dart               🆕  DISC-03 card with rating + subsidy badge
│   │       ├── food_type_icon.dart            🆕  DISC-07 veg/non-veg dots
│   │       ├── nutrition_badge.dart           🆕  DISC-07 kcal / protein display
│   │       ├── filter_chip_row.dart           🆕  All | Open Now | Veg | Non-Veg …
│   │       ├── promotion_carousel.dart        🆕  DISC-11 banner strip
│   │       └── recently_ordered_section.dart  🆕  DISC-10 horizontal scroll
│   │
│   └── ratings/                   🆕  User ratings feature
│       ├── models/
│       │   └── rating.model.dart              🆕
│       ├── providers/
│       │   └── rating_provider.dart           🆕
│       ├── screens/
│       │   ├── rate_order_screen.dart         🆕  DISC-08 post-delivery rating
│       │   └── my_reviews_screen.dart         🆕  DISC-08 review history
│       └── services/
│           └── rating_service.dart            🆕
│
├── vendor_app/                    (Vendor App — Module 1 folder)
│   │
│   ├── menu/                      🆕  New Vendor menu management feature
│   │   ├── models/
│   │   │   ├── menu_item.model.dart           🆕
│   │   │   └── menu_category.model.dart       🆕
│   │   ├── providers/
│   │   │   └── vendor_menu_provider.dart      🆕
│   │   ├── screens/
│   │   │   ├── menu_management_screen.dart    🆕  DISC-V02 item list + OOS toggle
│   │   │   ├── item_form_screen.dart          🆕  DISC-V02 add/edit item form
│   │   │   └── operating_hours_screen.dart    🆕  DISC-V03 day/time picker grid
│   │   └── services/
│   │       └── vendor_menu_service.dart       🆕  All /vendor/menu/* + /vendor/hours API calls
│   │
│   ├── profile/                   ✏️  Module 1 folder
│   │   └── screens/
│   │       └── vendor_profile_screen.dart     ✏️  Add cuisine dropdown, banner upload, description
│   │
│   └── discovery/                 🆕  Vendor discovery insights feature
│       ├── screens/
│       │   ├── vendor_ratings_screen.dart     🆕  DISC-V04 rating summary + reviews
│       │   └── vendor_promotions_screen.dart  🆕  DISC-V05 active campaign view
│       └── services/
│           └── vendor_discovery_service.dart  🆕  GET /vendor/discovery/* calls
│
└── admin_app/                     (Admin App — Module 1 folder)
    │
    ├── discovery/                 🆕  New Admin discovery management feature
    │   ├── models/
    │   │   ├── tenant_vendor_mapping.model.dart  🆕
    │   │   ├── menu_curation.model.dart          🆕
    │   │   └── promotion.model.dart              🆕
    │   ├── providers/
    │   │   ├── tenant_vendor_provider.dart       🆕
    │   │   ├── menu_curation_provider.dart       🆕
    │   │   ├── promotions_provider.dart          🆕
    │   │   └── discovery_analytics_provider.dart 🆕
    │   ├── screens/
    │   │   ├── tenant_vendor_assignment_screen.dart   🆕  DISC-A01
    │   │   ├── tenant_discovery_config_screen.dart    🆕  DISC-A02
    │   │   ├── menu_curation_screen.dart              🆕  DISC-A03
    │   │   ├── vendor_visibility_screen.dart          🆕  DISC-A04
    │   │   ├── promotions_management_screen.dart      🆕  DISC-A05
    │   │   ├── ratings_moderation_screen.dart         🆕  DISC-A06
    │   │   └── discovery_analytics_screen.dart        🆕  DISC-A07
    │   └── services/
    │       ├── admin_tenant_vendor_service.dart       🆕
    │       ├── admin_menu_curation_service.dart       🆕
    │       ├── admin_promotions_service.dart          🆕
    │       ├── admin_ratings_service.dart             🆕
    │       └── admin_discovery_analytics_service.dart 🆕
    │
    └── dashboard/                 ✏️  Add DISC KPI tiles and quick-nav cards
        └── screens/
            └── admin_dashboard_screen.dart    ✏️  Module 1; add DISC widget tiles
```

---

## 3 · Shared / Root  `Bhojan-app/`

```
Bhojan-app/
├── README.md                          ✏️  Update module status table
├── BHOJAN_MODULE2_DISC_API_CONTRACTS.md  🆕  All Module-2 endpoint docs (EP-50 onwards)
├── BHOJAN_MODULE2_PRISMA_SCHEMA.md       🆕  New model definitions + migration notes
├── bhojan-module2-discovery-postman-collection.json  ✏️  Module 2 Postman collection
└── .github/
    └── workflows/
        └── ci.yml                        —  No change needed
```

---

## 4 · Implementation Order

| Phase | Scope | Deliverable |
|-------|-------|-------------|
| **M2-P1** | DB schema | `schema.prisma` new models + migration |
| **M2-P2** | Backend – Discovery core | `discovery/` module, vendor list + menu APIs |
| **M2-P3** | Backend – Menu management | `menu/` module, vendor item CRUD + hours |
| **M2-P4** | Backend – Ratings + Favourites | `ratings/` module, favourites endpoints |
| **M2-P5** | Backend – Admin DISC controls | `admin/` new controllers (mapping, curation, promotions) |
| **M2-P6** | Frontend – User discovery | Tenant selector → Vendor list → Menu → Item detail |
| **M2-P7** | Frontend – Vendor menu mgmt | Menu management + operating hours screens |
| **M2-P8** | Frontend – Admin DISC panels | Assignment, curation, promotions, analytics screens |
| **M2-P9** | Ratings + Favourites UI | User rating flow + vendor ratings view |
| **M2-P10** | Promotions + Analytics | Banner carousel, analytics dashboard |

---

## 5 · Key Cross-Module Dependencies

| Module 2 Feature | Depends on Module 1 |
|-----------------|---------------------|
| Vendor list + menus | `tenants` / `users` / `vendor_profiles` (EP-35, EP-36) |
| Operating hours open/close | `vendor_profiles.accepts_orders` (EP-19) |
| Admin vendor mapping | `admin/vendors` endpoints (EP-27 to EP-32) |
| Ratings eligibility | Order status `DELIVERED` (Module 3 — placeholder guard for now) |
| Subsidy badge | `tenant_settings.subsidy_per_meal` (Module 1 seed) |
| Promotions | `tenants` FK for scoping |
| Favourites | `users.id` FK, `tenant_vendor_mapping` visibility check |

---

> **Next step:** Once branch is pushed, start with **M2-P1 — Prisma schema**
> (`schema.prisma` new model additions + `npx prisma migrate dev --name module2_disc`).
