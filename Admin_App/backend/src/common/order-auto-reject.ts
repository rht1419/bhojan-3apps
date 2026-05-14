/**
 * Vendor auto-reject: single source of truth for Bull job id + delay.
 * Job id must stay in sync with vendor-orders.service (cancel on accept).
 */
export function autoRejectJobId(orderId: string): string {
  return `auto-reject:${orderId}`;
}

/** @deprecated Legacy id from order-dispatch — remove when cleaning old queues */
export function legacyAutoRejectJobId(orderId: string): string {
  return `auto-reject-${orderId}`;
}

/**
 * Minutes until a PLACED order is auto-rejected if the vendor does not accept.
 * Env: ORDER_AUTO_REJECT_MINUTES (default 30).
 */
export function orderAutoRejectDelayMs(): number {
  const raw = process.env.ORDER_AUTO_REJECT_MINUTES;
  const mins = raw !== undefined && raw !== '' ? Number(raw) : 30;
  const safe = Number.isFinite(mins) && mins > 0 && mins <= 24 * 60 ? mins : 30;
  return safe * 60 * 1000;
}

export function orderAutoRejectMinutes(): number {
  return Math.round(orderAutoRejectDelayMs() / 60_000);
}
