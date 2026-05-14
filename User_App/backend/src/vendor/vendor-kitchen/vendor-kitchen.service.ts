import { ForbiddenException, Injectable } from '@nestjs/common';
import { randomUUID } from 'crypto';
import { PrismaService } from '../../prisma/prisma.service.js';

/**
 * EP-133 – GET /vendor/kitchen/display-token
 *
 * Returns (or generates) the read-only KDS display token for the authenticated
 * vendor.  The token is stored in `vendor_settings.display_mode_token`.
 *
 * Security: vendor-scoped — the calling user must own a VendorProfile.
 */
@Injectable()
export class VendorKitchenService {
  constructor(private readonly prisma: PrismaService) {}

  // ──────────────────────────────────────────────────────────────────────────
  // Internal helpers
  // ──────────────────────────────────────────────────────────────────────────

  private async getVendorProfile(userId: string) {
    const profile = await this.prisma.vendorProfile.findUnique({
      where: { user_id: userId },
    });
    if (!profile) {
      throw new ForbiddenException('VENDOR_PROFILE_NOT_FOUND');
    }
    return profile;
  }

  // ──────────────────────────────────────────────────────────────────────────
  // EP-133  GET /vendor/kitchen/display-token
  // ──────────────────────────────────────────────────────────────────────────

  /**
   * Returns the existing KDS display token, or generates a new UUID and
   * persists it if `VendorSettings.display_mode_token` is null/absent.
   *
   * Response shape (per contract):
   *   { display_token: string, kds_url: string }
   */
  async getDisplayToken(userId: string): Promise<{ display_token: string; kds_url: string }> {
    const vendor = await this.getVendorProfile(userId);

    // Fetch existing settings row
    let settings = await this.prisma.vendorSettings.findUnique({
      where: { vendor_id: vendor.id },
      select: { display_mode_token: true },
    });

    let token = settings?.display_mode_token ?? null;

    if (!token) {
      // Generate and persist a fresh UUID token
      token = randomUUID();

      settings = await this.prisma.vendorSettings.upsert({
        where: { vendor_id: vendor.id },
        update: { display_mode_token: token },
        create: {
          vendor_id: vendor.id,
          display_mode_token: token,
        },
        select: { display_mode_token: true },
      });
    }

    return {
      display_token: token,
      kds_url: `/vendor/kitchen/kds?token=${token}`,
    };
  }
}
