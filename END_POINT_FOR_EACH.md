# Endpoint Ownership (Module 2)

**Authoritative API definitions** (paths, payloads, status codes, EP numbers):  
→ **`BHOJAN_MODULE2_DISC_API_CONTRACTS.md`** in this repo (Discovery / Module 2 contract). Use that file when implementing or reviewing APIs.

This document is **only** a **person-wise ownership / scope checklist**. If anything here disagrees with the contracts doc, **the contracts doc wins**.

## Shreyas (Implemented)

Total: **24 endpoints**

### A) Location / Default Selection (6)
- `EP-95b` `GET /discovery/default-tenant`
- `EP-96` `GET /tenants/:tenantId/sites`
- `EP-98` `PATCH /auth/profile/default-location`
- `EP-99` `POST /admin/tenants/:tenantId/sites`
- `EP-100` `PATCH /admin/tenants/:tenantId/sites/:siteId`
- `EP-101` `DELETE /admin/tenants/:tenantId/sites/:siteId`

### B) Discovery Core (8)
- `EP-50` `GET /discovery/vendors`
- `EP-51` `GET /discovery/menu`
- `EP-52` `GET /discovery/search`
- `EP-53` `GET /discovery/items/:id`
- `EP-54` `GET /discovery/recent-vendors`
- `EP-55` `GET /discovery/promotions`
- `EP-56` `POST /discovery/promotions/:promotion_id/click`
- `EP-97` `GET /tenants/:tenantId/sites/:siteId/vendors`

### C) Admin Tenant-Vendor Mapping + Visibility (5)
- `EP-72` `GET /admin/tenants/:id/vendors`
- `EP-73` `GET /admin/tenants/:id/vendors/unassigned`
- `EP-74` `POST /admin/tenant-vendor-mapping`
- `EP-75` `PATCH /admin/tenant-vendor-mapping/:id`
- `EP-76` `DELETE /admin/tenant-vendor-mapping/:id`

### D) Admin Promotions (5)
- `EP-85` `GET /admin/discovery/promotions`
- `EP-86` `POST /admin/discovery/promotions`
- `EP-87` `PATCH /admin/discovery/promotions/:id`
- `EP-88` `DELETE /admin/discovery/promotions/:id`
- `EP-89` `GET /admin/discovery/promotions/:id/analytics`

---

## Nandan (Assigned Scope)

Total: **17 endpoints**

### A) Vendor Menu Management (9)
- `EP-61` `GET /vendor/menu/items`
- `EP-62` `GET /vendor/menu/categories`
- `EP-63` `POST /vendor/menu/categories`
- `EP-64` `POST /vendor/menu/items`
- `EP-65` `PATCH /vendor/menu/items/:id`
- `EP-66` `PATCH /vendor/menu/items/:id/availability`
- `EP-67` `DELETE /vendor/menu/items/:id`
- `EP-102` `GET /vendor/hours`
- `EP-103` `PUT /vendor/hours`

### B) Ratings & Reviews (5)
- `EP-68` `POST /orders/:order_id/ratings`
- `EP-69` `PUT /orders/:order_id/ratings`
- `EP-70` `GET /orders/ratings/me`
- `EP-71` `GET /vendor/discovery/ratings/summary`
- `EP-104` `GET /vendor/discovery/ratings/reviews` (previously referred as EP-71b)

### C) Admin Ratings Moderation (3)
- `EP-90` `GET /admin/discovery/ratings/flags`
- `EP-91` `PATCH /admin/discovery/ratings/:id/moderate`
- `EP-92` `GET /admin/discovery/ratings/summary`

---

## Bhrigu (Implemented in latest pulled commits)

Total: **10 endpoints**

### A) Favourites (3)
- `EP-58` `GET /discovery/favourites/vendors`
- `EP-59` `POST /discovery/favourites/vendors`
- `EP-60` `DELETE /discovery/favourites/vendors/:vendor_id`

### B) Ratings & Reviews (5)
- `EP-68` `POST /orders/:order_id/ratings`
- `EP-69` `PUT /orders/:order_id/ratings`
- `EP-70` `GET /orders/ratings/me`
- `EP-71` `GET /vendor/discovery/ratings/summary`
- `EP-104` `GET /vendor/discovery/ratings/reviews`

### C) Admin Discovery Analytics (2)
- `EP-93` `GET /admin/discovery/analytics`
- `EP-94` `GET /admin/discovery/analytics/export`

---

## Notes

- See **`BHOJAN_MODULE2_DISC_API_CONTRACTS.md`** changelog for the current contract version (e.g. v1.6).
- There is overlap between Nandan assigned scope and Bhrigu implemented endpoints in ratings.
