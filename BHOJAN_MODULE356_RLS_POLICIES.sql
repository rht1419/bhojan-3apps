-- ============================================================
-- BHOJAN MODULE 3/5/6 — ROW LEVEL SECURITY POLICIES (v1.1)
-- Schema: Cart · Orders · Notifications · Recurring Orders
-- Execute in: Supabase SQL Editor — paste entire file at once
-- Prerequisite: Module 1 + Module 2 RLS already applied
-- ============================================================
--
-- ARCHITECTURE NOTE:
--   NestJS backend connects using service-role/superuser access
--   and bypasses RLS. These policies exist as defense-in-depth
--   for:
--     1. Supabase Realtime subscriptions
--     2. PostgREST direct API access
--     3. Supabase Studio access
--     4. Future supabase-js client integrations
--
--   Business validation still belongs in NestJS services.
--
-- v1.1 fixes vs v1.0:
--   - subscription_pauses: fixed column name (subscription_id, not recurring_order_id)
--   - Added RLS for: vendor_settings, device_tokens, user_wallets,
--     wallet_transactions, admin_audit_logs, order_priority_log,
--     notification_broadcasts
-- ============================================================


-- ============================================================
-- ENABLE RLS
-- ============================================================

ALTER TABLE cart_sessions              ENABLE ROW LEVEL SECURITY;
ALTER TABLE cart_items                 ENABLE ROW LEVEL SECURITY;
ALTER TABLE orders                     ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_items                ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_status_history       ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_edit_history         ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_priority_log         ENABLE ROW LEVEL SECURITY;
ALTER TABLE recurring_orders           ENABLE ROW LEVEL SECURITY;
ALTER TABLE subscription_pauses        ENABLE ROW LEVEL SECURITY;
ALTER TABLE refunds                    ENABLE ROW LEVEL SECURITY;
ALTER TABLE admin_audit_logs           ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_logs          ENABLE ROW LEVEL SECURITY;
ALTER TABLE notification_broadcasts    ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_notification_prefs    ENABLE ROW LEVEL SECURITY;
ALTER TABLE vendor_notification_prefs  ENABLE ROW LEVEL SECURITY;
ALTER TABLE vendor_holidays            ENABLE ROW LEVEL SECURITY;
ALTER TABLE vendor_settings            ENABLE ROW LEVEL SECURITY;
ALTER TABLE device_tokens              ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_wallets               ENABLE ROW LEVEL SECURITY;
ALTER TABLE wallet_transactions        ENABLE ROW LEVEL SECURITY;


-- ============================================================
-- HELPER: resolve vendor_profile_id for the current user
-- Used in multiple policies below
-- ============================================================

-- (Inline subquery — no function needed, keeps policies atomic)


-- ============================================================
-- CART SESSIONS
-- ============================================================

DROP POLICY IF EXISTS "Users view own cart sessions"   ON cart_sessions;
DROP POLICY IF EXISTS "Users manage own cart sessions" ON cart_sessions;

CREATE POLICY "Users view own cart sessions"
ON cart_sessions FOR SELECT
USING (auth.uid()::text = user_id);

CREATE POLICY "Users manage own cart sessions"
ON cart_sessions FOR ALL
USING (auth.uid()::text = user_id)
WITH CHECK (auth.uid()::text = user_id);


-- ============================================================
-- CART ITEMS
-- ============================================================

DROP POLICY IF EXISTS "Users manage own cart items" ON cart_items;

CREATE POLICY "Users manage own cart items"
ON cart_items FOR ALL
USING (
    cart_id IN (
        SELECT id FROM cart_sessions
        WHERE user_id = auth.uid()::text
    )
)
WITH CHECK (
    cart_id IN (
        SELECT id FROM cart_sessions
        WHERE user_id = auth.uid()::text
    )
);


-- ============================================================
-- ORDERS
-- ============================================================

DROP POLICY IF EXISTS "Users view own orders"           ON orders;
DROP POLICY IF EXISTS "Users create own orders"         ON orders;
DROP POLICY IF EXISTS "Users update cancellable orders" ON orders;
DROP POLICY IF EXISTS "Vendors view assigned orders"    ON orders;
DROP POLICY IF EXISTS "Vendors update assigned orders"  ON orders;
DROP POLICY IF EXISTS "Admins full access orders"       ON orders;

