# Bhojan App — Module 3 · 5 · 6 Database Schema

**Modules:** Cart · Orders · Notifications · Order Management · Comms  
**Date:** 2026-05-05  
**Schema version:** v5.0  
**Status:** Draft — awaiting approval before `prisma migrate`  
**Owner (schema):** Nandan

---

## New Tables Summary

| Table | Description |
|-------|-------------|
| `vendor_settings` | Per-vendor config: order limits, KDS token, batch mode, pre-orders |
| `vendor_holidays` | Specific dates a vendor marks as closed |
| `user_wallets` | One wallet per user per tenant — meal allowance balance |
| `wallet_transactions` | Credit / debit / refund ledger entries |
| `cart_sessions` | Active shopping cart per user per vendor |
| `cart_items` | Line items inside a cart (price snapshot at add time) |
| `cart_abandonment_jobs` | BullMQ job reference for cart abandonment nudge (cancellable) |
| `tax_rules` | Admin-configured tax rates per tenant |
| `orders` | Core order record — instant, pre-order, bulk, recurring, or admin-placed |
| `order_items` | Snapshot line items per order (frozen at placement) |
| `order_status_history` | Full audit trail of every status change (with from/to + role) |
| `order_edit_history` | Full item snapshot before/after each edit |
| `recurring_orders` | Subscription config (daily / weekdays / weekly + specific days) |
| `subscription_pauses` | Pause / resume events on a recurring subscription |
| `admin_audit_logs` | Orders-specific admin actions (force status, refund, notes) |
| `device_tokens` | FCM push tokens per user per device |
| `notification_logs` | Per-user inbox — individual push notification records |
| `notification_broadcasts` | Admin-sent bulk notifications to segments |
| `notification_delivery_logs` | Per-token delivery + open tracking for each broadcast |
| `user_notification_prefs` | Per-user opt-in/out toggles for push, email, SMS per category (EP-142) |
| `vendor_notification_prefs` | Vendor alert behavior (sound, volume, repeat) + type toggles |
| `refunds` | Refund requests and processing status per order |
| `order_priority_log` | Priority upgrade requests per order |
| `batch_logs` | Vendor batch item-status update records (EP-134) |
| `batch_run_logs` | Cron job run records (recurring orders, abandonment, auto-status) |
| `communication_logs` | SMS / Email / WhatsApp outbox records |

## New Enums Summary

| Enum | Values |
|------|--------|
| `OrderStatus` | PLACED, ACCEPTED, PREPARING, READY, COMPLETED, CANCELLED, REJECTED |
| `OrderType` | INSTANT, PRE_ORDER, BULK, RECURRING, ADMIN_PLACED |
| `CartStatus` | ACTIVE, CHECKED_OUT, ABANDONED, EXPIRED |
| `RecurringFrequency` | DAILY, WEEKDAYS, WEEKLY |
| `DeliveryType` | DINE_IN, TAKEAWAY, DESK_DELIVERY |
| `PaymentStatus` | PENDING, PAID, FAILED, REFUNDED, PARTIALLY_REFUNDED |
| `PaymentMethod` | WALLET, UPI, CASH, POSTPAID, SPLIT |
| `RefundStatus` | PENDING, APPROVED, PROCESSED, FAILED |
| `PriorityStatus` | PENDING, APPROVED, REJECTED |
| `WalletTransactionType` | CREDIT, DEBIT, REFUND, TOPUP, ADJUSTMENT |
| `NotifPlatform` | IOS, ANDROID, WEB |
| `AppType` | USER, VENDOR, ADMIN |
| `CommunicationChannel` | EMAIL, SMS, WHATSAPP |
| `CommunicationStatus` | QUEUED, SENT, DELIVERED, FAILED |
| `BroadcastSegmentType` | ALL, ALL_VENDORS, SPECIFIC_TENANT, SPECIFIC_VENDOR |

---

## Schema Additions (append to schema.prisma)

