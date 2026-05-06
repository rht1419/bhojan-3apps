import { Test, TestingModule } from '@nestjs/testing';
import { ForbiddenException } from '@nestjs/common';
import * as crypto from 'crypto';
import { VendorKitchenService } from './vendor-kitchen.service.js';
import { PrismaService } from '../../prisma/prisma.service.js';

// Mock the crypto module so we can spy on randomUUID
jest.mock('crypto', () => ({
  ...jest.requireActual('crypto'),
  randomUUID: jest.fn(),
}));

const mockVendorProfile = { id: 'vendor-uuid-001' };
const existingToken = '11111111-1111-1111-1111-111111111111';

const mockPrisma = {
  vendorProfile: {
    findUnique: jest.fn(),
  },
  vendorSettings: {
    findUnique: jest.fn(),
    upsert: jest.fn(),
  },
};

// ---------------------------------------------------------------------------
// Suite
// ---------------------------------------------------------------------------

describe('VendorKitchenService – EP-133', () => {
  let service: VendorKitchenService;

  beforeEach(async () => {
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        VendorKitchenService,
        { provide: PrismaService, useValue: mockPrisma },
      ],
    }).compile();

    service = module.get<VendorKitchenService>(VendorKitchenService);
  });

  afterEach(() => jest.clearAllMocks());

  // ── 1. Returns existing token ──────────────────────────────────────────
  it('returns the existing display_mode_token when already set', async () => {
    mockPrisma.vendorProfile.findUnique.mockResolvedValue(mockVendorProfile);
    mockPrisma.vendorSettings.findUnique.mockResolvedValue({
      display_mode_token: existingToken,
    });

    const result = await service.getDisplayToken('user-uuid-001');

    expect(result).toEqual({
      display_token: existingToken,
      kds_url: `/vendor/kitchen/kds?token=${existingToken}`,
    });

    // Should NOT call upsert when token already exists
    expect(mockPrisma.vendorSettings.upsert).not.toHaveBeenCalled();
  });

  // ── 2. Generates a new token when display_mode_token is null ───────────
  it('generates and persists a new UUID when display_mode_token is null', async () => {
    const generatedToken = '22222222-2222-2222-2222-222222222222';

    mockPrisma.vendorProfile.findUnique.mockResolvedValue(mockVendorProfile);
    mockPrisma.vendorSettings.findUnique.mockResolvedValue({
      display_mode_token: null,
    });
    mockPrisma.vendorSettings.upsert.mockResolvedValue({
      display_mode_token: generatedToken,
    });

    // Control randomUUID to return a deterministic value
    (crypto.randomUUID as jest.Mock).mockReturnValue(generatedToken);

    const result = await service.getDisplayToken('user-uuid-002');

    // The token returned must be the one we mocked
    expect(result.display_token).toBe(generatedToken);
    expect(result.kds_url).toBe(`/vendor/kitchen/kds?token=${generatedToken}`);

    // Must call upsert to persist the new token
    expect(mockPrisma.vendorSettings.upsert).toHaveBeenCalledWith(
      expect.objectContaining({
        where: { vendor_id: mockVendorProfile.id },
        update: expect.objectContaining({ display_mode_token: generatedToken }),
        create: expect.objectContaining({ vendor_id: mockVendorProfile.id, display_mode_token: generatedToken }),
      }),
    );
  });

  // ── 3. Generates a new token when VendorSettings row is absent ─────────
  it('generates and persists a new UUID when VendorSettings row does not exist', async () => {
    mockPrisma.vendorProfile.findUnique.mockResolvedValue(mockVendorProfile);
    mockPrisma.vendorSettings.findUnique.mockResolvedValue(null);
    mockPrisma.vendorSettings.upsert.mockResolvedValue({
      display_mode_token: existingToken,
    });

    const result = await service.getDisplayToken('user-uuid-003');

    expect(result.display_token).toEqual(expect.any(String));
    expect(mockPrisma.vendorSettings.upsert).toHaveBeenCalled();
  });

  // ── 4. Throws ForbiddenException when vendor profile missing ───────────
  it('throws ForbiddenException when no VendorProfile exists for the user', async () => {
    mockPrisma.vendorProfile.findUnique.mockResolvedValue(null);

    await expect(service.getDisplayToken('non-vendor-user')).rejects.toThrow(ForbiddenException);

    // Must not proceed to settings lookup
    expect(mockPrisma.vendorSettings.findUnique).not.toHaveBeenCalled();
    expect(mockPrisma.vendorSettings.upsert).not.toHaveBeenCalled();
  });

  // ── 5. KDS URL format ─────────────────────────────────────────────────
  it('kds_url has the correct path format', async () => {
    mockPrisma.vendorProfile.findUnique.mockResolvedValue(mockVendorProfile);
    mockPrisma.vendorSettings.findUnique.mockResolvedValue({
      display_mode_token: existingToken,
    });

    const { kds_url } = await service.getDisplayToken('user-uuid-004');

    expect(kds_url).toBe(`/vendor/kitchen/kds?token=${existingToken}`);
  });
});