CREATE POLICY "Users view own orders"
ON orders FOR SELECT
USING (auth.uid()::text = user_id);

CREATE POLICY "Users create own orders"
ON orders FOR INSERT
WITH CHECK (auth.uid()::text = user_id);

CREATE POLICY "Users update cancellable orders"
ON orders FOR UPDATE
USING (auth.uid()::text = user_id);

CREATE POLICY "Vendors view assigned orders"
ON orders FOR SELECT
USING (
    vendor_id IN (
        SELECT id FROM vendor_profiles
        WHERE user_id = auth.uid()::text
    )
);

CREATE POLICY "Vendors update assigned orders"
ON orders FOR UPDATE
USING (
    vendor_id IN (
        SELECT id FROM vendor_profiles
        WHERE user_id = auth.uid()::text
    )
);

CREATE POLICY "Admins full access orders"
ON orders FOR ALL
USING (
    (auth.jwt() ->> 'role') IN ('SUPER_ADMIN', 'OPS_ADMIN')
);


-- ============================================================
-- ORDER ITEMS
-- ============================================================

DROP POLICY IF EXISTS "Users view own order items"         ON order_items;
DROP POLICY IF EXISTS "Vendors view assigned order items"  ON order_items;

CREATE POLICY "Users view own order items"
ON order_items FOR SELECT
USING (
    order_id IN (
        SELECT id FROM orders
        WHERE user_id = auth.uid()::text
    )
);

CREATE POLICY "Vendors view assigned order items"
ON order_items FOR SELECT
USING (
    order_id IN (
        SELECT o.id FROM orders o
        JOIN vendor_profiles vp ON vp.id = o.vendor_id
        WHERE vp.user_id = auth.uid()::text
    )
);


-- ============================================================
-- ORDER STATUS HISTORY
-- ============================================================

DROP POLICY IF EXISTS "Users view own order history"       ON order_status_history;
DROP POLICY IF EXISTS "Vendors view assigned order history" ON order_status_history;

CREATE POLICY "Users view own order history"
ON order_status_history FOR SELECT
USING (
    order_id IN (
        SELECT id FROM orders
        WHERE user_id = auth.uid()::text
    )
);

CREATE POLICY "Vendors view assigned order history"
ON order_status_history FOR SELECT
USING (
    order_id IN (
        SELECT o.id FROM orders o
        JOIN vendor_profiles vp ON vp.id = o.vendor_id
        WHERE vp.user_id = auth.uid()::text
    )
);


-- ============================================================
-- ORDER EDIT HISTORY
-- ============================================================

DROP POLICY IF EXISTS "Users view own order edit history"      ON order_edit_history;
DROP POLICY IF EXISTS "Vendors view assigned order edit history" ON order_edit_history;

CREATE POLICY "Users view own order edit history"
ON order_edit_history FOR SELECT
USING (
    order_id IN (
        SELECT id FROM orders
        WHERE user_id = auth.uid()::text
    )
);

CREATE POLICY "Vendors view assigned order edit history"
ON order_edit_history FOR SELECT
USING (
    order_id IN (
        SELECT o.id FROM orders o
        JOIN vendor_profiles vp ON vp.id = o.vendor_id
        WHERE vp.user_id = auth.uid()::text
    )
);


-- ============================================================
-- ORDER PRIORITY LOG
-- ============================================================

DROP POLICY IF EXISTS "Users view own priority requests"    ON order_priority_log;
DROP POLICY IF EXISTS "Vendors view assigned priority logs" ON order_priority_log;
DROP POLICY IF EXISTS "Admins full access priority logs"    ON order_priority_log;

CREATE POLICY "Users view own priority requests"
ON order_priority_log FOR SELECT
USING (
    order_id IN (
        SELECT id FROM orders
        WHERE user_id = auth.uid()::text
    )
);

CREATE POLICY "Vendors view assigned priority logs"
ON order_priority_log FOR SELECT
USING (
    order_id IN (
        SELECT o.id FROM orders o
        JOIN vendor_profiles vp ON vp.id = o.vendor_id
        WHERE vp.user_id = auth.uid()::text
    )
);