```prisma
// ─────────────────────────────────────────────────────────────
// MODULE 3/5/6 – New Enums
// ─────────────────────────────────────────────────────────────

enum OrderStatus {
  PLACED        // user placed the order — awaiting vendor acceptance
  ACCEPTED      // vendor accepted + ETA set
  PREPARING     // vendor is cooking
  READY         // ready for pickup / delivery
  COMPLETED     // handed over / delivered
  CANCELLED     // cancelled by user or vendor after acceptance
  REJECTED      // vendor rejected before accepting
}

enum OrderType {
  INSTANT       // regular on-the-spot order
  PRE_ORDER     // scheduled for a future slot
  BULK          // bulk/corporate order
  RECURRING     // auto-generated from a recurring subscription
  ADMIN_PLACED  // admin places on behalf of user
}

enum CartStatus {
  ACTIVE
  CHECKED_OUT
  ABANDONED
  EXPIRED
}

enum RecurringFrequency {
  DAILY
  WEEKDAYS
  WEEKLY
}

enum DeliveryType {
  DINE_IN
  TAKEAWAY
  DESK_DELIVERY
}

enum PaymentStatus {
  PENDING
  PAID
  FAILED
  REFUNDED
  PARTIALLY_REFUNDED
}

enum PaymentMethod {
  WALLET
  UPI
  CASH
  POSTPAID
  SPLIT   // partial wallet + another method
}

enum RefundStatus {
  PENDING
  APPROVED
  PROCESSED
  FAILED
}

enum PriorityStatus {
  PENDING
  APPROVED
  REJECTED
}

enum WalletTransactionType {
  CREDIT
  DEBIT
  REFUND
  TOPUP
  ADJUSTMENT
}

enum NotifPlatform {
  IOS
  ANDROID
  WEB
}

enum AppType {
  USER
  VENDOR
  ADMIN
}

enum CommunicationChannel {
  EMAIL
  SMS
  WHATSAPP
}

enum CommunicationStatus {
  QUEUED
  SENT
  DELIVERED
  FAILED
}

enum BroadcastSegmentType {
  ALL             // all users across the platform
  ALL_VENDORS     // all vendor accounts
  SPECIFIC_TENANT // all users in one tenant
  SPECIFIC_VENDOR // users who ordered from a specific vendor
}

// ─────────────────────────────────────────────────────────────
// MODULE 3/5/6 – Vendor Settings
// ─────────────────────────────────────────────────────────────

// Per-vendor operational config — one row per vendor
model VendorSettings {
  id                      String        @id @default(uuid())
  vendor_id               String        @unique  // VendorProfile.id
  order_limits            Json?         // { max_per_hour: 50, per_meal_slot: { lunch: 30 } }
  accepts_bulk            Boolean       @default(false)
  max_bulk_qty_per_item   Int           @default(20)
  batch_mode_enabled      Boolean       @default(false)
  accepts_pre_orders      Boolean       @default(false)
  display_mode_token      String?       // shared read-only token for KDS display
  created_at              DateTime      @default(now())
  updated_at              DateTime      @updatedAt
  vendor                  VendorProfile @relation(fields: [vendor_id], references: [id], onDelete: Cascade)

  @@map("vendor_settings")
}

// ─────────────────────────────────────────────────────────────
// MODULE 3/5/6 – Vendor Holidays
// ─────────────────────────────────────────────────────────────

// A vendor marks a specific calendar date as closed
model VendorHoliday {
  id         String        @id @default(uuid())
  vendor_id  String        // VendorProfile.id
  date       DateTime      @db.Date
  reason     String?
  created_at DateTime      @default(now())
  vendor     VendorProfile @relation(fields: [vendor_id], references: [id], onDelete: Cascade)

  @@unique([vendor_id, date])
  @@index([vendor_id])
  @@map("vendor_holidays")
}

// ─────────────────────────────────────────────────────────────
// MODULE 3/5/6 – Wallet
// ─────────────────────────────────────────────────────────────

// One wallet per user per tenant — tracks meal allowance balance
model UserWallet {
  id           String                @id @default(uuid())
  user_id      String                @unique
  tenant_id    String
  balance      Decimal               @default(0) @db.Decimal(10, 2)
  updated_at   DateTime              @updatedAt
  user         User                  @relation(fields: [user_id], references: [id], onDelete: Cascade)
  tenant       Tenant                @relation(fields: [tenant_id], references: [id])
  transactions WalletTransaction[]

  @@index([tenant_id])
  @@map("user_wallets")
}

// Positive amount = credit, negative = debit
model WalletTransaction {
  id         String                @id @default(uuid())
  wallet_id  String
  order_id   String?
  amount     Decimal               @db.Decimal(10, 2)
  type       WalletTransactionType
  note       String?
  created_at DateTime              @default(now())
  wallet     UserWallet            @relation(fields: [wallet_id], references: [id], onDelete: Cascade)
  order      Order?                @relation(fields: [order_id], references: [id])

  @@index([wallet_id, created_at(sort: Desc)])
  @@index([order_id])
  @@map("wallet_transactions")
}

// ─────────────────────────────────────────────────────────────
// MODULE 3/5/6 – Cart
// ─────────────────────────────────────────────────────────────

// One active cart per user per vendor (one ACTIVE enforced at service layer)
model CartSession {
  id               String          @id @default(uuid())
  user_id          String
  tenant_id        String
  vendor_id        String          // VendorProfile.id
  status           CartStatus      @default(ACTIVE)
  promo_id         String?         // promo applied at cart stage for live discount preview
  notes            String?         @db.Text
  expires_at       DateTime?
  created_at       DateTime        @default(now())
  updated_at       DateTime        @updatedAt
  user             User            @relation(fields: [user_id], references: [id], onDelete: Cascade)
  tenant           Tenant          @relation(fields: [tenant_id], references: [id], onDelete: Cascade)
  vendor           VendorProfile   @relation(fields: [vendor_id], references: [id], onDelete: Cascade)
  promo            Promotion?      @relation(fields: [promo_id], references: [id])
  items            CartItem[]
  order            Order?          // set when CHECKED_OUT
  abandonment_job  CartAbandonmentJob?

  @@index([user_id, status])
  @@index([tenant_id])
  @@index([vendor_id])
  @@map("cart_sessions")
}

// Price, variant, addon snapshot at the moment the item was added to cart
model CartItem {
  id             String       @id @default(uuid())
  cart_id        String
  user_id        String       // denormalized — avoids join for user-level queries
  vendor_id      String       // denormalized — avoids join for vendor-level queries
  tenant_id      String       // denormalized
  item_id        String
  variant_id     String?
  quantity       Int          @default(1)
  unit_price     Decimal      @db.Decimal(10, 2)
  subtotal       Decimal      @db.Decimal(10, 2)
  addons         Json?        // [{ addon_id, name, price }] snapshot
  added_at       DateTime     @default(now())
  updated_at     DateTime     @updatedAt
  cart           CartSession  @relation(fields: [cart_id], references: [id], onDelete: Cascade)
  item           MenuItem     @relation(fields: [item_id], references: [id])
  variant        ItemVariant? @relation(fields: [variant_id], references: [id])

  @@index([cart_id])
  @@index([user_id])
  @@map("cart_items")
}

// Stores the BullMQ job ID so it can be cancelled if user checks out before 30-min delay fires
model CartAbandonmentJob {
  id              String      @id @default(uuid())
  user_id         String      @unique  // one active job per user at a time
  cart_id         String      @unique
  bull_job_id     String      // BullMQ job ID — used to cancel the job on checkout
  scheduled_at    DateTime
  processed_at    DateTime?
  created_at      DateTime    @default(now())
  user            User        @relation(fields: [user_id], references: [id], onDelete: Cascade)
  cart            CartSession @relation(fields: [cart_id], references: [id], onDelete: Cascade)

  @@index([scheduled_at])
  @@map("cart_abandonment_jobs")
}

// ─────────────────────────────────────────────────────────────
// MODULE 3/5/6 – Tax
// ─────────────────────────────────────────────────────────────

model TaxRule {
  id         String   @id @default(uuid())
  tenant_id  String
  category   String   // "FOOD" | "BEVERAGE" | "PACKAGED" etc.
  label      String   // display label e.g. "GST 5%"
  rate       Decimal  @db.Decimal(5, 4)  // 0.0500 = 5%
  is_active  Boolean  @default(true)
  created_by String?
  created_at DateTime @default(now())
  updated_at DateTime @updatedAt
  tenant     Tenant   @relation(fields: [tenant_id], references: [id], onDelete: Cascade)
  creator    User?    @relation("TaxRuleCreatedBy", fields: [created_by], references: [id])
  orders     Order[]

  @@index([tenant_id, is_active])
  @@map("tax_rules")
}

// ─────────────────────────────────────────────────────────────
// MODULE 3/5/6 – Orders
// ─────────────────────────────────────────────────────────────

model Order {
  id                   String              @id @default(uuid())
  order_number         String              @unique  // e.g. "BHJ-20240501-0042"
  user_id              String
  vendor_id            String              // VendorProfile.id
  tenant_id            String
  site_id              String?
  slot_id              String?             // VendorScheduleSlot.id
  cart_id              String?             @unique  // which cart was checked out
  recurring_order_id   String?             // set when auto-generated by recurring subscription
  type                 OrderType           @default(INSTANT)
  status               OrderStatus         @default(PLACED)
  delivery_type        DeliveryType        @default(DINE_IN)
  delivery_address     String?             // desk number / room for DESK_DELIVERY
  subtotal             Decimal             @db.Decimal(10, 2)
  tax_amount           Decimal             @default(0) @db.Decimal(10, 2)
  tax_rule_id          String?
  discount_amount      Decimal             @default(0) @db.Decimal(10, 2)
  subsidy_amount       Decimal             @default(0) @db.Decimal(10, 2)
  total_amount         Decimal             @db.Decimal(10, 2)
  promo_id             String?
  payment_status       PaymentStatus       @default(PENDING)
  payment_method       PaymentMethod?
  wallet_amount_used   Decimal             @default(0) @db.Decimal(10, 2)
  payment_ref          String?             // gateway / UPI transaction ID
  paid_at              DateTime?
  notes                Json?               // { instructions, dietary_tags[], allergen_note }
  is_priority          Boolean             @default(false)
  priority_reason      String?
  eta_minutes          Int?                // vendor-set ETA in minutes
  scheduled_for        DateTime?           // for PRE_ORDER type
  estimated_ready_at   DateTime?           // computed from eta_minutes when vendor accepts
  placed_at            DateTime            @default(now())
  accepted_at          DateTime?
  ready_at             DateTime?
  completed_at         DateTime?
  reject_reason        String?
  cancelled_at         DateTime?
  cancel_reason        String?             @db.Text
  cancelled_by         String?             // user ID of whoever cancelled
  cancelled_by_role    String?             // "USER" | "VENDOR" | "ADMIN"
  admin_note           String?             @db.Text  // internal note added by admin
  last_modified_by_admin String?           // admin user ID of last admin edit
  created_at           DateTime            @default(now())
  updated_at           DateTime            @updatedAt

  user                 User                @relation("OrdersByUser", fields: [user_id], references: [id])
  vendor               VendorProfile       @relation("OrdersForVendor", fields: [vendor_id], references: [id])
  tenant               Tenant              @relation(fields: [tenant_id], references: [id])
  site                 TenantSite?         @relation(fields: [site_id], references: [id])
  slot                 VendorScheduleSlot? @relation(fields: [slot_id], references: [id])
  cart                 CartSession?        @relation(fields: [cart_id], references: [id])
  recurring_order      RecurringOrder?     @relation("GeneratedOrders", fields: [recurring_order_id], references: [id])
  tax_rule             TaxRule?            @relation(fields: [tax_rule_id], references: [id])
  promo                Promotion?          @relation(fields: [promo_id], references: [id])
  canceller            User?               @relation("OrderCancelledBy", fields: [cancelled_by], references: [id])
  admin_modifier       User?               @relation("OrderAdminModified", fields: [last_modified_by_admin], references: [id])
  items                OrderItem[]
  status_history       OrderStatusHistory[]
  edit_history         OrderEditHistory[]
  refunds              Refund[]
  priority_logs        OrderPriorityLog[]
  wallet_transactions  WalletTransaction[]
  notification_logs    NotificationLog[]
  admin_audit_logs     AdminAuditLog[]
  rating               VendorRating?

  @@index([user_id, status])
  @@index([vendor_id, status])
  @@index([tenant_id, placed_at(sort: Desc)])
  @@index([vendor_id, placed_at(sort: Desc)])
  @@index([status, payment_status])
  @@index([type, scheduled_for])
  @@map("orders")
}

// All fields frozen at the moment the order was placed — immutable
model OrderItem {
  id             String       @id @default(uuid())
  order_id       String
  item_id        String
  variant_id     String?
  name           String       // frozen snapshot of item name
  unit_price     Decimal      @db.Decimal(10, 2)
  quantity       Int          @default(1)
  subtotal       Decimal      @db.Decimal(10, 2)
  addons         Json?        // [{ addon_id, name, price }] snapshot
  order          Order        @relation(fields: [order_id], references: [id], onDelete: Cascade)
  item           MenuItem     @relation(fields: [item_id], references: [id])
  variant        ItemVariant? @relation(fields: [variant_id], references: [id])

  @@index([order_id])
  @@map("order_items")
}

// from_status is required for the DB trigger auto_log_order_status
model OrderStatusHistory {
  id              String      @id @default(uuid())
  order_id        String
  from_status     OrderStatus?
  to_status       OrderStatus
  changed_by      String?     // user ID
  changed_by_role String?     // "USER" | "VENDOR" | "ADMIN" | "SYSTEM"
  metadata        Json?       // { admin_reason, eta_change, reject_reason, etc. }
  changed_at      DateTime    @default(now())
  order           Order       @relation(fields: [order_id], references: [id], onDelete: Cascade)
  actor           User?       @relation(fields: [changed_by], references: [id])

  @@index([order_id, changed_at(sort: Desc)])
  @@map("order_status_history")
}

// Full item snapshot before and after each edit — not field-level diff
// Enables complete rollback and clear "what changed" display in UI
model OrderEditHistory {
  id             String   @id @default(uuid())
  order_id       String
  old_items      Json     // full order items array before edit
  new_items      Json     // full order items array after edit
  edited_by      String
  edited_by_role String   // "USER" | "VENDOR"
  reason         String?
  edited_at      DateTime @default(now())
  order          Order    @relation(fields: [order_id], references: [id], onDelete: Cascade)
  editor         User     @relation(fields: [edited_by], references: [id])

  @@index([order_id])
  @@map("order_edit_history")
}

// ─────────────────────────────────────────────────────────────
// MODULE 3/5/6 – Recurring Orders / Subscriptions
// ─────────────────────────────────────────────────────────────

// Subscription config — batch processor reads next_order_at daily and places Order rows
model RecurringOrder {
  id               String              @id @default(uuid())
  user_id          String
  vendor_id        String              // VendorProfile.id
  tenant_id        String
  slot_id          String?
  frequency        RecurringFrequency
  days             Int[]               // [1,2,3,4,5] Mon-Fri; [2,4] Tue+Thu; empty = all days of freq
  cart_snapshot    Json                // full cart at setup time: [{item_id, variant_id?, qty, addons?, notes?}]
  delivery_type    DeliveryType        @default(DINE_IN)
  delivery_address String?
  start_date       DateTime            @db.Date
  end_date         DateTime?           @db.Date
  is_active        Boolean             @default(true)
  next_order_at    DateTime?           // UTC datetime of next batch run
  created_at       DateTime            @default(now())
  updated_at       DateTime            @updatedAt
  user             User                @relation(fields: [user_id], references: [id], onDelete: Cascade)
  vendor           VendorProfile       @relation(fields: [vendor_id], references: [id], onDelete: Cascade)
  tenant           Tenant              @relation(fields: [tenant_id], references: [id])
  slot             VendorScheduleSlot? @relation(fields: [slot_id], references: [id])
  pauses           SubscriptionPause[]
  generated_orders Order[]             @relation("GeneratedOrders")

  @@index([user_id, is_active])
  @@index([vendor_id, is_active])
  @@index([next_order_at])
  @@map("recurring_orders")
}

// Event-based pause: user pauses now, resumes when ready — not a pre-scheduled date range
model SubscriptionPause {
  id              String         @id @default(uuid())
  subscription_id String
  paused_by_role  String         // "USER" | "VENDOR"
  reason          String?
  paused_at       DateTime       @default(now())
  resumed_at      DateTime?      // null = still paused
  subscription    RecurringOrder @relation(fields: [subscription_id], references: [id], onDelete: Cascade)

  @@index([subscription_id])
  @@map("subscription_pauses")
}

// ─────────────────────────────────────────────────────────────
// MODULE 3/5/6 – Admin Audit Logs (orders-specific)
// ─────────────────────────────────────────────────────────────

// Separate from the general AuditLog — tracks order-level admin interventions only
model AdminAuditLog {
  id         String   @id @default(uuid())
  order_id   String?
  admin_id   String
  action     String   // "FORCE_STATUS" | "MANUAL_REFUND" | "ADD_NOTE" | "EDIT_ORDER"
  reason     String?
  metadata   Json?    // { old_status, new_status, refund_amount, etc. }
  created_at DateTime @default(now())
  order      Order?   @relation(fields: [order_id], references: [id])
  admin      User     @relation("AdminAuditActor", fields: [admin_id], references: [id])

  @@index([order_id])
  @@index([admin_id])
  @@index([created_at(sort: Desc)])
  @@map("admin_audit_logs")
}

// ─────────────────────────────────────────────────────────────
// MODULE 3/5/6 – Notifications
// ─────────────────────────────────────────────────────────────

model DeviceToken {
  id          String        @id @default(uuid())
  user_id     String
  fcm_token   String        @unique
  platform    NotifPlatform
  app_type    AppType
  created_at  DateTime      @default(now())
  updated_at  DateTime      @updatedAt
  user        User          @relation(fields: [user_id], references: [id], onDelete: Cascade)

  @@index([user_id])
  @@map("device_tokens")
}

// Per-user notification inbox; order_id enables deep-link from notification to order screen
model NotificationLog {
  id       String    @id @default(uuid())
  user_id  String
  order_id String?
  title    String
  body     String    @db.Text
  data     Json?     // { deep_link, order_id, screen, etc. }
  type     String?   // "ORDER_STATUS" | "BROADCAST" | "PROMO" | "REFUND" | "SYSTEM"
  is_read  Boolean   @default(false)
  sent_at  DateTime  @default(now())
  read_at  DateTime?
  user     User      @relation(fields: [user_id], references: [id], onDelete: Cascade)
  order    Order?    @relation(fields: [order_id], references: [id])

  @@index([user_id, is_read])
  @@index([user_id, sent_at(sort: Desc)])
  @@map("notification_logs")
}

model NotificationBroadcast {
  id           String               @id @default(uuid())
  tenant_id    String?              // null = platform-wide
  title        String
  body         String               @db.Text
  data         Json?
  segment_type BroadcastSegmentType
  segment_id   String?              // vendor_id or tenant_id depending on segment_type
  deep_link    String?              // client-side route to open on tap
  scheduled_at DateTime?
  sent_at      DateTime?
  total_sent   Int                  @default(0)
  sent_by      String
  created_at   DateTime             @default(now())
  tenant       Tenant?              @relation(fields: [tenant_id], references: [id])
  sender       User                 @relation("BroadcastSentBy", fields: [sent_by], references: [id])
  delivery_logs NotificationDeliveryLog[]

  @@index([tenant_id])
  @@index([sent_at])
  @@map("notification_broadcasts")
}

// Tracks delivery AND open status per token — needed for CTR = opened/delivered × 100
model NotificationDeliveryLog {
  id           String                @id @default(uuid())
  broadcast_id String
  user_id      String
  fcm_token    String
  delivered    Boolean               @default(false)
  opened       Boolean               @default(false)
  opened_at    DateTime?
  error        String?
  sent_at      DateTime              @default(now())
  broadcast    NotificationBroadcast @relation(fields: [broadcast_id], references: [id], onDelete: Cascade)
  user         User                  @relation(fields: [user_id], references: [id])

  @@index([broadcast_id])
  @@index([user_id])
  @@map("notification_delivery_logs")
}

// Vendor alert behavior (sound/volume for KDS) + per-type opt-in toggles
model VendorNotificationPref {
  id                      String        @id @default(uuid())
  vendor_id               String        @unique  // VendorProfile.id
  // KDS alert behavior
  sound_enabled           Boolean       @default(true)
  volume_level            Int           @default(80)   // 0–100
  repeat_interval_seconds Int           @default(30)   // re-alert if order not actioned
  // Notification type toggles
  new_order               Boolean       @default(true)
  order_cancelled         Boolean       @default(true)
  order_ready             Boolean       @default(true)
  low_stock               Boolean       @default(false)
  daily_summary           Boolean       @default(false)
  updated_at              DateTime      @updatedAt
  vendor                  VendorProfile @relation(fields: [vendor_id], references: [id], onDelete: Cascade)

  @@map("vendor_notification_prefs")
}

// User-level notification opt-in/out per channel per category (EP-142, screen U-42)
model UserNotificationPref {
  id                   String   @id @default(uuid())
  user_id              String   @unique
  push_order_updates   Boolean  @default(true)   // order status changes
  email_order_updates  Boolean  @default(true)   // order confirmations
  sms_order_updates    Boolean  @default(false)  // SMS for status changes
  push_promotions      Boolean  @default(true)
  push_broadcasts      Boolean  @default(true)   // admin broadcast pushes
  email_digest         Boolean  @default(false)  // daily/weekly email digest
  updated_at           DateTime @updatedAt
  user                 User     @relation(fields: [user_id], references: [id], onDelete: Cascade)

  @@map("user_notification_prefs")
}

// ─────────────────────────────────────────────────────────────
// MODULE 3/5/6 – Operational Support
// ─────────────────────────────────────────────────────────────

model Refund {
  id           String       @id @default(uuid())
  order_id     String
  amount       Decimal      @db.Decimal(10, 2)
  reason       String       @db.Text
  status       RefundStatus @default(PENDING)
  initiated_by String       // "USER" | "VENDOR" | "ADMIN"
  requested_by String       // user ID of requester
  processed_by String?
  processed_at DateTime?
  payment_ref  String?      // gateway refund transaction ID
  created_at   DateTime     @default(now())
  updated_at   DateTime     @updatedAt
  order        Order        @relation(fields: [order_id], references: [id])
  requester    User         @relation("RefundRequestedBy", fields: [requested_by], references: [id])
  processor    User?        @relation("RefundProcessedBy", fields: [processed_by], references: [id])

  @@index([order_id])
  @@index([status])
  @@map("refunds")
}

model OrderPriorityLog {
  id           String         @id @default(uuid())
  order_id     String
  requested_by String
  reason       String
  status       PriorityStatus @default(PENDING)
  approved_by  String?
  created_at   DateTime       @default(now())
  order        Order          @relation(fields: [order_id], references: [id], onDelete: Cascade)
  requester    User           @relation("PriorityRequestedBy", fields: [requested_by], references: [id])
  approver     User?          @relation("PriorityApprovedBy", fields: [approved_by], references: [id])

  @@index([order_id])
  @@map("order_priority_log")
}

// Records each vendor batch item-status update (EP-134 PUT /vendor/orders/batch-status)
model BatchLog {
  id            String        @id @default(uuid())
  vendor_id     String        // VendorProfile.id
  item_id       String
  count_updated Int
  from_status   OrderStatus
  to_status     OrderStatus
  updated_by    String        // vendor user ID
  created_at    DateTime      @default(now())
  vendor        VendorProfile @relation(fields: [vendor_id], references: [id])
  item          MenuItem      @relation(fields: [item_id], references: [id])
  actor         User          @relation(fields: [updated_by], references: [id])

  @@index([vendor_id, created_at(sort: Desc)])
  @@map("batch_logs")
}

// Run log for background cron jobs (recurring orders, auto-status, abandonment nudges)
model BatchRunLog {
  id         String   @id @default(uuid())
  run_date   DateTime @db.Date
  type       String   // "RECURRING_ORDERS" | "VENDOR_AUTO_STATUS" | "ABANDONMENT_NUDGE"
  total      Int      @default(0)
  success    Int      @default(0)
  failed     Int      @default(0)
  error      String?  @db.Text
  created_at DateTime @default(now())

  @@index([run_date, type])
  @@map("batch_run_logs")
}

model CommunicationLog {
  id         String               @id @default(uuid())
  user_id    String?
  channel    CommunicationChannel
  recipient  String               // email address or phone number
  subject    String?
  message    String               @db.Text
  type       String?              // "ORDER_CONFIRM" | "PAYMENT_FAILED" | "DAILY_DIGEST"
  status     CommunicationStatus  @default(QUEUED)
  provider_id String?             // external provider message ID (MSG91, SendGrid)
  sent_at    DateTime?
  error      String?
  created_at DateTime             @default(now())
  user       User?                @relation(fields: [user_id], references: [id])

  @@index([user_id])
  @@index([channel, status])
  @@map("communication_logs")
}
```

