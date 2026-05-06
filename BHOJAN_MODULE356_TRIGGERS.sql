-- ============================================================
-- BHOJAN MODULE 3/5/6 — DATABASE TRIGGERS (v1.1)
-- Schema: Cart · Orders · Notifications · Recurring Orders
-- Execute in: Supabase SQL Editor — paste entire file at once
-- Prerequisite: Module 1 + Module 2 triggers already applied
-- ============================================================
--
-- TRIGGER SUMMARY
-- ┌─────┬──────────────────────────────────────┬──────────────────────┐
-- │  #  │ Name                                 │ Table                │
-- ├─────┼──────────────────────────────────────┼──────────────────────┤
-- │  1  │ trigger_cart_item_subtotal            │ cart_items           │
-- │  2  │ trigger_order_item_subtotal           │ order_items          │
-- │  3  │ trigger_validate_order_transition     │ orders               │
-- │  4  │ trigger_insert_order_history          │ orders               │
-- │  5  │ trigger_expire_empty_cart             │ cart_items           │
-- │  6  │ trigger_update_vendor_rating          │ vendor_ratings       │
-- │  7  │ trigger_notification_read_time        │ notification_logs    │
-- └─────┴──────────────────────────────────────┴──────────────────────┘
--
-- v1.1 fixes vs v1.0:
--   - trigger_update_vendor_rating: handle DELETE (NEW is null on DELETE,
--     must use OLD.vendor_id and RETURN OLD instead of RETURN NEW)
-- ============================================================


-- ============================================================
-- TRIGGER 1: Auto Calculate Cart Item Subtotal
-- ============================================================

CREATE OR REPLACE FUNCTION fn_cart_item_subtotal()
RETURNS TRIGGER AS $$
BEGIN
    NEW.subtotal := NEW.quantity * NEW.unit_price;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_cart_item_subtotal ON cart_items;

CREATE TRIGGER trigger_cart_item_subtotal
BEFORE INSERT OR UPDATE
ON cart_items
FOR EACH ROW
EXECUTE FUNCTION fn_cart_item_subtotal();


-- ============================================================
-- TRIGGER 2: Auto Calculate Order Item Subtotal
-- ============================================================

CREATE OR REPLACE FUNCTION fn_order_item_subtotal()
RETURNS TRIGGER AS $$
BEGIN
    NEW.subtotal := NEW.quantity * NEW.unit_price;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_order_item_subtotal ON order_items;

CREATE TRIGGER trigger_order_item_subtotal
BEFORE INSERT OR UPDATE
ON order_items
FOR EACH ROW
EXECUTE FUNCTION fn_order_item_subtotal();


-- ============================================================
-- TRIGGER 3: Validate Order Status Transition
-- ============================================================

CREATE OR REPLACE FUNCTION fn_validate_order_transition()
RETURNS TRIGGER AS $$
BEGIN

    -- No-op if status hasn't changed
    IF OLD.status = NEW.status THEN
        RETURN NEW;
    END IF;

    -- PLACED → can move to ACCEPTED, REJECTED, CANCELLED
    IF OLD.status = 'PLACED'
       AND NEW.status IN ('ACCEPTED', 'REJECTED', 'CANCELLED') THEN
        RETURN NEW;
    END IF;

    -- ACCEPTED → can move to PREPARING, READY, COMPLETED, CANCELLED
    IF OLD.status = 'ACCEPTED'
       AND NEW.status IN ('PREPARING', 'READY', 'COMPLETED', 'CANCELLED') THEN
        RETURN NEW;
    END IF;

    -- PREPARING → can only move to READY
    IF OLD.status = 'PREPARING'
       AND NEW.status = 'READY' THEN
        RETURN NEW;
    END IF;

    -- READY → can only move to COMPLETED
    IF OLD.status = 'READY'
       AND NEW.status = 'COMPLETED' THEN
        RETURN NEW;
    END IF;

    RAISE EXCEPTION
        'Invalid order status transition: % → %',
        OLD.status,
        NEW.status;

END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_validate_order_transition ON orders;

CREATE TRIGGER trigger_validate_order_transition
BEFORE UPDATE OF status
ON orders
FOR EACH ROW
EXECUTE FUNCTION fn_validate_order_transition();


-- ============================================================
-- TRIGGER 4: Auto Insert Order Status History
-- ============================================================

CREATE OR REPLACE FUNCTION fn_insert_order_history()
RETURNS TRIGGER AS $$
BEGIN

    IF OLD.status IS DISTINCT FROM NEW.status THEN

        INSERT INTO order_status_history (
            id,
            order_id,
            from_status,
            to_status,
            changed_at
        )
        VALUES (
            gen_random_uuid(),
            NEW.id,
            OLD.status,
            NEW.status,
            NOW()
        );

    END IF;

    RETURN NEW;

END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_insert_order_history ON orders;

CREATE TRIGGER trigger_insert_order_history
AFTER UPDATE OF status
ON orders
FOR EACH ROW
EXECUTE FUNCTION fn_insert_order_history();


