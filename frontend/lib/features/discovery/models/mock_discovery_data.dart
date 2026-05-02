import 'tenant_site_model.dart';
import 'vendor_card_model.dart';
import 'promotion_model.dart';
import 'vendor_menu_model.dart';

/// Mock data for discovery features during development.
class MockDiscoveryData {
  static final List<TenantSiteModel> sites = [
    TenantSiteModel(
      id: 'site-001',
      tenantId: 'tenant-001',
      name: 'Capgemini B2',
      city: 'Mumbai',
      building: 'B2',
      floor: null,
      displayOrder: 1,
      vendorCount: 2,
    ),
    TenantSiteModel(
      id: 'site-002',
      tenantId: 'tenant-001',
      name: 'Capgemini B6 - 1st Floor',
      city: 'Mumbai',
      building: 'B6',
      floor: '1st Floor',
      displayOrder: 2,
      vendorCount: 3,
    ),
    TenantSiteModel(
      id: 'site-003',
      tenantId: 'tenant-001',
      name: 'Capgemini B6 - 2nd Floor',
      city: 'Mumbai',
      building: 'B6',
      floor: '2nd Floor',
      displayOrder: 3,
      vendorCount: 2,
    ),
    TenantSiteModel(
      id: 'site-004',
      tenantId: 'tenant-001',
      name: 'Capgemini Vikroli M4',
      city: 'Mumbai',
      building: 'M4',
      floor: null,
      displayOrder: 4,
      vendorCount: 1,
    ),
    TenantSiteModel(
      id: 'site-005',
      tenantId: 'tenant-001',
      name: 'Capgemini Pune SEZ',
      city: 'Pune',
      building: 'SEZ',
      floor: null,
      displayOrder: 5,
      vendorCount: 4,
    ),
  ];

  static final List<VendorCardModel> vendors = [
    VendorCardModel(
      vendorProfileId: 'v-001',
      businessName: 'Meet By Sodexo',
      cuisine: 'Multi-Cuisine',
      logoUrl: null,
      bannerUrl: 'assets/images/vendors/vendor_food_1.png',
      avgRating: 4.8,
      ratingCount: 120,
      isOpen: true,
      estimatedWaitMins: 6,
      isFeatured: false,
      isFavourited: false,
      subsidyBadge: SubsidyBadge(
          applicable: true, subsidyPerMeal: 50.0, label: '₹50 subsidy'),
    ),
    VendorCardModel(
      vendorProfileId: 'v-002',
      businessName: 'Street (1st Floor)',
      cuisine: 'South Indian',
      logoUrl: null,
      bannerUrl: 'assets/images/vendors/vendor_food_2.png',
      avgRating: 4.4,
      ratingCount: 87,
      isOpen: true,
      estimatedWaitMins: 10,
      isFeatured: false,
      isFavourited: true,
      subsidyBadge: SubsidyBadge(
          applicable: true, subsidyPerMeal: 40.0, label: '₹40 subsidy'),
    ),
    VendorCardModel(
      vendorProfileId: 'v-003',
      businessName: 'Grab & Go',
      cuisine: 'Snacks & Beverages',
      logoUrl: null,
      bannerUrl: 'assets/images/vendors/vendor_food_3.png',
      avgRating: 4.5,
      ratingCount: 203,
      isOpen: false,
      estimatedWaitMins: 1,
      isFeatured: true,
      isFavourited: false,
      subsidyBadge: null,
    ),
  ];

  static final List<PromotionModel> promotions = [
    PromotionModel(
      id: 'promo-001',
      title: 'Daily Special',
      imageUrl: 'assets/images/promo_banner.png',
      ctaText: 'Fuel Your Productivity with 20% Off Lean Salads',
      targetType: 'vendor',
      targetId: 'v-001',
    ),
    PromotionModel(
      id: 'promo-002',
      title: 'Weekend Combo',
      imageUrl: 'assets/images/promo_banner.png',
      ctaText: 'Try our new South Indian Combo at Street',
      targetType: 'vendor',
      targetId: 'v-002',
    ),
  ];

  // ── Menu Data ─────────────────────────────────────────────────────

  static VendorMenuModel getMenuForVendor(String vendorId) {
    return _vendorMenus[vendorId] ?? _defaultMenu(vendorId);
  }