---

## Required Back-Relation Additions to Existing Models

> Add these relation fields to existing models in `schema.prisma` when applying the migration.
> Back-relations only — no new columns are created in those existing tables.

### `User` model

```prisma
// Wallet
wallet                      UserWallet?
// Cart & Orders
cart_sessions               CartSession[]
cart_items                  CartItem[]
orders                      Order[]               @relation("OrdersByUser")
orders_cancelled            Order[]               @relation("OrderCancelledBy")
orders_admin_modified       Order[]               @relation("OrderAdminModified")
recurring_orders            RecurringOrder[]
// Tax
tax_rules_created           TaxRule[]             @relation("TaxRuleCreatedBy")
// Order audit
order_status_changes        OrderStatusHistory[]
order_edits                 OrderEditHistory[]
// Refunds
refunds_requested           Refund[]              @relation("RefundRequestedBy")
refunds_processed           Refund[]              @relation("RefundProcessedBy")
// Priority
priority_requests           OrderPriorityLog[]    @relation("PriorityRequestedBy")
priority_approvals          OrderPriorityLog[]    @relation("PriorityApprovedBy")
// Batch
batch_logs                  BatchLog[]
// Admin audit
admin_audit_logs            AdminAuditLog[]       @relation("AdminAuditActor")
// Notifications
device_tokens               DeviceToken[]
notification_logs           NotificationLog[]
notification_delivery_logs  NotificationDeliveryLog[]
broadcasts_sent             NotificationBroadcast[] @relation("BroadcastSentBy")
// Notification preferences
notification_pref           UserNotificationPref?
// Cart abandonment
abandonment_job             CartAbandonmentJob?
// Comms
communication_logs          CommunicationLog[]
```