-- ============================================================
-- TRIGGER 5: Auto Expire Empty Cart
-- When the last item is removed from a cart, mark it EXPIRED
-- ============================================================

CREATE OR REPLACE FUNCTION fn_expire_empty_cart()
RETURNS TRIGGER AS $$
BEGIN

    IF NOT EXISTS (
        SELECT 1 FROM cart_items
        WHERE cart_id = OLD.cart_id
    ) THEN

        UPDATE cart_sessions
        SET status = 'EXPIRED'
        WHERE id = OLD.cart_id
          AND status = 'ACTIVE';

    END IF;

    RETURN OLD;

END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_expire_empty_cart ON cart_items;

CREATE TRIGGER trigger_expire_empty_cart
AFTER DELETE
ON cart_items
FOR EACH ROW
EXECUTE FUNCTION fn_expire_empty_cart();


-- ============================================================
-- TRIGGER 6: Auto Update Vendor Rating Cache
-- FIX v1.1: handle DELETE — NEW is NULL on delete, use OLD.vendor_id
-- ============================================================

CREATE OR REPLACE FUNCTION fn_update_vendor_rating()
RETURNS TRIGGER AS $$
DECLARE
    v_vendor_id TEXT;
BEGIN

    -- On DELETE, NEW is null — use OLD; on INSERT/UPDATE use NEW
    IF TG_OP = 'DELETE' THEN
        v_vendor_id := OLD.vendor_id;
    ELSE
        v_vendor_id := NEW.vendor_id;
    END IF;

    UPDATE vendor_profiles
    SET
        avg_rating   = COALESCE(
            (SELECT ROUND(AVG(rating)::numeric, 2)
             FROM vendor_ratings
             WHERE vendor_id = v_vendor_id),
            0
        ),
        rating_count = (
            SELECT COUNT(*)
            FROM vendor_ratings
            WHERE vendor_id = v_vendor_id
        )
    WHERE id = v_vendor_id;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    ELSE
        RETURN NEW;
    END IF;

END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_update_vendor_rating ON vendor_ratings;

CREATE TRIGGER trigger_update_vendor_rating
AFTER INSERT OR UPDATE OR DELETE
ON vendor_ratings
FOR EACH ROW
EXECUTE FUNCTION fn_update_vendor_rating();


-- ============================================================
-- TRIGGER 7: Auto Timestamp Notification Read
-- Sets read_at when is_read flips from false → true
-- ============================================================

CREATE OR REPLACE FUNCTION fn_notification_read_time()
RETURNS TRIGGER AS $$
BEGIN

    IF NEW.is_read = true
       AND COALESCE(OLD.is_read, false) = false THEN
        NEW.read_at := NOW();
    END IF;

    RETURN NEW;

END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_notification_read_time ON notification_logs;

CREATE TRIGGER trigger_notification_read_time
BEFORE UPDATE
ON notification_logs
FOR EACH ROW
EXECUTE FUNCTION fn_notification_read_time();


-- ============================================================
-- CHECK CONSTRAINTS
-- ============================================================

ALTER TABLE cart_items
    DROP CONSTRAINT IF EXISTS chk_cart_item_qty;
ALTER TABLE cart_items
    ADD CONSTRAINT chk_cart_item_qty CHECK (quantity >= 1);

ALTER TABLE order_items
    DROP CONSTRAINT IF EXISTS chk_order_item_qty;
ALTER TABLE order_items
    ADD CONSTRAINT chk_order_item_qty CHECK (quantity >= 1);

ALTER TABLE vendor_ratings
    DROP CONSTRAINT IF EXISTS chk_vendor_rating;
ALTER TABLE vendor_ratings
    ADD CONSTRAINT chk_vendor_rating CHECK (rating BETWEEN 1 AND 5);

ALTER TABLE vendor_notification_prefs
    DROP CONSTRAINT IF EXISTS chk_volume_level;
ALTER TABLE vendor_notification_prefs
    ADD CONSTRAINT chk_volume_level CHECK (volume_level BETWEEN 0 AND 100);


-- ============================================================
-- UNIQUE INDEXES (not expressible in Prisma schema)
-- ============================================================

-- Enforces only one ACTIVE cart per user per vendor at a time
DROP INDEX IF EXISTS uq_active_cart_per_vendor;
CREATE UNIQUE INDEX uq_active_cart_per_vendor
    ON cart_sessions(user_id, vendor_id)
    WHERE status = 'ACTIVE';


-- ============================================================
-- PARTIAL PERFORMANCE INDEX (not expressible in Prisma)
-- Note: Prisma already creates standard indexes via @@index().
-- This partial index is additive — it covers the hot path
-- (background job polling for due recurring orders).
-- ============================================================

CREATE INDEX IF NOT EXISTS idx_recurring_next_order_active
    ON recurring_orders(next_order_at)
    WHERE is_active = true;


-- ============================================================
-- END OF MODULE 3/5/6 TRIGGERS (v1.1)
-- ============================================================