CREATE POLICY "Admins full access priority logs"
ON order_priority_log FOR ALL
USING (
    (auth.jwt() ->> 'role') IN ('SUPER_ADMIN', 'OPS_ADMIN')
);


-- ============================================================
-- RECURRING ORDERS
-- ============================================================

DROP POLICY IF EXISTS "Users manage recurring orders"               ON recurring_orders;
DROP POLICY IF EXISTS "Vendors view assigned recurring orders"      ON recurring_orders;

CREATE POLICY "Users manage recurring orders"
ON recurring_orders FOR ALL
USING (auth.uid()::text = user_id)
WITH CHECK (auth.uid()::text = user_id);

CREATE POLICY "Vendors view assigned recurring orders"
ON recurring_orders FOR SELECT
USING (
    vendor_id IN (
        SELECT id FROM vendor_profiles
        WHERE user_id = auth.uid()::text
    )
);


-- ============================================================
-- SUBSCRIPTION PAUSES
-- FIX v1.1: column is subscription_id (not recurring_order_id)
-- ============================================================

DROP POLICY IF EXISTS "Users view own subscription pauses"    ON subscription_pauses;
DROP POLICY IF EXISTS "Vendors view assigned subscription pauses" ON subscription_pauses;

CREATE POLICY "Users view own subscription pauses"
ON subscription_pauses FOR SELECT
USING (
    subscription_id IN (
        SELECT id FROM recurring_orders
        WHERE user_id = auth.uid()::text
    )
);

CREATE POLICY "Vendors view assigned subscription pauses"
ON subscription_pauses FOR SELECT
USING (
    subscription_id IN (
        SELECT ro.id FROM recurring_orders ro
        JOIN vendor_profiles vp ON vp.id = ro.vendor_id
        WHERE vp.user_id = auth.uid()::text
    )
);


-- ============================================================
-- REFUNDS
-- ============================================================

DROP POLICY IF EXISTS "Users view own refunds"  ON refunds;
DROP POLICY IF EXISTS "Admins manage refunds"   ON refunds;

CREATE POLICY "Users view own refunds"
ON refunds FOR SELECT
USING (
    order_id IN (
        SELECT id FROM orders
        WHERE user_id = auth.uid()::text
    )
);

CREATE POLICY "Admins manage refunds"
ON refunds FOR ALL
USING (
    (auth.jwt() ->> 'role') IN ('SUPER_ADMIN', 'OPS_ADMIN')
);


-- ============================================================
-- ADMIN AUDIT LOGS
-- ============================================================

DROP POLICY IF EXISTS "Admins view audit logs" ON admin_audit_logs;

CREATE POLICY "Admins view audit logs"
ON admin_audit_logs FOR SELECT
USING (
    (auth.jwt() ->> 'role') IN ('SUPER_ADMIN', 'OPS_ADMIN')
);


-- ============================================================
-- NOTIFICATIONS
-- ============================================================

DROP POLICY IF EXISTS "Users view own notifications"   ON notification_logs;
DROP POLICY IF EXISTS "Users update own notifications" ON notification_logs;

CREATE POLICY "Users view own notifications"
ON notification_logs FOR SELECT
USING (auth.uid()::text = user_id);

CREATE POLICY "Users update own notifications"
ON notification_logs FOR UPDATE
USING (auth.uid()::text = user_id);


-- ============================================================
-- NOTIFICATION BROADCASTS (admin-managed campaigns)
-- ============================================================

DROP POLICY IF EXISTS "Admins manage broadcasts" ON notification_broadcasts;

CREATE POLICY "Admins manage broadcasts"
ON notification_broadcasts FOR ALL
USING (
    (auth.jwt() ->> 'role') IN ('SUPER_ADMIN', 'OPS_ADMIN')
);


-- ============================================================
-- USER NOTIFICATION PREFS
-- ============================================================

DROP POLICY IF EXISTS "Users manage own notification prefs" ON user_notification_prefs;

CREATE POLICY "Users manage own notification prefs"
ON user_notification_prefs FOR ALL
USING (auth.uid()::text = user_id)
WITH CHECK (auth.uid()::text = user_id);