### `VendorProfile` model

```prisma
settings                    VendorSettings?
holidays                    VendorHoliday[]
cart_sessions               CartSession[]
orders                      Order[]               @relation("OrdersForVendor")
recurring_orders            RecurringOrder[]
vendor_notification_pref    VendorNotificationPref?
batch_logs                  BatchLog[]
```

### `Tenant` model

```prisma
cart_sessions               CartSession[]
orders                      Order[]
recurring_orders            RecurringOrder[]
tax_rules                   TaxRule[]
user_wallets                UserWallet[]
notification_broadcasts     NotificationBroadcast[]
```

### `TenantSite` model

```prisma
orders  Order[]
```

### `VendorScheduleSlot` model

```prisma
orders           Order[]
recurring_orders RecurringOrder[]
```

### `MenuItem` model

```prisma
cart_items   CartItem[]
order_items  OrderItem[]
batch_logs   BatchLog[]
```

### `ItemVariant` model

```prisma
cart_items  CartItem[]
order_items OrderItem[]
```

### `Promotion` model

```prisma
cart_sessions  CartSession[]
orders         Order[]
```

### `VendorRating` model — upgrade `order_id` field

```prisma
// BEFORE (current — raw string, no FK):
order_id  String?

// AFTER (add @unique and @relation):
order_id  String?  @unique  // one rating per order
order     Order?   @relation(fields: [order_id], references: [id])
```

