# BHOJAN – MODULE 3 · 5 · 6 · API Contracts
# Cart · Orders · Notifications · Order Management · Communications

> **Authoritative spec:** Single source of truth for Module 3/5/6 REST APIs.
> Implementations and Flutter service constants must match this document.
>
> **Envelope:** All responses wrap data in the Module 1 standard envelope:
> `{ "success": true, "data": {...}, "message": "..." }` for success;
> `{ "success": false, "error": "CODE", "message": "..." }` for errors.
>
> **Numbering policy:**
> - Module 1: EP-01 → EP-49
> - Module 2: EP-50 → EP-101
> - Module 3/5/6: EP-102 → EP-160
>
> ⚠️ **Numbering conflict (action required):** Module 2 doc v1.3 assigned EP-102 (GET /vendor/hours),
> EP-103 (PUT /vendor/hours), EP-104 (GET /vendor/discovery/ratings/reviews). Those 3 must be
> renumbered to EP-99, EP-100, EP-101 in the Module 2 doc before this doc is merged.
> Until that patch lands, treat EP-102–104 below as the canonical cart endpoints.
>
> **ID semantics:** Every `vendor_id` refers to `vendor_profiles.id` (not `users.id`).
>
> **Auth notation**
> `Bearer` = valid JWT required.
> Roles are the minimum required; higher roles inherit access.
>
> **WebSocket namespaces**
> `/orders` — user-facing real-time (status, ETA)
> `/vendor` — vendor-facing real-time (new orders, cancellations)
>
> **BullMQ queues**
> `order-dispatch` · `order-status-change` · `refund-processing` · `cart-abandonment`
> `recurring-orders` · `vendor-auto-status` · `notification-fanout`
> `communication-email` · `vendor-pre-order-alert`

---

## Contents