  static final Map<String, VendorMenuModel> _vendorMenus = {
    'v-001': VendorMenuModel(
      vendorId: 'v-001',
      businessName: 'Meet By Sodexo',
      bannerUrl: 'assets/images/vendors/vendor_food_1.png',
      logoUrl: null,
      cuisine: 'Multi-Cuisine',
      avgRating: 4.8,
      ratingCount: 120,
      isOpen: true,
      closingTime: '3:00 PM',
      subsidyPerMeal: 50.0,
      categories: [
        MenuCategoryModel(
          id: 'cat-s1',
          name: 'Starters',
          displayOrder: 1,
          items: [
            MenuItemModel(
              id: 'item-001',
              name: 'Quinoa Power Bowl',
              description:
                  'Toasted quinoa with seasonal vegetables, avocado, and tahini dressing',
              basePrice: 14.50,
              foodType: 'VEGAN',
              imageUrl: 'assets/images/menu/item_1.png',
              isAvailable: true,
              attributes: ItemAttributes(
                  caloriesKcal: 520, proteinG: 25, isHealthy: true),
              variants: [
                ItemVariantModel(
                    id: 'var-01', name: 'Regular', priceAdjustment: 0),
                ItemVariantModel(
                    id: 'var-02', name: 'Large', priceAdjustment: 4.0),
              ],
            ),
            MenuItemModel(
              id: 'item-002', name: 'Artisan Salmon Toast',
              description:
                  'Smoked salmon on sourdough with capers and cream cheese',
              basePrice: 16.00, foodType: 'NON_VEG',
              imageUrl: null,
              isAvailable: false, // Out of stock
              attributes: ItemAttributes(caloriesKcal: 380),
            ),
            MenuItemModel(
              id: 'item-003',
              name: 'Fire-Roasted Tomato Soup',
              description:
                  'Slow simmered with basil and served with artisan bread',
              basePrice: 9.00,
              foodType: 'VEG',
              imageUrl: 'assets/images/menu/item_2.png',
              isAvailable: true,
              attributes: ItemAttributes(caloriesKcal: 210, isHealthy: true),
            ),
            MenuItemModel(
              id: 'item-004',
              name: 'Modern Caesar Salad',
              description:
                  'Crispy kale, chickpeas, roasted seeds and parmesan shavings',
              basePrice: 12.50,
              foodType: 'VEG',
              imageUrl: 'assets/images/menu/item_3.png',
              isAvailable: true,
              attributes: ItemAttributes(caloriesKcal: 450, proteinG: 12),
            ),
          ],
        ),
        MenuCategoryModel(
          id: 'cat-m1',
          name: 'Mains',
          displayOrder: 2,
          items: [
            MenuItemModel(
              id: 'item-005',
              name: 'Paneer Tikka Platter',
              description:
                  'Marinated cottage cheese grilled with bell peppers and served with mint chutney',
              basePrice: 15.00,
              foodType: 'VEG',
              imageUrl: 'assets/images/menu/item_4.png',
              isAvailable: true,
              attributes: ItemAttributes(
                  caloriesKcal: 580, proteinG: 28, spiceLevel: 2),
              variants: [
                ItemVariantModel(
                    id: 'var-03', name: 'Half', priceAdjustment: -3.0),
                ItemVariantModel(
                    id: 'var-04', name: 'Full', priceAdjustment: 0),
              ],
            ),
            MenuItemModel(
              id: 'item-006',
              name: 'Dal Makhani',
              description: 'Slow-cooked black lentils in a creamy tomato gravy',
              basePrice: 11.00,
              foodType: 'VEG',
              imageUrl: null,
              isAvailable: true,
              attributes: ItemAttributes(
                  caloriesKcal: 420, proteinG: 18, spiceLevel: 1),
            ),
            MenuItemModel(
              id: 'item-007',
              name: 'Chicken Biryani',
              description:
                  'Fragrant basmati rice layered with spiced chicken and saffron',
              basePrice: 18.00,
              foodType: 'NON_VEG',
              imageUrl: null,
              isAvailable: true,
              attributes: ItemAttributes(
                  caloriesKcal: 680, proteinG: 35, spiceLevel: 2),
            ),
          ],
        ),
        MenuCategoryModel(
          id: 'cat-b1',
          name: 'Beverages',
          displayOrder: 3,
          items: [
            MenuItemModel(
              id: 'item-008',
              name: 'Cold Brew Coffee',
              description: 'Smooth, naturally sweet cold brew served over ice',
              basePrice: 5.50,
              foodType: 'VEG',
              imageUrl: null,
              isAvailable: true,
              attributes: ItemAttributes(caloriesKcal: 15),
            ),
            MenuItemModel(
              id: 'item-009',
              name: 'Fresh Mango Lassi',
              description:
                  'Creamy yogurt blend with Alphonso mango and cardamom',
              basePrice: 6.00,
              foodType: 'VEG',
              imageUrl: null,
              isAvailable: true,
              attributes: ItemAttributes(caloriesKcal: 220),
            ),
            MenuItemModel(
              id: 'item-010',
              name: 'Green Detox Smoothie',
              description: 'Spinach, banana, and ginger with coconut water',
              basePrice: 7.50,
              foodType: 'VEGAN',
              imageUrl: null,
              isAvailable: true,
              attributes: ItemAttributes(caloriesKcal: 180, isHealthy: true),
            ),
          ],
        ),
      ],
    ),
  };

  static VendorMenuModel _defaultMenu(String vendorId) {
    final vendor = vendors.firstWhere(
      (v) => v.vendorProfileId == vendorId,
      orElse: () => vendors.first,
    );
    return VendorMenuModel(
      vendorId: vendor.vendorProfileId,
      businessName: vendor.businessName,
      bannerUrl: vendor.bannerUrl,
      logoUrl: vendor.logoUrl,
      cuisine: vendor.cuisine,
      avgRating: vendor.avgRating,
      ratingCount: vendor.ratingCount,
      isOpen: vendor.isOpen,
      closingTime: '3:00 PM',
      subsidyPerMeal: vendor.subsidyBadge?.subsidyPerMeal,
      categories: [
        MenuCategoryModel(
          id: 'cat-def',
          name: 'Menu',
          displayOrder: 1,
          items: [
            MenuItemModel(
              id: 'def-001',
              name: 'Today\'s Special',
              description: 'Chef\'s special selection for today',
              basePrice: 12.00,
              foodType: 'VEG',
              isAvailable: true,
              attributes: ItemAttributes(caloriesKcal: 400),
            ),
            MenuItemModel(
              id: 'def-002',
              name: 'Combo Meal',
              description: 'Rice, dal, sabzi, and roti with a dessert',
              basePrice: 10.00,
              foodType: 'VEG',
              isAvailable: true,
              attributes: ItemAttributes(caloriesKcal: 550, proteinG: 20),
            ),
          ],
        ),
      ],
    );
  }
}