---

## DB Triggers (run after migration)

```sql
-- TRIGGER 1: Auto-insert order_status_history on order status change
CREATE OR REPLACE FUNCTION log_order_status_change()
RETURNS TRIGGER AS $$
BEGIN
  IF OLD.status IS DISTINCT FROM NEW.status THEN
    INSERT INTO order_status_history
      (order_id, from_status, to_status, changed_by_role, changed_at)
    VALUES
      (NEW.id, OLD.status, NEW.status, 'SYSTEM', NOW());
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER auto_log_order_status
  AFTER UPDATE ON orders
  FOR EACH ROW
  EXECUTE FUNCTION log_order_status_change();


-- TRIGGER 2: Mark cart as CHECKED_OUT when an order is created from it
CREATE OR REPLACE FUNCTION clear_cart_on_order()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.cart_id IS NOT NULL THEN
    UPDATE cart_sessions
    SET status = 'CHECKED_OUT', updated_at = NOW()
    WHERE id = NEW.cart_id;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER auto_clear_cart
  AFTER INSERT ON orders
  FOR EACH ROW
  EXECUTE FUNCTION clear_cart_on_order();


-- TRIGGER 3: Auto-compute estimated_ready_at when vendor sets eta_minutes
CREATE OR REPLACE FUNCTION compute_estimated_ready()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.eta_minutes IS NOT NULL
     AND (OLD.eta_minutes IS NULL OR NEW.eta_minutes IS DISTINCT FROM OLD.eta_minutes) THEN
    NEW.estimated_ready_at := NOW() + (NEW.eta_minutes * INTERVAL '1 minute');
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER auto_compute_eta
  BEFORE UPDATE ON orders
  FOR EACH ROW
  EXECUTE FUNCTION compute_estimated_ready();
```