| Section | Endpoints |
|---------|-----------|
| [§1 Cart](#1-cart) | EP-102 → EP-107 |
| [§2 User Orders](#2-user-orders) | EP-108 → EP-115 |
| [§3 Recurring Orders](#3-recurring-orders) | EP-116 → EP-122 |
| [§4 Vendor Orders + Kitchen + Settings](#4-vendor-orders--kitchen--settings) | EP-123 → EP-140 |
| [§5 Vendor Holidays](#5-vendor-holidays) | EP-141 → EP-142 |
| [§6 User Notifications](#6-user-notifications) | EP-143 → EP-147 |
| [§7 Vendor Notifications](#7-vendor-notifications) | EP-148 → EP-150 |
| [§8 Admin Orders](#8-admin-orders) | EP-151 → EP-156 |
| [§9 Admin Broadcast + Analytics](#9-admin-broadcast--analytics) | EP-157 → EP-160 |
| [WebSocket Event Reference](#websocket-event-reference) | — |
| [BullMQ Queue Summary](#bullmq-queue-summary) | — |
| [Error Codes](#error-codes) | — |
| [Changelog](#changelog) | — |

---

## §1 Cart

### EP-102 `POST /cart/items`
Add an item to the active cart. Upserts by `menu_item_id + variant_id + addon_hash`. Creates a new `CartSession` if none exists for this vendor. Resets the BullMQ cart-abandonment 30-min job.

**Auth:** `Bearer` — `USER`

**Body:**
```json
{
  "vendor_id": "uuid",
  "tenant_id": "uuid",
  "menu_item_id": "uuid",
  "variant_id": "uuid | null",
  "addon_ids": ["uuid"],
  "quantity": 2,
  "notes": "No onion"
}
```

**Rules:**
- `quantity >= 1`; enforce `max_qty_per_item` from `MenuItem`
- Item must be `is_available = true`; vendor must be open (schedule check)
- One active `CartSession` per user per vendor

**Side effects:** Upserts `CartItem` (price snapshot captured); cancels + recreates BullMQ `cart-abandonment` job; invalidates Redis `cart:{user_id}:{vendor_id}`.

**Response `201`:** Full cart snapshot (see EP-105 response shape).

**Errors:** `ITEM_UNAVAILABLE` 409 · `VENDOR_CLOSED` 403 · `MAX_QTY_EXCEEDED` 400

---

### EP-103 `PATCH /cart/items/:id`
Update quantity, variant, or addons for an existing cart line.

**Auth:** `Bearer` — `USER`

**Body:**
```json
{ "quantity": 3, "variant_id": "uuid | null", "addon_ids": ["uuid"], "notes": "Extra spicy" }
```

**Rules:** `quantity = 0` removes the item (same as EP-104). Reject if `CartSession.status != ACTIVE`.

**Side effects:** Recalculates `CartItem.subtotal`; resets abandonment job timer; invalidates Redis cache.

**Response `200`:** Updated cart snapshot (see EP-105 response shape).

**Errors:** `CART_ITEM_NOT_FOUND` 404 · `CART_SESSION_EXPIRED` 409

---

### EP-104 `DELETE /cart/items/:id`
Remove a single line item from the cart.

**Auth:** `Bearer` — `USER`

**Side effects:** Deletes `CartItem`. If cart is now empty → marks `CartSession.status = EXPIRED`, cancels abandonment job. Invalidates Redis cache.

**Response `200`:** `{ "cart_empty": false }`

---

### EP-105 `GET /cart`
Fetch the active cart for a vendor.

**Auth:** `Bearer` — `USER`

**Query:** `vendor_id` (uuid, required) · `tenant_id` (uuid, required)

**Redis Cache:** `cart:{user_id}:{vendor_id}` — TTL 60s

**Response `200`:**
```json
{
  "cart_session_id": "uuid",
  "vendor_id": "uuid",
  "tenant_id": "uuid",
  "status": "ACTIVE",
  "promo_id": "uuid | null",
  "notes": null,
  "expires_at": "2026-05-06T14:30:00Z",
  "items": [
    {
      "id": "uuid",
      "menu_item_id": "uuid",
      "name": "Paneer Butter Masala",
      "image_url": "https://...",
      "variant_id": "uuid | null",
      "variant_name": "Full",
      "quantity": 2,
      "unit_price": 180.00,
      "subtotal": 360.00,
      "addons": [{ "addon_id": "uuid", "name": "Extra Butter", "price": 20.00 }],
      "notes": "No onion"
    }
  ],
  "pricing_breakdown": {
    "subtotal": 360.00,
    "promo_discount": 40.00,
    "tax_preview": 18.00,
    "grand_total_preview": 338.00
  }
}
```

**Response `404`:** No active cart for this user + vendor.

---

### EP-106 `GET /cart/tax-rules`
Return the effective tax configuration for a tenant/site. Used to show tax breakdown in cart UI.

**Auth:** `Bearer` — `USER | VENDOR | ADMIN`

**Query:** `tenant_id` (uuid, required) · `site_id` (uuid, optional)

**Redis Cache:** `tax_rules:{tenant_id}` — TTL 3600s

**Response `200`:**
```json
{
  "tenant_id": "uuid",
  "rules": [
    { "category": "FOOD", "label": "GST 5%", "rate": 0.0500, "is_active": true },
    { "category": "BEVERAGE", "label": "GST 12%", "rate": 0.1200, "is_active": true }
  ],
  "effective_from": "2026-04-01"
}
```

---

### EP-107 `DELETE /cart` 🆕
Abandon the entire active cart for a vendor. Cancels the BullMQ abandonment job.

**Auth:** `Bearer` — `USER`

**Query:** `vendor_id` (uuid, required)

**Side effects:** Marks `CartSession.status = ABANDONED`; cancels BullMQ `cart-abandonment` job via stored `bull_job_id`; invalidates Redis cache.

**Response `200`:** `{ "success": true }`

---

## §2 User Orders

### EP-108 `POST /orders`
Place an order from an active cart. Atomically converts cart to an immutable order.

**Auth:** `Bearer` — `USER`

**Body:**
```json
{
  "cart_session_id": "uuid",
  "order_type": "INSTANT | PRE_ORDER | BULK",
  "scheduled_for": "2026-05-07T12:30:00Z",
  "payment_method": "WALLET | UPI | CASH | POSTPAID | SPLIT",
  "wallet_amount": 80.00,
  "coupon_code": "LUNCH20 | null",
  "delivery_type": "DINE_IN | TAKEAWAY | DESK_DELIVERY",
  "delivery_address": "Desk 4B, Floor 3",
  "notes": { "instructions": "Less spicy", "dietary_tags": ["NO_ONION"] }
}
```

> `scheduled_for` required only when `order_type = PRE_ORDER`.
> `wallet_amount` required when `payment_method = SPLIT`.

**Server-side processing:**
1. Validate `CartSession.status = ACTIVE` and belongs to requesting user
2. Re-validate all item availability (rejects `422` if any item OOS)
3. Compute `subtotal`, `tax_amount`, `discount_amount`, `subsidy_amount`, `total_amount`
4. Verify wallet balance if WALLET or SPLIT
5. Create `Order` (status = PLACED) + `OrderItem` snapshot rows + `OrderStatusHistory`
6. Mark `CartSession.status = CHECKED_OUT`; cancel BullMQ `cart-abandonment` job
7. Debit `UserWallet` + create `WalletTransaction` if applicable
8. Emit WebSocket `new_order` to vendor `/vendor` room
9. Enqueue `order-dispatch` (FCM to vendor) + `communication-email` (confirmation email)

**Response `201`:**
```json
{
  "order_id": "uuid",
  "order_number": "BHJ-20260506-0042",
  "status": "PLACED",
  "type": "INSTANT",
  "total_amount": 258.00,
  "payment_method": "SPLIT",
  "payment_status": "PAID",
  "eta_mins": null,
  "placed_at": "2026-05-06T12:20:00Z"
}
```

**Errors:** `CART_ITEM_UNAVAILABLE` 422 · `INSUFFICIENT_WALLET` 402 · `CART_NOT_FOUND` 404 · `MEAL_WINDOW_CLOSED` 403 · `CAPACITY_EXCEEDED` 409

---

### EP-109 `GET /orders`
User's order history, paginated.

**Auth:** `Bearer` — `USER`

**Query:** `status?` · `from?` · `to?` · `vendor_id?` · `type?` · `page?` (default 1) · `limit?` (default 20, max 50)

**Response `200`:**
```json
{
  "data": [
    {
      "order_id": "uuid",
      "order_number": "BHJ-20260506-0042",
      "vendor_name": "Green Bites",
      "vendor_logo_url": "https://...",
      "status": "COMPLETED",
      "type": "INSTANT",
      "total_amount": 258.00,
      "item_count": 2,
      "placed_at": "2026-05-06T12:20:00Z",
      "has_rating": false
    }
  ],
  "total": 47,
  "page": 1,
  "limit": 20
}
```

---

### EP-110 `GET /orders/:id`
Full order detail for the user.

**Auth:** `Bearer` — `USER` (must own order)

**Response `200`:**
```json
{
  "order_id": "uuid",
  "order_number": "BHJ-20260506-0042",
  "status": "ACCEPTED",
  "type": "INSTANT",
  "vendor": { "id": "uuid", "business_name": "Green Bites", "logo_url": "https://..." },
  "delivery_type": "DESK_DELIVERY",
  "delivery_address": "Desk 4B, Floor 3",
  "subtotal": 360.00,
  "tax_amount": 18.00,
  "discount_amount": 40.00,
  "subsidy_amount": 80.00,
  "total_amount": 258.00,
  "payment_method": "SPLIT",
  "payment_status": "PAID",
  "wallet_amount_used": 80.00,
  "notes": { "instructions": "Less spicy" },
  "eta_mins": 20,
  "estimated_ready_at": "2026-05-06T12:40:00Z",
  "is_priority": false,
  "placed_at": "2026-05-06T12:20:00Z",
  "accepted_at": "2026-05-06T12:22:00Z",
  "ready_at": null,
  "completed_at": null,
  "items": [
    {
      "name": "Paneer Butter Masala",
      "variant_name": "Full",
      "quantity": 2,
      "unit_price": 180.00,
      "subtotal": 360.00,
      "addons": [{ "name": "Extra Butter", "price": 20.00 }]
    }
  ],
  "status_history": [
    { "from_status": null, "to_status": "PLACED", "changed_by_role": "USER", "changed_at": "2026-05-06T12:20:00Z" },
    { "from_status": "PLACED", "to_status": "ACCEPTED", "changed_by_role": "VENDOR", "changed_at": "2026-05-06T12:22:00Z", "metadata": { "eta_mins": 20 } }
  ],
  "refunds": [],
  "rating": null
}
```

**Errors:** `ORDER_NOT_FOUND` 404 · `FORBIDDEN` 403

---

### EP-111 `PATCH /orders/:id/edit`
User edits their order before vendor accepts.

**Auth:** `Bearer` — `USER`

**Body:**
```json
{
  "add_items": [{ "menu_item_id": "uuid", "variant_id": null, "quantity": 1, "addon_ids": [] }],
  "update_items": [{ "order_item_id": "uuid", "quantity": 2 }],
  "remove_item_ids": ["uuid"],
  "notes": "Updated instructions"
}
```

**Rules:** Only allowed when `order.status = PLACED`. Recalculates totals server-side.

**Side effects:** Creates `OrderEditHistory` (full old/new item snapshot); updates `OrderItem` rows; notifies vendor via WebSocket.

**Response `200`:** Updated order totals and item list (same shape as EP-110, excluding history).

**Errors:** `ORDER_EDIT_WINDOW_CLOSED` 409 · `ORDER_NOT_FOUND` 404

---

### EP-112 `PATCH /orders/:id/cancel`
User cancels their order. Only allowed when `status = PLACED`.

**Auth:** `Bearer` — `USER`

**Body:** `{ "reason": "Changed my mind" }`

**Rules:** Policy gate — only while `status = PLACED`. If vendor has accepted, cancellation is not allowed via this endpoint (contact ops).

**Side effects:** Sets `status = CANCELLED`; `cancelled_by_role = "USER"`; creates `OrderStatusHistory`; emits WebSocket `order_cancelled` to vendor; creates `Refund` + enqueues `refund-processing` if `payment_status = PAID`.

**Response `200`:** `{ "success": true, "status": "CANCELLED", "refund_initiated": true }`

**Errors:** `ORDER_CANCEL_WINDOW_CLOSED` 409

---

### EP-113 `GET /orders/:id/track`
Live tracking snapshot for the order detail screen. REST fallback when WebSocket is unavailable.

**Auth:** `Bearer` — `USER`

**Response `200`:**
```json
{
  "order_id": "uuid",
  "order_number": "BHJ-20260506-0042",
  "status": "PREPARING",
  "eta_mins": 15,
  "estimated_ready_at": "2026-05-06T12:45:00Z",
  "is_priority": false,
  "placed_at": "2026-05-06T12:20:00Z",
  "accepted_at": "2026-05-06T12:22:00Z",
  "preparing_at": "2026-05-06T12:25:00Z",
  "ready_at": null,
  "completed_at": null
}
```

> **Realtime:** Supabase Realtime is enabled on `orders` and `order_status_history` tables. Client also listens on WebSocket `/orders` room `order:{order_id}`.

---

### EP-114 `POST /orders/:id/rate` 🆕
Submit a rating and review for a completed order. One rating per order (`order_id @unique`).

**Auth:** `Bearer` — `USER`

**Body:**
```json
{ "rating": 4, "review": "Great food, fast service!", "image_url": "https://cdn.../photo.jpg" }
```

**Rules:** `order.status` must be `COMPLETED`; `rating` must be integer 1–5; one rating per `order_id`.

**Side effects:** Creates `VendorRating`; recalculates `VendorProfile.avg_rating`.

**Response `201`:** `{ "rating_id": "uuid", "rating": 4, "created_at": "..." }`

**Errors:** `ORDER_NOT_COMPLETED` 409 · `ALREADY_RATED` 409

---

### EP-115 `GET /notifications/preferences` 🆕
Read the authenticated user's notification preferences. Companion GET to EP-147 PATCH.

**Auth:** `Bearer` — `USER`

**Response `200`:**
```json
{
  "push_order_updates": true,
  "email_order_updates": true,
  "sms_order_updates": false,
  "push_promotions": true,
  "push_broadcasts": true,
  "email_digest": false,
  "updated_at": "2026-05-06T09:00:00Z"
}
```

> Returns defaults if no preferences row exists yet.

---

## §3 Recurring Orders

### EP-116 `POST /recurring-orders`
Create a recurring order subscription. BullMQ `recurring-orders` cron reads `next_order_at` daily.

**Auth:** `Bearer` — `USER`

**Body:**
```json
{
  "vendor_id": "uuid",
  "tenant_id": "uuid",
  "slot_id": "uuid | null",
  "items": [
    { "menu_item_id": "uuid", "variant_id": null, "quantity": 1, "addon_ids": [], "notes": null }
  ],
  "frequency": "DAILY | WEEKDAYS | CUSTOM",
  "weekdays": [1, 2, 3, 4, 5],
  "start_date": "2026-05-07",
  "end_date": "2026-06-30",
  "delivery_type": "DINE_IN",
  "delivery_address": null
}
```

> `weekdays` uses ISO weekday numbers (1 = Mon … 7 = Sun). For `WEEKDAYS` frequency, defaults to `[1,2,3,4,5]`.
> `items` is stored as `cart_snapshot` (frozen at creation time for all future auto-placed orders).

**Rules:** Vendor must have `VendorSettings.accepts_pre_orders = true`; `start_date` must not be in the past.

**Response `201`:** `{ "recurring_order_id": "uuid", "is_active": true, "next_order_at": "2026-05-07T08:00:00Z" }`

**Errors:** `VENDOR_NO_PREORDERS` 400 · `INVALID_START_DATE` 400

---

### EP-117 `GET /recurring-orders`
List the user's recurring schedules.

**Auth:** `Bearer` — `USER`

**Query:** `is_active?` · `page?` · `limit?`

**Response `200`:**
```json
{
  "data": [
    {
      "id": "uuid",
      "vendor_name": "Green Bites",
      "frequency": "WEEKDAYS",
      "weekdays": [1, 2, 3, 4, 5],
      "is_active": true,
      "is_paused": false,
      "start_date": "2026-05-07",
      "end_date": "2026-06-30",
      "next_order_at": "2026-05-07T08:00:00Z",
      "orders_generated": 8
    }
  ],
  "total": 2
}
```

---

### EP-118 `GET /recurring-orders/:id` 🆕
Full subscription detail including pause history.

**Auth:** `Bearer` — `USER`

**Response `200`:**
```json
{
  "id": "uuid",
  "vendor_name": "Green Bites",
  "frequency": "WEEKDAYS",
  "weekdays": [1, 2, 3, 4, 5],
  "items": [...],
  "delivery_type": "DINE_IN",
  "start_date": "2026-05-07",
  "end_date": "2026-06-30",
  "is_active": true,
  "is_paused": false,
  "next_order_at": "2026-05-07T08:00:00Z",
  "orders_generated": 8,
  "pauses": [
    { "paused_at": "2026-05-02T10:00:00Z", "resumed_at": "2026-05-05T09:00:00Z", "reason": "On leave" }
  ]
}
```

---

### EP-119 `PATCH /recurring-orders/:id` 🆕
Update subscription configuration (frequency, items, dates, delivery).

**Auth:** `Bearer` — `USER`

**Body:** *(all fields optional)*
```json
{
  "frequency": "CUSTOM",
  "weekdays": [2, 4],
  "items": [...],
  "delivery_type": "TAKEAWAY",
  "end_date": "2026-07-31"
}
```

**Side effects:** Updates `RecurringOrder`; recomputes `next_order_at`.

**Response `200`:** Updated subscription object (same shape as EP-118).

**Errors:** `SUBSCRIPTION_CANCELLED` 409 · `FORBIDDEN` 403

---

### EP-120 `POST /recurring-orders/:id/pause` 🆕
Pause an active subscription immediately.

**Auth:** `Bearer` — `USER`

**Body:** `{ "reason": "Going on leave" }`

**Side effects:** Creates `SubscriptionPause` (`paused_at = now`, `resumed_at = null`); sets `RecurringOrder.is_active = false`.

**Response `200`:** `{ "is_paused": true, "paused_at": "2026-05-06T14:00:00Z" }`

**Errors:** `SUBSCRIPTION_ALREADY_PAUSED` 409 · `SUBSCRIPTION_CANCELLED` 409

---

### EP-121 `POST /recurring-orders/:id/resume` 🆕
Resume a paused subscription. Recomputes `next_order_at` from today.

**Auth:** `Bearer` — `USER`

**Side effects:** Closes open `SubscriptionPause` (`resumed_at = now`); sets `RecurringOrder.is_active = true`; recomputes `next_order_at`.

**Response `200`:** `{ "is_paused": false, "resumed_at": "...", "next_order_at": "..." }`

**Errors:** `SUBSCRIPTION_NOT_PAUSED` 409 · `SUBSCRIPTION_CANCELLED` 409

---

### EP-122 `DELETE /recurring-orders/:id`
Cancel (soft-delete) a recurring subscription. Future orders will not be placed.

**Auth:** `Bearer` — `USER`

**Side effects:** Sets `is_active = false`, `end_date = today`; closes any open pause record.

**Response `200`:** `{ "success": true }`

---

## §4 Vendor Orders + Kitchen + Settings

### EP-123 `GET /vendor/orders`
Vendor order feed with rich filtering.

**Auth:** `Bearer` — `VENDOR`

**Query:** `status?` · `type?` · `from?` · `to?` · `page?` (default 1) · `limit?` (default 30, max 100)

**Redis Cache:** `vendor_orders:{vendor_id}:{date}:{status}` — TTL 30s

**Response `200`:**
```json
{
  "data": [
    {
      "order_id": "uuid",
      "order_number": "BHJ-20260506-0042",
      "status": "PLACED",
      "type": "INSTANT",
      "delivery_type": "DESK_DELIVERY",
      "delivery_address": "Desk 4B",
      "user_name": "Nandan S",
      "is_priority": false,
      "total_amount": 258.00,
      "item_count": 2,
      "placed_at": "2026-05-06T12:20:00Z"
    }
  ],
  "summary": { "placed": 5, "accepted": 3, "preparing": 2, "ready": 1 },
  "total": 11,
  "page": 1
}
```

> To show only bulk orders or only active kitchen orders, pass `type=BULK` or `status=ACCEPTED,PREPARING` as query params — these are **not** separate numbered endpoints.

---

### EP-124 `GET /vendor/orders/:id`
Full vendor-side order detail.

**Auth:** `Bearer` — `VENDOR`

**Response `200`:**
```json
{
  "order_id": "uuid",
  "order_number": "BHJ-20260506-0042",
  "status": "PLACED",
  "type": "INSTANT",
  "delivery_type": "DESK_DELIVERY",
  "delivery_address": "Desk 4B, Floor 3",
  "user": { "id": "uuid", "name": "Nandan S", "email": "nandan@company.com" },
  "is_priority": false,
  "priority_reason": null,
  "notes": { "instructions": "Less spicy" },
  "total_amount": 258.00,
  "payment_method": "SPLIT",
  "payment_status": "PAID",
  "items": [
    {
      "order_item_id": "uuid",
      "name": "Paneer Butter Masala",
      "variant_name": "Full",
      "quantity": 2,
      "unit_price": 180.00,
      "subtotal": 360.00,
      "addons": [{ "name": "Extra Butter", "price": 20.00 }]
    }
  ],
  "placed_at": "2026-05-06T12:20:00Z"
}
```

---

### EP-125 `PATCH /vendor/orders/:id/status`
All vendor-initiated order status transitions in one endpoint. Handles accept, reject, prepare, ready, complete, and vendor-cancel.

**Auth:** `Bearer` — `VENDOR`

**Body:**
```json
{ "status": "ACCEPTED | REJECTED | PREPARING | READY | COMPLETED | CANCELLED", "eta_mins": 20, "reason": "Out of stock" }
```

**Allowed transitions:**

| From | To | Notes |
|------|----|-------|
| `PLACED` | `ACCEPTED` | `eta_mins` required |
| `PLACED` | `REJECTED` | `reason` required; triggers refund |
| `ACCEPTED` | `PREPARING` | — |
| `ACCEPTED` | `CANCELLED` | `reason` required; triggers refund |
| `PREPARING` | `READY` | — |
| `READY` | `COMPLETED` | — |
| `ACCEPTED` | `COMPLETED` | *(skip preparing for simple orders)* |

**Side effects:** Updates `Order.status`; creates `OrderStatusHistory`; emits WebSocket event to user; enqueues FCM push; creates `Refund` on REJECTED or CANCELLED if `payment_status = PAID`; invalidates Redis cache.

**Response `200`:** `{ "success": true, "status": "ACCEPTED", "eta_mins": 20, "estimated_ready_at": "..." }`

**Errors:** `INVALID_ORDER_STATUS_TRANSITION` 409 · `FORBIDDEN` 403

---

### EP-126 `PATCH /vendor/orders/:id/edit`
Vendor adjusts items/quantities (e.g., item ran out after acceptance).

**Auth:** `Bearer` — `VENDOR`

**Body:**
```json
{
  "update_items": [{ "order_item_id": "uuid", "quantity": 1 }],
  "remove_item_ids": ["uuid"],
  "reason": "Item ran out"
}
```

**Rules:** Only allowed when `status = ACCEPTED` or `PREPARING`. Totals recalculated server-side.

**Side effects:** Creates `OrderEditHistory` (full before/after snapshot); notifies user via WebSocket + FCM.

**Response `200`:** Updated order totals and item list.

**Errors:** `ORDER_EDIT_WINDOW_CLOSED` 409

---

### EP-127 `PATCH /vendor/orders/:id/eta`
Update ETA without a full status change (e.g., kitchen running behind).

**Auth:** `Bearer` — `VENDOR`

**Body:** `{ "eta_mins": 30 }`

**Rules:** `order.status` must be `ACCEPTED` or `PREPARING`.

**Side effects:** Recalculates `estimated_ready_at`; emits WebSocket `eta_updated` to user; sends FCM push "Order taking a bit longer".

**Response `200`:** `{ "eta_mins": 30, "estimated_ready_at": "2026-05-06T12:55:00Z" }`

---

### EP-128 `POST /vendor/orders/:id/priority` 🆕
Vendor approves or rejects a priority upgrade request for an order.

**Auth:** `Bearer` — `VENDOR`

**Body:** `{ "action": "APPROVE | REJECT" }`

**Side effects:** Updates `OrderPriorityLog.status`; sets `Order.is_priority = true` on APPROVE; sends FCM push to user.

**Response `200`:** `{ "order_id": "uuid", "priority_status": "APPROVED", "is_priority": true }`

---

### EP-129 `PUT /vendor/orders/bulk-accept`
Batch-accept multiple bulk-type orders in a single call.

**Auth:** `Bearer` — `VENDOR`

**Body:**
```json
{ "order_ids": ["uuid1", "uuid2", "uuid3"], "eta_mins": 45 }
```

**Rules:** All `order_ids` must belong to this vendor and have `status = PLACED`.

**Side effects:** Accepts each order (same side effects as EP-125 `ACCEPTED`); logs each status change.

**Response `200`:** `{ "accepted_count": 3, "failed_ids": [] }`

---

### EP-130 `GET /vendor/orders/batch-summary`
Group active orders by item and status. Used for KDS batch-mode display.

**Auth:** `Bearer` — `VENDOR`

**Response `200`:**
```json
{
  "buckets": [
    {
      "item_id": "uuid",
      "item_name": "Dal Fry",
      "placed_count": 8,
      "accepted_count": 5,
      "preparing_count": 3,
      "ready_count": 1
    }
  ]
}
```

---

### EP-131 `PUT /vendor/orders/batch-status`
Advance all matching order/item combinations to one status. Logs each change to `batch_logs`.

**Auth:** `Bearer` — `VENDOR`

**Body:**
```json
{ "item_id": "uuid", "order_ids": ["uuid1", "uuid2"], "status": "PREPARING" }
```

> `order_ids` scopes the batch. All provided IDs must belong to this vendor.

**Side effects:** Updates each `Order.status`; creates `OrderStatusHistory` per order; creates `BatchLog` per item-order pair; emits WebSocket to each affected user; invalidates Redis caches.

**Response `200`:** `{ "updated_count": 2, "failed_ids": [] }`

**Errors:** `INVALID_ORDER_STATUS_TRANSITION` 409 · `FORBIDDEN` 403

---

### EP-132 `GET /vendor/orders/stats`
Today's order summary statistics for the vendor dashboard header.

**Auth:** `Bearer` — `VENDOR`

**Query:** `date?` (YYYY-MM-DD, default today)

**Redis Cache:** `vendor_stats:{vendor_id}:{date}` — TTL 60s

**Response `200`:**
```json
{
  "date": "2026-05-06",
  "counts": {
    "placed": 5, "accepted": 3, "preparing": 2,
    "ready": 1, "completed": 24, "cancelled": 2, "rejected": 1
  },
  "total_revenue": 12480.00,
  "avg_prep_time_mins": 18,
  "active_orders": 11,
  "remaining_capacity_today": 39,
  "recurring_scheduled_today": 8,
  "recurring_created_today": 7,
  "recurring_failed_today": 1,
  "top_items": [
    { "item_name": "Paneer Butter Masala", "quantity_sold": 34 }
  ]
}
```

---

### EP-133 `GET /vendor/kitchen/display-token`
Retrieve (or generate) the read-only KDS display token.

**Auth:** `Bearer` — `VENDOR`

**Side effects:** If `VendorSettings.display_mode_token` is null, generates a UUID and persists it.

**Response `200`:** `{ "display_token": "uuid", "kds_url": "/vendor/kitchen/kds?token=uuid" }`

---

### EP-134 `GET /vendor/settings/order-limits`
Read the vendor's order capacity and operational configuration.

**Auth:** `Bearer` — `VENDOR`

**Response `200`:**
```json
{
  "order_limits": { "max_per_hour": 50, "per_meal_slot": { "lunch": 30 } },
  "accepts_bulk": false,
  "max_bulk_qty_per_item": 20,
  "batch_mode_enabled": false,
  "accepts_pre_orders": true,
  "is_accepting_orders": true,
  "pause_until": null
}
```

---

### EP-135 `PATCH /vendor/settings/order-limits`
Update order capacity limits and operational settings.

**Auth:** `Bearer` — `VENDOR`

**Body:** *(all optional)*
```json
{
  "max_orders_per_hour": 60,
  "max_parallel_preparing": 10,
  "accepts_bulk": true,
  "max_bulk_qty_per_item": 30,
  "batch_mode_enabled": true,
  "accepts_pre_orders": true,
  "is_accepting_orders": false,
  "pause_until": "2026-05-06T14:00:00Z"
}
```

**Response `200`:** Updated settings object.

---

### EP-136 `PATCH /vendor/settings/capacity`
Runtime capacity override for traffic spikes — quick toggle without touching full settings.

**Auth:** `Bearer` — `VENDOR`

**Body:** `{ "is_accepting_orders": false, "pause_until": "2026-05-06T13:30:00Z" }`

**Response `200`:** `{ "success": true, "is_accepting_orders": false, "pause_until": "..." }`

---

### EP-137 `GET /vendor/orders/capacity-check`
Current utilization vs configured limits. Displayed on vendor home screen.

**Auth:** `Bearer` — `VENDOR`

**Response `200`:**
```json
{
  "active_orders": 11,
  "max_orders_per_hour": 50,
  "orders_this_hour": 24,
  "remaining_slots_this_hour": 26,
  "is_accepting_orders": true,
  "pause_until": null
}
```

---

### EP-138 `GET /vendor/subscriptions`
Active recurring orders for this vendor — used for vendor subscriptions dashboard.

**Auth:** `Bearer` — `VENDOR`

**Response `200`:**
```json
{
  "data": [
    {
      "id": "uuid",
      "user_name": "Nandan S",
      "frequency": "WEEKDAYS",
      "next_order_at": "2026-05-07T08:00:00Z",
      "is_active": true,
      "is_paused": false
    }
  ],
  "total": 34
}
```

---

### EP-139 `PATCH /vendor/subscriptions/:id/pause`
Vendor-side pause of a user's recurring subscription (e.g., vendor closing temporarily).

**Auth:** `Bearer` — `VENDOR`

**Body:** `{ "reason": "Temporary kitchen closure" }`

**Side effects:** Creates `SubscriptionPause` with `paused_by_role = "VENDOR"`; sets `RecurringOrder.is_active = false`; notifies user via FCM.

**Response `200`:** `{ "is_paused": true, "paused_at": "..." }`

---

### EP-140 `PATCH /vendor/subscriptions/:id/resume`
Vendor-side resume of a paused subscription.

**Auth:** `Bearer` — `VENDOR`

**Side effects:** Closes `SubscriptionPause`; sets `RecurringOrder.is_active = true`; recomputes `next_order_at`; notifies user.

**Response `200`:** `{ "is_paused": false, "resumed_at": "...", "next_order_at": "..." }`

---

## §5 Vendor Holidays

### EP-141 `POST /vendor/holidays` 🆕
Mark a calendar date as a vendor holiday (closed day). Affects `is_open` check in EP-50 discovery.

**Auth:** `Bearer` — `VENDOR`

**Body:** `{ "date": "2026-06-01", "reason": "Republic Day" }`

**Rules:** `date` must not be in the past; no duplicate `(vendor_id, date)`.

**Side effects:** Creates `VendorHoliday`; if pre-orders exist for this date, enqueues `vendor-pre-order-alert` BullMQ job to notify affected users.

**Response `201`:** `{ "id": "uuid", "date": "2026-06-01", "reason": "Republic Day" }`

**Errors:** `HOLIDAY_ALREADY_EXISTS` 409 · `INVALID_DATE` 400

---

### EP-142 `GET /vendor/holidays` 🆕
List upcoming vendor holiday dates.

**Auth:** `Bearer` — `VENDOR`

**Query:** `from?` (default today) · `to?` (default +90 days)

**Response `200`:**
```json
{
  "holidays": [
    { "id": "uuid", "date": "2026-06-01", "reason": "Republic Day" }
  ],
  "total": 1
}
```

> `DELETE /vendor/holidays/:id` — unnumbered; returns `200 { "success": true }`.

---

## §6 User Notifications

### EP-143 `POST /notifications/register-device`
Register or refresh the user's FCM device token. Call on every app launch.

**Auth:** `Bearer` — `GUEST | USER | VENDOR`

**Body:**
```json
{ "fcm_token": "fXoKy3...", "platform": "ANDROID | IOS | WEB", "device_id": "device-uuid", "app_version": "2.1.0" }
```

**Side effects:** Upserts `DeviceToken` on `fcm_token` conflict (updates `user_id` + `app_type`).

**Response `201`:** `{ "success": true }`

---

### EP-144 `GET /notifications`
User notification inbox.

**Auth:** `Bearer` — `GUEST | USER`

**Query:** `page?` · `limit?` · `category?` · `is_read?`

**Response `200`:**
```json
{
  "data": [
    {
      "id": "uuid",
      "title": "Order Accepted!",
      "body": "Green Bites accepted your order. Ready in 20 min.",
      "type": "ORDER_STATUS",
      "order_id": "uuid",
      "data": { "deep_link": "/orders/uuid", "screen": "order_detail" },
      "is_read": false,
      "sent_at": "2026-05-06T12:22:00Z"
    }
  ],
  "unread_count": 3,
  "total": 24,
  "page": 1
}
```

---

### EP-145 `PATCH /notifications/:id/read`
Mark a single notification read.

**Auth:** `Bearer` — `GUEST | USER`

**Side effects:** Sets `is_read = true`, `read_at = now`.

**Response `200`:** `{ "success": true }`

**Errors:** `FORBIDDEN` 403 (different user's notification)

---

### EP-146 `PATCH /notifications/read-all`
Mark all unread notifications as read.

**Auth:** `Bearer` — `GUEST | USER`

**Response `200`:** `{ "success": true, "updated_count": 12 }`

---

### EP-147 `PATCH /notifications/preferences`
Update the user's notification channel/category opt-in settings. Upserts `UserNotificationPref`.

**Auth:** `Bearer` — `GUEST | USER`

**Body:**
```json
{
  "push_order_updates": true,
  "email_order_updates": true,
  "sms_order_updates": false,
  "push_promotions": true,
  "push_broadcasts": true,
  "email_digest": false
}
```

> Schema is flat — not nested `push:{...}`. All fields optional.

**Response `200`:** Updated preferences object (same shape as EP-115 GET response).

---

## §7 Vendor Notifications

### EP-148 `POST /vendor/notifications/register-device` 🆕
Register the vendor app's FCM token. Required before the vendor can receive order push alerts.

**Auth:** `Bearer` — `VENDOR`

**Body:** `{ "fcm_token": "gYpLm4...", "platform": "ANDROID | IOS | WEB", "device_id": "uuid", "app_version": "1.4.0" }`

**Side effects:** Upserts `DeviceToken` with `app_type = VENDOR`.

**Response `201`:** `{ "success": true }`

---

### EP-149 `GET /vendor/settings/notifications`
Read vendor KDS alert and notification type preferences.

**Auth:** `Bearer` — `VENDOR`

**Response `200`:**
```json
{
  "sound_enabled": true,
  "volume_level": 80,
  "repeat_interval_seconds": 30,
  "new_order": true,
  "order_cancelled": true,
  "order_ready": true,
  "low_stock": false,
  "daily_summary": false,
  "push_enabled": true
}
```

> Returns schema defaults if no preferences row exists.

---

### EP-150 `PATCH /vendor/settings/notifications`
Update vendor KDS alert and notification preferences. Upserts `VendorNotificationPref`.

**Auth:** `Bearer` — `VENDOR`

**Body:** *(all optional)*
```json
{
  "sound_enabled": true,
  "volume_level": 90,
  "repeat_interval_seconds": 15,
  "new_order": true,
  "order_cancelled": true,
  "order_ready": false,
  "low_stock": true,
  "daily_summary": true,
  "push_enabled": true
}
```

**Validation:** `volume_level` 0–100; `repeat_interval_seconds` ≥ 10.

**Response `200`:** Updated preferences object.

> `POST /vendor/notifications/test` — unnumbered utility endpoint; sends a test FCM push to all registered vendor devices. Returns `202 { "success": true, "dispatched_to": 2 }`.

---

## §8 Admin Orders

### EP-151 `GET /admin/orders`
Platform-wide order list with KPI cards.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Query:** `tenant_id?` · `vendor_id?` · `status?` · `type?` · `payment_status?` · `from?` · `to?` · `q?` (search by order_number/user) · `page?` · `limit?` (max 200)

**Response `200`:**
```json
{
  "rows": [
    {
      "order_id": "uuid",
      "order_number": "BHJ-20260506-0042",
      "tenant_name": "Acme Corp",
      "vendor_name": "Green Bites",
      "user_name": "Nandan S",
      "status": "COMPLETED",
      "payment_status": "PAID",
      "total_amount": 258.00,
      "placed_at": "2026-05-06T12:20:00Z",
      "has_refund": false
    }
  ],
  "kpis": {
    "total_orders": 142,
    "total_revenue": 68420.00,
    "pending_refunds": 3,
    "completion_rate_pct": 95.1
  },
  "pagination": { "total": 142, "page": 1, "limit": 50 }
}
```

---

### EP-152 `GET /admin/orders/export`
Export filtered order data as CSV.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Query:** Same filters as EP-151.

**Response `200`:** CSV stream with header `Content-Disposition: attachment; filename="orders-2026-05-06.csv"`.

---

### EP-153 `GET /admin/orders/:id`
Full admin order detail with audit trail.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Response `200`:**
```json
{
  "order": { "...all fields from EP-110..." },
  "items": [...],
  "timeline": [...],
  "edit_history": [...],
  "refunds": [...],
  "admin_notes": [{ "note": "...", "added_by": "uuid", "added_at": "..." }],
  "audit": [{ "action": "FORCE_STATUS", "metadata": { "old_status": "PLACED", "new_status": "CANCELLED" }, "created_at": "..." }]
}
```

---

### EP-154 `PATCH /admin/orders/:id/status`
Force status correction. SUPER_ADMIN only — any transition allowed regardless of normal flow.

**Auth:** `Bearer` — `SUPER_ADMIN`

**Body:** `{ "status": "CANCELLED", "reason": "User reported non-delivery" }`

**Side effects:** Updates status; creates `OrderStatusHistory` (changed_by_role = "ADMIN"); creates `AdminAuditLog`; emits WebSocket + FCM to user and vendor; creates `Refund` and enqueues `refund-processing` if forcing to CANCELLED and `payment_status = PAID`.

**Response `200`:** `{ "success": true, "status": "CANCELLED" }`

**Errors:** `ADMIN_OVERRIDE_FORBIDDEN` 403 (non-SUPER_ADMIN)

---

### EP-155 `POST /admin/orders/:id/refund`
Force manual refund. Admin-initiated = immediately `APPROVED` (skips PENDING review).

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Body:** `{ "amount": 258.00, "reason": "Order never delivered" }`

**Rules:** `amount` ≤ `order.total_amount`; `payment_status = PAID`; no existing APPROVED/PROCESSED refund.

**Side effects:** Creates `Refund` (status = APPROVED); creates `AdminAuditLog`; enqueues `refund-processing`; on completion credits wallet if original payment included WALLET.

**Response `201`:** `{ "success": true, "refund_id": "uuid", "status": "APPROVED" }`

**Errors:** `REFUND_ALREADY_EXISTS` 409 · `ORDER_NOT_PAID` 400 · `AMOUNT_EXCEEDS_TOTAL` 400

---

### EP-156 `POST /admin/orders/:id/notes`
Add internal admin note to an order. Visible to admins only.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Body:** `{ "note": "User confirmed receipt over the phone." }`

**Side effects:** Sets `Order.admin_note`; creates `AdminAuditLog` (action = "ADD_NOTE").

**Response `201`:** `{ "note": "...", "added_by": "uuid", "added_at": "..." }`

---

## §9 Admin Broadcast + Analytics

### EP-157 `POST /admin/notifications/broadcast`
Create and dispatch (or schedule) a push notification broadcast to a user segment.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Body:**
```json
{
  "title": "Lunch Offer Alert!",
  "body": "Get 20% off on all orders today at Green Bites.",
  "channels": ["PUSH", "EMAIL"],
  "segment": {
    "type": "ALL | ALL_VENDORS | SPECIFIC_TENANT | SPECIFIC_VENDOR",
    "tenant_id": "uuid | null",
    "vendor_id": "uuid | null",
    "role": "USER | VENDOR | null"
  },
  "deep_link": "/promotions/uuid",
  "data": { "promo_id": "uuid" },
  "schedule_at": "2026-05-07T11:00:00Z | null"
}
```

> If `schedule_at` is null or past → dispatched immediately.
> `type = SPECIFIC_TENANT` or `SPECIFIC_VENDOR` requires corresponding `tenant_id` / `vendor_id`.

**Side effects:** Creates `NotificationBroadcast`; if immediate enqueues `notification-fanout` BullMQ job → creates `NotificationDeliveryLog` per token + `NotificationLog` per user; if scheduled sets `scheduled_at` for cron pickup.

**Response `202`:** `{ "broadcast_id": "uuid", "status": "QUEUED" }`

**Errors:** `BROADCAST_SEGMENT_EMPTY` 422

---

### EP-158 `GET /admin/notifications/broadcasts`
Broadcast history list with delivery summary stats.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Query:** `status?` · `from?` · `to?` · `page?` · `limit?`

**Response `200`:**
```json
{
  "data": [
    {
      "id": "uuid",
      "title": "Lunch Offer Alert!",
      "segment_type": "SPECIFIC_VENDOR",
      "sent_by": "Nandan S",
      "sent_at": "2026-05-06T14:10:00Z",
      "total_sent": 248,
      "delivered_count": 241,
      "opened_count": 87,
      "delivery_rate_pct": 97.2,
      "ctr_pct": 36.1
    }
  ],
  "total": 14
}
```

> **CTR** = `opened_count / delivered_count × 100` (from `notification_delivery_logs`).

---

### EP-159 `GET /admin/notifications/broadcasts/:id/report`
Per-broadcast delivery and open report with by-channel breakdown.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Response `200`:**
```json
{
  "broadcast_id": "uuid",
  "title": "Lunch Offer Alert!",
  "sent": 248,
  "delivered": 241,
  "failed": 7,
  "opened": 87,
  "ctr_percent": 36.1,
  "by_channel": {
    "PUSH": { "sent": 248, "delivered": 241, "opened": 87 },
    "EMAIL": { "sent": 180, "delivered": 174, "opened": 62 }
  },
  "error_samples": ["InvalidRegistration (3)", "MessageRateExceeded (4)"]
}
```

---

### EP-160 `GET /admin/notifications/analytics`
KPI dashboard: notification and order volume metrics by date range / tenant.

**Auth:** `Bearer` — `SUPER_ADMIN | OPS_ADMIN`

**Query:** `tenant_id?` · `from` (required) · `to` (required)

**Response `200`:**
```json
{
  "period": { "from": "2026-05-01", "to": "2026-05-06" },
  "notifications": {
    "total_sent": 12480,
    "total_delivered": 12104,
    "total_opened": 4320,
    "avg_ctr_pct": 35.7,
    "broadcasts_sent": 4
  },
  "orders": {
    "total": 854,
    "completed": 812,
    "cancelled": 28,
    "rejected": 14,
    "completion_rate_pct": 95.1,
    "total_revenue": 209580.00,
    "refunds_total": 2580.00
  },
  "trend": [
    { "date": "2026-05-06", "orders": 142, "revenue": 34862.00, "notifications_sent": 2080 }
  ]
}
```

> Export: `GET /admin/notifications/analytics/export` — unnumbered; same filters, returns CSV stream.

---

## WebSocket Event Reference

### Namespace `/orders` (User App)
Client subscribes to room: `order:{order_id}`

| Event | Trigger EP | Payload |
|-------|-----------|---------|
| `order_accepted` | EP-125 | `{ order_id, status, eta_mins, estimated_ready_at }` |
| `order_rejected` | EP-125 | `{ order_id, status, reject_reason, refund_initiated }` |
| `order_status_update` | EP-125 | `{ order_id, status, ready_at?, completed_at? }` |
| `eta_updated` | EP-127 | `{ order_id, eta_mins, estimated_ready_at }` |
| `order_edited` | EP-126 | `{ order_id, new_total, items_changed }` |
| `order_cancelled_by_admin` | EP-154 | `{ order_id, status, reason }` |

### Namespace `/vendor` (Vendor App)
Client subscribes to room: `vendor:{vendor_profile_id}`

| Event | Trigger EP | Payload |
|-------|-----------|---------|
| `new_order` | EP-108 | Full order object |
| `order_cancelled` | EP-112 | `{ order_id, order_number, cancel_reason }` |
| `order_edited` | EP-111 | `{ order_id, order_number }` |
| `priority_requested` | *(user flow)* | `{ order_id, order_number, reason }` |

---

## BullMQ Queue Summary

| Queue | Trigger EP | Processor Responsibility |
|-------|-----------|--------------------------|
| `order-dispatch` | EP-108 | FCM push to vendor; `new_order` WebSocket event |
| `order-status-change` | EP-125, 154 | FCM push to user + vendor on status update |
| `refund-processing` | EP-112, 125, 155 | Payment gateway reversal; update `Refund.status`; credit wallet if applicable |
| `cart-abandonment` | EP-102 | 30-min delayed: push "You left items in cart"; cancelled on checkout (EP-108) |
| `recurring-orders` | Cron daily | Read `next_order_at ≤ now`; place `Order`; update `next_order_at`; write `BatchRunLog` |
| `vendor-auto-status` | Cron 5-min | Auto-complete orders in READY state for > N min |
| `notification-fanout` | EP-157 | Fan out FCM to all `DeviceToken` rows in segment; write `NotificationDeliveryLog` + `NotificationLog` |
| `communication-email` | EP-108, 112 | Order confirmation / cancellation emails via SendGrid |
| `vendor-pre-order-alert` | EP-141 | Notify users with pre-orders when vendor marks holiday |

---

## Error Codes

| Code | HTTP | Meaning |
|------|------|---------|
| `CART_NOT_FOUND` | 404 | No active cart for supplied context |
| `CART_ITEM_NOT_FOUND` | 404 | Cart line id not found |
| `CART_SESSION_EXPIRED` | 409 | Cart has expired or was checked out |
| `ORDER_NOT_FOUND` | 404 | Order id not found |
| `ORDER_EDIT_WINDOW_CLOSED` | 409 | Order no longer editable |
| `ORDER_CANCEL_WINDOW_CLOSED` | 409 | Order no longer cancellable |
| `INVALID_ORDER_STATUS_TRANSITION` | 409 | Requested status transition is not allowed |
| `CAPACITY_EXCEEDED` | 409 | Vendor's hourly order limit reached |
| `MEAL_WINDOW_CLOSED` | 403 | Ordering disabled for current tenant window |
| `ITEM_UNAVAILABLE` | 422 | One or more items OOS during checkout |
| `INSUFFICIENT_WALLET` | 402 | Wallet balance insufficient |
| `VENDOR_CLOSED` | 403 | Vendor is not accepting orders |
| `VENDOR_NO_PREORDERS` | 400 | Vendor does not accept pre-orders |
| `FCM_TOKEN_INVALID` | 400 | Invalid device token payload |
| `BROADCAST_SEGMENT_EMPTY` | 422 | Broadcast segment resolved to zero users |
| `ADMIN_OVERRIDE_FORBIDDEN` | 403 | Non-SUPER_ADMIN attempted restricted override |
| `ALREADY_RATED` | 409 | Order has already been rated |
| `REFUND_ALREADY_EXISTS` | 409 | Approved/processed refund exists for this order |
| `SUBSCRIPTION_ALREADY_PAUSED` | 409 | Subscription is already in paused state |
| `SUBSCRIPTION_CANCELLED` | 409 | Subscription has been permanently cancelled |
| `HOLIDAY_ALREADY_EXISTS` | 409 | Vendor holiday for this date already exists |

All error responses:
```json
{ "success": false, "error": "CART_NOT_FOUND", "message": "No active cart for this vendor", "statusCode": 404 }
```

---

## Changelog

| Date | Version | Change |
|------|---------|--------|
| 2026-05-06 | 2.0 | **Merged + gap-fixed.** Merged Shreyas's v1.0 draft with full gap analysis. Added 9 missing endpoints: EP-107 (DELETE /cart), EP-114 (rate order), EP-118 (get subscription), EP-119 (update subscription), EP-120 (pause subscription), EP-121 (resume subscription), EP-128 (priority respond), EP-141 (post holiday), EP-142 (get holidays), EP-148 (vendor FCM register). Removed 3 fake filter-only EP numbers (bulk orders tab, active kitchen tab, kitchen-path duplicate). Merged 5 settings endpoints into 2 (order-limits + capacity → GET/PATCH /vendor/settings/order-limits). Added vendor notification pref GET (EP-149). Added full JSON request/response shapes to all thin bullet-list endpoints. Added WebSocket event reference, BullMQ queue summary, numbered error code table. Extended range to EP-160 (was EP-156) to accommodate admin analytics. Documented Module 2 numbering conflict (EP-102/103/104) and resolution path. |
| 2026-05-05 | 1.0 | Initial Module 3/5/6 API contract draft by Shreyas. EP-102 to EP-156, aligned with implementation plan and schema v5.0. |