-- ============================================================
-- VENDOR NOTIFICATION PREFS
-- ============================================================

DROP POLICY IF EXISTS "Vendors manage own notification prefs" ON vendor_notification_prefs;

CREATE POLICY "Vendors manage own notification prefs"
ON vendor_notification_prefs FOR ALL
USING (
    vendor_id IN (
        SELECT id FROM vendor_profiles
        WHERE user_id = auth.uid()::text
    )
)
WITH CHECK (
    vendor_id IN (
        SELECT id FROM vendor_profiles
        WHERE user_id = auth.uid()::text
    )
);


-- ============================================================
-- VENDOR SETTINGS
-- ============================================================

DROP POLICY IF EXISTS "Vendors manage own settings" ON vendor_settings;

CREATE POLICY "Vendors manage own settings"
ON vendor_settings FOR ALL
USING (
    vendor_id IN (
        SELECT id FROM vendor_profiles
        WHERE user_id = auth.uid()::text
    )
)
WITH CHECK (
    vendor_id IN (
        SELECT id FROM vendor_profiles
        WHERE user_id = auth.uid()::text
    )
);


-- ============================================================
-- VENDOR HOLIDAYS
-- ============================================================

DROP POLICY IF EXISTS "Vendors manage own holidays" ON vendor_holidays;

CREATE POLICY "Vendors manage own holidays"
ON vendor_holidays FOR ALL
USING (
    vendor_id IN (
        SELECT id FROM vendor_profiles
        WHERE user_id = auth.uid()::text
    )
)
WITH CHECK (
    vendor_id IN (
        SELECT id FROM vendor_profiles
        WHERE user_id = auth.uid()::text
    )
);


-- ============================================================
-- DEVICE TOKENS
-- ============================================================

DROP POLICY IF EXISTS "Users manage own device tokens" ON device_tokens;

CREATE POLICY "Users manage own device tokens"
ON device_tokens FOR ALL
USING (auth.uid()::text = user_id)
WITH CHECK (auth.uid()::text = user_id);


-- ============================================================
-- USER WALLETS
-- ============================================================

DROP POLICY IF EXISTS "Users view own wallet" ON user_wallets;

CREATE POLICY "Users view own wallet"
ON user_wallets FOR SELECT
USING (auth.uid()::text = user_id);


-- ============================================================
-- WALLET TRANSACTIONS
-- ============================================================

DROP POLICY IF EXISTS "Users view own wallet transactions" ON wallet_transactions;

CREATE POLICY "Users view own wallet transactions"
ON wallet_transactions FOR SELECT
USING (
    wallet_id IN (
        SELECT id FROM user_wallets
        WHERE user_id = auth.uid()::text
    )
);


-- ============================================================
-- SUPABASE REALTIME PUBLICATION SETUP
-- Required for Flutter .stream() subscriptions (order tracker)
-- These tables will push row-level changes to subscribed clients.
-- RLS policies above control WHICH rows each client sees.
-- ============================================================

-- Enable Realtime on orders (order tracker — order_tracker_provider.dart)
ALTER PUBLICATION supabase_realtime ADD TABLE orders;

-- Enable Realtime on order_status_history (status timeline updates)
ALTER PUBLICATION supabase_realtime ADD TABLE order_status_history;

-- Enable Realtime on cart_sessions (cart expiry detection)
ALTER PUBLICATION supabase_realtime ADD TABLE cart_sessions;

-- NOTE: If any table is already in the publication, Postgres returns
-- "ERROR: relation already exists in publication" — safe to ignore.
-- Alternatively use:
--   SELECT schemaname, tablename FROM pg_publication_tables
--   WHERE pubname = 'supabase_realtime';
-- to check which tables are already added before running.


-- ============================================================
-- HOW TO APPLY
-- ============================================================
-- 1. Open your Supabase project → SQL Editor
-- 2. Paste this entire file and click RUN
-- 3. Verify in Authentication → Policies that all tables show policies
-- 4. Verify Realtime → Tables that orders/order_status_history appear
-- ============================================================
-- END OF MODULE 3/5/6 RLS POLICIES (v1.1)
-- ============================================================