---

## RLS Policies (run after migration)

```sql
-- orders: users see only their own; vendors see only theirs; admins see all
CREATE POLICY "users_see_own_orders" ON orders
  FOR SELECT USING (user_id = (auth.jwt() ->> 'sub')::uuid);

CREATE POLICY "vendors_see_own_orders" ON orders
  FOR SELECT USING (
    vendor_id IN (
      SELECT id FROM vendor_profiles
      WHERE user_id = (auth.jwt() ->> 'sub')::uuid
    )
  );

CREATE POLICY "admin_see_all_orders" ON orders
  FOR ALL USING (auth.jwt() ->> 'role' IN ('SUPER_ADMIN', 'OPS_ADMIN', 'TECH_ADMIN'));

-- cart_items: users manage only their own
CREATE POLICY "users_own_cart_items" ON cart_items
  FOR ALL USING (user_id = (auth.jwt() ->> 'sub')::uuid);

-- notification_logs: users see only their own
CREATE POLICY "users_own_notifications" ON notification_logs
  FOR ALL USING (user_id = (auth.jwt() ->> 'sub')::uuid);

-- device_tokens: users manage only their own
CREATE POLICY "users_own_device_tokens" ON device_tokens
  FOR ALL USING (user_id = (auth.jwt() ->> 'sub')::uuid);

-- recurring_orders: users manage their own; vendors see theirs
CREATE POLICY "users_own_recurring_orders" ON recurring_orders
  FOR SELECT USING (user_id = (auth.jwt() ->> 'sub')::uuid);

CREATE POLICY "vendors_see_recurring_orders" ON recurring_orders
  FOR SELECT USING (
    vendor_id IN (
      SELECT id FROM vendor_profiles
      WHERE user_id = (auth.jwt() ->> 'sub')::uuid
    )
  );
```

