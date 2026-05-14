import type { Logger } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';

/** Lines ready for OrdersService.createOrder + enriched snapshot JSON. */
export type ResolvedRecurringLine = {
  item_id: string;
  name: string;
  variant_id?: string;
  quantity: number;
  unit_price: number;
  subtotal: number;
  addons?: unknown;
};

/**
 * Normalises recurring cart_snapshot rows into priced order lines.
 * Accepts setup payloads `{ menu_item_id, quantity, variant_id?, addon_ids? }`
 * and legacy rows that already include `item_id` + `unit_price` + `subtotal`.
 */
export async function resolveRecurringSnapshotLines(
  prisma: PrismaService,
  vendorId: string,
  rawList: unknown[],
  logger?: Pick<Logger, 'warn'>,
): Promise<ResolvedRecurringLine[]> {
  const resolved: ResolvedRecurringLine[] = [];
  const needsDb: Array<{ itemId: string; quantity: number; variantId?: string; addonIds: string[] }> = [];

  for (const raw of rawList) {
    if (!raw || typeof raw !== 'object') continue;
    const r = raw as Record<string, unknown>;
    const qtyRaw = r.quantity;
    const qty = typeof qtyRaw === 'number' ? qtyRaw : Number(qtyRaw);
    if (!Number.isFinite(qty) || qty < 1) continue;

    const itemId =
      typeof r.item_id === 'string'
        ? r.item_id
        : typeof r.menu_item_id === 'string'
          ? r.menu_item_id
          : null;
    if (!itemId) continue;

    const up = r.unit_price;
    const st = r.subtotal;
    const hasPrices =
      (typeof up === 'number' || (typeof up === 'string' && up !== '' && !Number.isNaN(Number(up)))) &&
      (typeof st === 'number' || (typeof st === 'string' && st !== '' && !Number.isNaN(Number(st))));

    const existingName =
      typeof r.name === 'string' && r.name.trim().length > 0
        ? r.name.trim()
        : typeof r.menu_item_name === 'string' && r.menu_item_name.trim().length > 0
          ? r.menu_item_name.trim()
          : '';

    if (hasPrices) {
      const unit_price = Number(up);
      const subtotal = Number(st);
      resolved.push({
        item_id: itemId,
        name: existingName || itemId,
        variant_id: typeof r.variant_id === 'string' ? r.variant_id : undefined,
        quantity: Math.floor(qty),
        unit_price,
        subtotal,
        addons: r.addons,
      });
      continue;
    }

    const addonIds = Array.isArray(r.addon_ids)
      ? r.addon_ids.filter((x): x is string => typeof x === 'string')
      : [];
    needsDb.push({
      itemId,
      quantity: Math.floor(qty),
      variantId: typeof r.variant_id === 'string' ? r.variant_id : undefined,
      addonIds,
    });
  }

  if (needsDb.length === 0) {
    return resolved;
  }

  const ids = [...new Set(needsDb.map((x) => x.itemId))];
  const menuItems = await prisma.menuItem.findMany({
    where: { id: { in: ids }, vendor_id: vendorId },
    select: {
      id: true,
      name: true,
      base_price: true,
      variants: { where: { is_active: true }, select: { id: true, price_delta: true } },
    },
  });
  const byId = new Map(menuItems.map((m) => [m.id, m]));

  const allAddonIds = [...new Set(needsDb.flatMap((x) => x.addonIds))];
  const addonPriceById = new Map<string, number>();
  if (allAddonIds.length > 0) {
    const addons = await prisma.itemAddon.findMany({
      where: {
        id: { in: allAddonIds },
        item_id: { in: ids },
        is_active: true,
      },
      select: { id: true, price: true },
    });
    for (const a of addons) addonPriceById.set(a.id, Number(a.price));
  }

  for (const row of needsDb) {
    const mi = byId.get(row.itemId);
    if (!mi) {
      logger?.warn(`Recurring snapshot: menu item ${row.itemId} missing or wrong vendor ${vendorId}`);
      continue;
    }
    let unit = Number(mi.base_price);
    if (row.variantId) {
      const v = mi.variants.find((x) => x.id === row.variantId);
      if (v) unit += Number(v.price_delta);
      else logger?.warn(`Recurring snapshot: variant ${row.variantId} not on item ${row.itemId}; base only`);
    }
    let addonsPerUnit = 0;
    for (const aid of row.addonIds) addonsPerUnit += addonPriceById.get(aid) ?? 0;
    unit += addonsPerUnit;
    const unitRounded = Math.round(unit * 100) / 100;
    const subtotal = Math.round(unitRounded * row.quantity * 100) / 100;
    resolved.push({
      item_id: row.itemId,
      name: mi.name,
      variant_id: row.variantId,
      quantity: row.quantity,
      unit_price: unitRounded,
      subtotal,
      addons: row.addonIds.length ? { addon_ids: row.addonIds } : undefined,
    });
  }

  return resolved;
}

export function toCreateOrderLines(lines: ResolvedRecurringLine[]): Array<{
  item_id: string;
  variant_id?: string;
  quantity: number;
  unit_price: number;
  subtotal: number;
  addons?: unknown;
}> {
  return lines.map(({ item_id, variant_id, quantity, unit_price, subtotal, addons }) => ({
    item_id,
    variant_id,
    quantity,
    unit_price,
    subtotal,
    addons,
  }));
}

/** Persisted snapshot shape (consumer app + processor). */
export function toPersistedSnapshotItems(lines: ResolvedRecurringLine[]): Record<string, unknown>[] {
  return lines.map((l) => ({
    menu_item_id: l.item_id,
    item_id: l.item_id,
    name: l.name,
    quantity: l.quantity,
    variant_id: l.variant_id,
    unit_price: l.unit_price,
    subtotal: l.subtotal,
    ...(l.addons != null ? { addons: l.addons } : {}),
  }));
}