---

## Supabase Realtime (enable after migration)

```sql
ALTER PUBLICATION supabase_realtime ADD TABLE orders;
ALTER PUBLICATION supabase_realtime ADD TABLE order_status_history;
```

---

## Key Design Decisions

| Decision | Reason |
|----------|--------|
| `CartSession` — no unique constraint on `(user_id, vendor_id)` | History of CHECKED_OUT / ABANDONED carts must be preserved. One ACTIVE cart per user per vendor enforced at service layer only. |
| `Order.cart_id` is `@unique` | One cart → at most one order. Enforced at DB level. |
| `Order.recurring_order_id` | Batch processor sets this FK when auto-generating daily orders, enabling full traceability. |
| `CartItem` denormalizes `user_id`, `vendor_id`, `tenant_id` | Avoids join to `cart_sessions` for common queries like "all of this user's cart items across vendors". |
| `CartAbandonmentJob.bull_job_id` | Must store the BullMQ job ID so the service can call `job.remove()` when user checks out, preventing a spurious push. |
| `OrderEditHistory` uses JSON snapshots not field diffs | Orders have a structured `items[]` array — a JSON snapshot of old vs new items is more useful in UI ("you changed this") than individual field rows. |
| `OrderStatusHistory.from_status` | Required by DB trigger Trigger 1 — and lets the vendor app show the transition arrow (ACCEPTED → PREPARING). |
| `RecurringOrder.days Int[]` | Allows WEEKLY on Tue + Thu `[2, 4]` which a `frequency` enum alone can't express. Empty array = all applicable days for the frequency. |
| `SubscriptionPause` is event-based not date-range | User pauses now, resumes when ready — not pre-scheduled. `resumed_at = null` means currently paused. |
| `VendorNotificationPref` merges sound config + type toggles | Both are per-vendor notification preferences; one table avoids an unnecessary join. |
| `NotificationDeliveryLog` tracks `opened` separately | Needed for CTR = `opened / delivered × 100` in EP-155 analytics. |
| `BatchLog` (vendor batch) vs `BatchRunLog` (cron jobs) | Serve completely different purposes — one is vendor action history (EP-134), the other is infra observability for cron runs. |
| `VendorSettings` is a new model (not on VendorProfile) | Keeps VendorProfile lean; operational config changes frequently and can be upserted independently without touching the main profile record. |
| `AdminAuditLog` separate from general `AuditLog` | Orders-specific interventions need structured `order_id` FK, `metadata Json`, and fast lookup by `order_id`. General AuditLog is too broad. |
| `TaxRule` has back-relation `orders Order[]` | Enables tax reporting: "total tax collected under rule X this month". |
| `Order.wallet_amount_used` stored separately | Supports SPLIT payments (partial wallet + UPI) without a separate payments table for Module 3. |
| `BatchRunLog.type` kept as `String` | Batch job types grow over time — an enum would require a migration for every new cron job type. |
