# Bhojan — Frontend UI Specification
## Module 2: Discovery (DISC)
### Three Apps: User App · Vendor App · Admin App

> **Purpose:** This document tells the frontend team exactly what each screen must contain,
> which API it calls, what validations to apply, and how to navigate between screens.
> All screen IDs continue from Module 1 (U-18+, V-06+, A-13+).
>
> **Architecture:** All screens follow **Strategy 3 — Interface / Repository Pattern**.
> Each feature has a `MockService` (Phase 1) and `RealService` (Phase 2).
> Switching is controlled by a single compile-time flag: `--dart-define=USE_MOCK=false`

---

## Screen Count Summary

| App        | New Screens (Module 2) | Priority Screens (P0) |
|------------|------------------------|----------------------|
| User App   | 10 (U-18 → U-27)       | 6                    |
| Vendor App | 5  (V-06 → V-10)       | 4                    |
| Admin App  | 8  (A-13 → A-20)       | 5                    |
| **Total**  | **23**                 | **15**               |

> Module 1 total: 37 screens · Module 2 adds 23 → **Grand total: 60 screens**

---

## Global Rules — Module 2 Additions

> All Module 1 global rules still apply (auth headers, token refresh, OTP input, phone format, error codes).
> The following are **new rules added for Module 2**.

### Strategy 3 — Interface / Repository Pattern

Every feature service must have this structure:

```dart
// 1. Interface (abstract) — defines the contract
abstract class IDiscoveryService {
  Future<List<VendorModel>> getVendors({required String siteId, String? foodType, bool? isOpen});
  Future<List<TenantSiteModel>> getSites({required String tenantId});
  // ... all methods
}

// 2. Mock implementation — used in Phase 1 (no backend needed)
class MockDiscoveryService implements IDiscoveryService {
  Future<List<VendorModel>> getVendors({required String siteId, String? foodType, bool? isOpen}) async {
    await Future.delayed(Duration(milliseconds: 400)); // simulate network
    return MockDiscoveryData.vendors;
  }
}

// 3. Real implementation — used in Phase 2 (wires to backend)
class DiscoveryService implements IDiscoveryService {
  final Dio dio;
  Future<List<VendorModel>> getVendors({required String siteId, String? foodType, bool? isOpen}) async {
    final res = await dio.get('/tenants/.../sites/$siteId/vendors');
    return (res.data['data']['vendors'] as List).map((v) => VendorModel.fromJson(v)).toList();
  }
}

// 4. DI provider — ONE place to toggle mock vs real
final discoveryServiceProvider = Provider<IDiscoveryService>((ref) {
  const useMock = bool.fromEnvironment('USE_MOCK', defaultValue: true);
  return useMock ? MockDiscoveryService() : DiscoveryService(ref.read(dioProvider));
});
```

**Rules:**
- Screens NEVER call services directly — always through providers
- Mock data must use EXACT same field names as API response JSON
- Every provider returns `AsyncValue<T>` (handles loading / error / data)

---

### Mock Data Files Location

```
frontend/lib/features/
  discovery/mock/mock_discovery_data.dart
  menu/mock/mock_menu_data.dart
  ratings/mock/mock_ratings_data.dart
vendor_app/menu/mock/mock_vendor_menu_data.dart
admin_app/discovery/mock/mock_admin_discovery_data.dart
```

---

### Loading States (Skeleton UI)

All screens that fetch data must show skeleton loaders, NOT a spinner:

| Screen | Skeleton Shape |
|--------|---------------|
| Vendor List | 3 × rectangular cards (logo placeholder + 2 text lines) |
| Menu Screen | Category header + 4 × item rows |
| Search Results | 3 × item rows |
| Favourites | 3 × vendor cards |
| Promotions Carousel | Single wide rectangle banner |

Use `shimmer` package for skeleton animation.

---

### Real-time (Supabase Realtime)

Used for **menu item OOS (out-of-stock) updates** only in Module 2.

```dart
// Connect once when vendor menu screen opens
supabase.from('menu_items')
  .stream(primaryKey: ['id'])
  .eq('vendor_id', vendorId)
  .listen((data) {
    // update is_available state in provider
    ref.read(menuProvider.notifier).updateAvailability(data);
  });
```

**Screens that use Realtime:** U-20 (Vendor Menu Screen), V-06 (Vendor Menu Management)

---

### Optimistic UI (Favourites)

Favourites toggle must be **optimistic** — update UI instantly, revert on error:

```dart
// 1. Immediately flip the heart icon (don't wait for API)
state = state.copyWith(isFavourited: !current);
// 2. Call API
try {
  await service.toggleFavourite(vendorId);
} catch (e) {
  // 3. If API fails: revert
  state = state.copyWith(isFavourited: current);
  showErrorSnackbar("Failed to update favourite");
}
```

---

### New Error Codes (Module 2)

| Error Code | Message to Show User |
|-----------|---------------------|
| `TENANT_NOT_FOUND` | "Company not found. Please try again." |
| `SITE_NOT_FOUND` | "Location not found. Please select again." |
| `VENDOR_NOT_FOUND` | "Food counter not found." |
| `MENU_ITEM_NOT_FOUND` | "This item is no longer available." |
| `ALREADY_RATED` | "You have already rated this order." |
| `ORDER_NOT_ELIGIBLE` | "Only delivered orders can be rated." |
| `ALREADY_FAVOURITED` | Silent — just ensure heart is filled |
| `FAVOURITE_NOT_FOUND` | Silent — just ensure heart is empty |
| `SITE_NAME_DUPLICATE` | "A location with this name already exists." |

---

### Bottom Navigation Bar (User App — updated for Module 2)

The bottom nav bar gets new tabs in Module 2:

| Index | Icon | Label | Screen |
|-------|------|-------|--------|
| 0 | 🏠 Home | Home | U-19 Vendor List |
| 1 | 🔍 Search | Search | U-21 Search |
| 2 | ❤️ Favourites | Saved | U-24 Favourites |
| 3 | 📦 Orders | Orders | (Module 3) |
| 4 | 👤 Profile | Profile | U-12 Profile |

---

# ═══════════════════════════════════════
# PART 1 — USER APP (Module 2 · 10 Screens)
# ═══════════════════════════════════════

Screens U-18 through U-27. These extend Module 1's User App.

---

## U-18 · Location Selection Screen
**Priority:** P0 | **Auth Required:** Yes (GUEST or USER) | **API:** EP-96, EP-98

### Purpose
After login, if the user has no saved default location, they must pick:
1. **City** (e.g., "Mumbai") — derived from the sites list
2. **Cafeteria / Floor** (e.g., "Capgemini B6 - 1st Floor") — a `TenantSite` record

For **GUEST users**: they also see a Company picker (Step 0) since `tenant_id = null` in their JWT.
For **USER (employees)**: company is already known from JWT — only city + cafeteria picker shown.

This screen is **skipped** if `users.default_site_id` is already saved (auto-navigates to U-19).

### UI Elements

| Element | Detail |
|---------|--------|
| Screen title | "Select your city & cafeteria" |
| Illustration | House/location search illustration (centered, ~200×200) |
| City dropdown | Label: "City" · Shows distinct city values from sites list |
| Cafeteria dropdown | Label: "Cafeteria" · Filtered by selected city · Shows site names |
| Default checkbox | "Set this location as your default cafeteria." |
| "Proceed" button | Primary, full-width, disabled until both dropdowns selected |
| Loading state | Skeleton: two dropdown-shaped rectangles |

**For GUEST users only (shown ABOVE city dropdown):**

| Element | Detail |
|---------|--------|
| Company dropdown | Label: "Company" · Shows list of active tenants from EP-35 |

### Model

```dart
class TenantSiteModel {
  final String id;
  final String tenantId;
  final String name;        // "Capgemini B6 - 1st Floor"
  final String? city;       // "Mumbai"
  final String? building;   // "B6"
  final String? floor;      // "1st Floor"
  final int displayOrder;
  final int vendorCount;
}
```

### Mock Data

```dart
// mock_discovery_data.dart
static final List<TenantSiteModel> sites = [
  TenantSiteModel(id: 'site-001', tenantId: 'tenant-001', name: 'Capgemini B2', city: 'Mumbai', building: 'B2', floor: null, displayOrder: 1, vendorCount: 2),
  TenantSiteModel(id: 'site-002', tenantId: 'tenant-001', name: 'Capgemini B6 - 1st Floor', city: 'Mumbai', building: 'B6', floor: '1st Floor', displayOrder: 2, vendorCount: 3),
  TenantSiteModel(id: 'site-003', tenantId: 'tenant-001', name: 'Capgemini B6 - 2nd Floor', city: 'Mumbai', building: 'B6', floor: '2nd Floor', displayOrder: 3, vendorCount: 2),
  TenantSiteModel(id: 'site-004', tenantId: 'tenant-001', name: 'Capgemini Vikroli M4', city: 'Mumbai', building: 'M4', floor: null, displayOrder: 4, vendorCount: 1),
  TenantSiteModel(id: 'site-005', tenantId: 'tenant-001', name: 'Capgemini Pune SEZ', city: 'Pune', building: 'SEZ', floor: null, displayOrder: 5, vendorCount: 4),
];
```

### Provider

```dart
// sites_provider.dart
@riverpod
Future<List<TenantSiteModel>> tenantSites(TenantSitesRef ref, String tenantId) async {
  return await ref.read(discoveryServiceProvider).getSites(tenantId: tenantId);
}
```

### Dropdown Logic

```
Step 1 — Load all sites via EP-96 → GET /tenants/:tenantId/sites

Step 2 — Extract distinct cities:
  cities = sites.map((s) => s.city).whereNotNull().toSet().toList()
  → ["Mumbai", "Pune"]

Step 3 — When city selected, filter cafeterias:
  filteredSites = sites.where((s) => s.city == selectedCity).toList()
  → ["Capgemini B2", "Capgemini B6 - 1st Floor", ...]

Step 4 — User picks cafeteria
  → selectedSite stored in Riverpod state (LocationStateNotifier)
```

### State to Store in Riverpod After Selection

```dart
class LocationState {
  final String tenantId;
  final String tenantName;
  final String siteId;
  final String siteName;
  final String city;
}
// Persisted across sessions via flutter_secure_storage
```

### API Calls

| Trigger | Call |
|---------|------|
| Screen loads | `GET /tenants/:tenantId/sites` (EP-96) — populate dropdowns |
| (GUEST only) App first | `GET /tenants` (EP-35) — populate company dropdown |
| "Proceed" tapped | Store in Riverpod state → Navigate to U-19 |
| "Set as default" checked + Proceed | `PATCH /auth/profile/default-location` (EP-98) then navigate |

### Success → Navigate to U-19 Vendor List

### Navigation
- **User (employee):** Shown only on first login or when user taps location name in U-19 app bar
- **Guest:** Shown after every login until default is saved
- **Returning user with default:** Skip this screen entirely — auto-navigate to U-19

---

## U-19 · Vendor List / Home Screen (Discovery)
**Priority:** P0 | **Auth Required:** Yes | **API:** EP-97, EP-55

### Purpose
Main home screen after location selection. Shows all food counters (vendors) at the selected site/floor. This is what users see when they open the app — the equivalent of the Zomato/Swiggy home page but scoped to their company floor.

### UI Elements

#### App Bar
| Element | Detail |
|---------|--------|
| Location pill | 📍 "Capgemini B6..." ▼ · Tappable → navigate to U-18 to change |
| Search icon | Navigates to U-21 Search Screen |
| Occasion/Clock icon | (future Module 3) |

#### Promotions Carousel (DISC-11)
| Element | Detail |
|---------|--------|
| Banner strip | Horizontal auto-scrolling carousel · 16:6 aspect ratio |
| Each banner | Full-width image + optional CTA text overlay |
| Dot indicators | Shows current position |
| Auto-scroll | Every 4 seconds |
| Tap | Track click via EP-56, (future) navigate to target vendor/item |
| Loading | Single shimmer rectangle (banner shape) |
| Empty | Hide section entirely if no promotions |

#### Filter Chips Row
| Chip | Behaviour |
|------|-----------|
| "All" | Default · Shows all vendors |
| "Open Now" | Filter `is_open = true` |
| "Veg" | Filter `food_type = VEG` |
| "Non-Veg" | Filter `food_type = NON_VEG` |
| "Top Rated" | Sort `sort_by = rating` |

#### Recommended Items Row (DISC — optional)
| Element | Detail |
|---------|--------|
| Section header | "Recommended for you" |
| Horizontal scroll | Menu item cards: image + name + price + "+" add button |
| Source | Top items from all vendors at this site (by rating) |

#### "Explore Food Counters" Section
| Element | Detail |
|---------|--------|
| Section header | "Explore food counters" |
| Vendor cards | Vertical list of VendorCard widgets |

#### VendorCard Widget
| Element | Detail |
|---------|--------|
| Vendor image/banner | 16:9 thumbnail · show logo if no banner |
| Business name | Bold, 16sp |
| Cuisine type | Subtitle, 13sp, grey |
| Rating | ⭐ 4.8 · dot · "Pickup" · dot · "6 mins" |
| Open/Closed badge | Green "Open" or red "Closed" pill |
| Subsidy badge | "₹50 subsidy" green badge — shown only for USER role, NOT GUEST |
| Featured star | ⭐ shown if `is_featured = true` |
| Heart icon | Filled/empty based on favourites state · Tappable → toggle favourite |

### Models

```dart
class VendorCardModel {
  final String vendorProfileId;  // maps from API field: vendor_profile_id
  final String businessName;
  final String? cuisine;
  final String? logoUrl;
  final String? bannerUrl;
  final double avgRating;
  final int ratingCount;
  final bool isOpen;
  final int? estimatedWaitMins;
  final bool isFeatured;
  final bool isFavourited;       // from user_favourites
  final SubsidyBadge? subsidyBadge;  // null for GUEST
}

class SubsidyBadge {
  final bool applicable;
  final double subsidyPerMeal;   // maps from API field: subsidy_per_meal
  final String label;  // "₹50 subsidy"
}

class PromotionModel {
  final String id;
  final String title;
  final String imageUrl;
  final String? ctaText;
  final String? targetType;
  final String? targetId;
}
```

### Mock Data

```dart
static final List<VendorCardModel> vendors = [
  VendorCardModel(vendorProfileId: 'v-001', businessName: 'Meet By Sodexo', cuisine: 'Multi-Cuisine',
    logoUrl: null, bannerUrl: null, avgRating: 4.8, ratingCount: 120,
    isOpen: true, estimatedWaitMins: 6, isFeatured: false, isFavourited: false,
    subsidyBadge: SubsidyBadge(applicable: true, subsidyPerMeal: 50.0, label: '₹50 subsidy')),
  VendorCardModel(vendorProfileId: 'v-002', businessName: 'Street (1st Floor)', cuisine: 'South Indian',
    avgRating: 4.4, ratingCount: 87, isOpen: true, estimatedWaitMins: null,
    isFeatured: false, isFavourited: true, subsidyBadge: null),
  VendorCardModel(vendorProfileId: 'v-003', businessName: 'Grab & Go', cuisine: 'Snacks & Beverages',
    avgRating: 4.5, ratingCount: 203, isOpen: false, estimatedWaitMins: 1,
    isFeatured: true, isFavourited: false, subsidyBadge: null),
];
```

### API Calls

| Trigger | Call |
|---------|------|
| Screen loads | `GET /tenants/:id/sites/:siteId/vendors` (EP-97) |
| Filter chip tap | Re-call with query params (`food_type`, `is_open`, `sort_by`) |
| Promotions | `GET /discovery/promotions?tenant_id=X&site_id=Y` (EP-55) |
| Promotion tapped | `POST /discovery/promotions/:id/click` (EP-56) |
| Pull-to-refresh | Re-call EP-97 (invalidates Redis cache) |

### Navigation
- Tap VendorCard → **U-20 Vendor Menu Screen** (pass `vendor_id`)
- Tap location pill in app bar → **U-18 Location Selection**
- Tap search icon → **U-21 Search**
- Tap heart icon → Toggle favourite (optimistic, EP-58 / EP-60)
- Bottom nav: Search → U-21 · Favourites → U-24 · Profile → U-12

---

## U-20 · Vendor Menu Screen
**Priority:** P0 | **Auth Required:** Yes | **API:** EP-53, Supabase Realtime

### Purpose
Full menu of a selected food counter. Shows categories, items, prices, food type indicators, nutrition info. Items update in real-time if vendor marks them OOS.

### UI Elements

#### App Bar
| Element | Detail |
|---------|--------|
| Back button | ← |
| Vendor name | Bold |
| Heart icon | Favourite toggle (top right) |

#### Vendor Header Card
| Element | Detail |
|---------|--------|
| Banner image | Full-width, 16:6 ratio |
| Logo overlay | Circular logo at bottom-left of banner |
| Business name | 20sp bold |
| Cuisine + Rating | "North Indian · ⭐ 4.8 (120 reviews)" |
| Open/Closed status | Green "Open · Closes at 3 PM" or Red "Closed" |
| Subsidy badge | "₹50 company subsidy applicable" — USER role only |

#### Sticky Category Tab Bar
| Element | Detail |
|---------|--------|
| Horizontal tabs | Category names · Scrollable |
| Sticky behaviour | Sticks to top on scroll |
| Tap category | Smooth scroll to that section |

#### Menu Items List (per category)
| Element | Detail |
|---------|--------|
| Category header | Category name + item count |
| Item row | See below |

#### MenuItem Row
| Element | Detail |
|---------|--------|
| Food type dot | Green dot (Veg) · Red dot (Non-Veg) · Purple dot (Vegan) · Orange dot (Jain) |
| Item name | 15sp medium |
| Description | 12sp grey, max 2 lines |
| Price | "₹59" bold |
| Calories | "240 kcal" grey (if available in `attributes`) |
| Item image | 80×80 rounded thumbnail (right side) |
| "+" Add button | Circular, tappable — (Module 3: adds to cart) |
| OOS overlay | If `is_available = false` → grey overlay + "Out of Stock" text |
| Variants indicator | "Customisable ▼" shown if item has variants |

#### Real-time OOS Updates
```dart
// Subscribe when screen opens
supabase.from('menu_items')
  .stream(primaryKey: ['id'])
  .eq('vendor_id', vendorId)
  .listen((rows) {
    ref.read(menuProvider.notifier).patchAvailability(rows);
  });

// Unsubscribe when screen closes (dispose)
```

### Models

```dart
class VendorMenuModel {
  final String vendorId;
  final String businessName;
  final String? bannerUrl;
  final String? logoUrl;
  final double avgRating;
  final bool isOpen;
  final List<MenuCategoryModel> categories;
}

class MenuCategoryModel {
  final String id;
  final String name;
  final int displayOrder;
  final List<MenuItemModel> items;
}

class MenuItemModel {
  final String id;
  final String name;
  final String? description;
  final double basePrice;
  final String foodType;       // VEG | NON_VEG | VEGAN | JAIN
  final String? imageUrl;
  final bool isAvailable;      // live updated via Realtime
  final bool isActive;
  final ItemAttributes? attributes;
  final List<ItemVariantModel> variants;
  final List<ItemAddonModel> addons;
}

class ItemAttributes {
  final int? caloriesKcal;
  final int? proteinG;
  final bool? isHealthy;
  final int? spiceLevel;   // 0-3
}
```

### API Calls

| Trigger | Call |
|---------|------|
| Screen loads | `GET /discovery/menu?vendor_id=X&tenant_id=Y` (EP-53) |
| Real-time | Supabase Realtime on `menu_items` table |
| Pull-to-refresh | Re-call EP-53 |

### Navigation
- Tap item row → **U-22 Item Detail Bottom Sheet** (if has variants or description)
- Back button → **U-19 Vendor List**

---

## U-21 · Search Screen
**Priority:** P0 | **Auth Required:** Yes | **API:** EP-54

### Purpose
Search for menu items and vendors at the current site. Debounced search with filter support.

### UI Elements

| Element | Detail |
|---------|--------|
| Search bar | Auto-focused on open · Placeholder: "Search food, vendors..." |
| Cancel button | Right of search bar · Clears query and goes back |
| Filter button | "Filters ▼" pill · Opens U-22 Filter Bottom Sheet |
| Recent searches | Shown before user types · Stored locally (max 5) |
| Section: "Vendors" | Vendor card results (compact version) |
| Section: "Items" | Menu item results with vendor name beneath |
| Empty state | "Nothing found for '{query}'" + illustration |
| Loading state | 3 × shimmer item rows |

#### Search Result — Vendor Row (compact)
| Element | Detail |
|---------|--------|
| Logo | 40×40 circular |
| Business name | Bold |
| Cuisine | Subtitle grey |
| Rating | ⭐ 4.8 |
| Open badge | Green/red |

#### Search Result — Item Row
| Element | Detail |
|---------|--------|
| Food type dot | Green/Red |
| Item name | Bold |
| Vendor name | Grey subtitle → "at Meet By Sodexo" |
| Price | "₹59" right side |
| Image | 60×60 thumbnail |
| OOS badge | "Out of Stock" grey if unavailable |

### Search Debounce
```dart
// Debounce: only call API after user stops typing for 400ms
_debouncer.run(() {
  ref.read(searchProvider.notifier).search(query: _controller.text);
});
```

### Query Params Sent (EP-54)
```
GET /discovery/search?q=biryani&tenant_id=X&site_id=Y&food_type=VEG&sort_by=rating
```

### Navigation
- Tap vendor result → **U-20 Vendor Menu Screen**
- Tap item result → **U-20** scrolled to that item

---

## U-22 · Filter Bottom Sheet
**Priority:** P1 | **Auth Required:** Yes

### Purpose
Modal bottom sheet for filtering discovery results. Opened from U-19 and U-21.

### UI Elements

| Element | Detail |
|---------|--------|
| Sheet title | "Filters" + "Reset" link (top right) |
| Section: Food Type | Multi-select chips: All · Veg · Non-Veg · Vegan · Jain |
| Section: Open Now | Toggle switch |
| Section: Sort By | Radio: Default · Rating (High to Low) · Newest |
| "Apply Filters" button | Primary, full-width, bottom of sheet |

### State
```dart
class FilterState {
  final String? foodType;
  final bool isOpenOnly;
  final String? sortBy;
}
```

### Behaviour
- Tapping "Apply Filters" → dismisses sheet → updates provider → re-fetches vendor/search list
- Tapping "Reset" → clears all filters to default → re-fetches

---

## U-23 · Item Detail Bottom Sheet
**Priority:** P1 | **Auth Required:** Yes

### Purpose
Appears when user taps a menu item with variants, add-ons, or rich description. Allows customisation before adding to cart (Module 3).

### UI Elements

| Element | Detail |
|---------|--------|
| Item image | Full-width banner, 16:7 ratio |
| Food type dot | Green/Red/Purple/Orange |
| Item name | 18sp bold |
| Vendor name | Grey "from Meet By Sodexo" |
| Price | "₹59" + "240 kcal" row |
| Description | Full text (no truncation) |
| Nutrition row | kcal / protein / spice level icons if available |
| Variants section | If variants exist: "Choose size" · Radio buttons (Half ₹45 / Full ₹59) |
| Add-ons section | If add-ons exist: checkboxes (Extra Cheese +₹20, Extra Sauce +₹10) |
| Required add-ons | "Required — choose 1" label if `is_required = true` |
| "Add to Cart" button | Shows total price dynamically · "Add to Cart ₹79" |
| OOS overlay | If OOS → button disabled, text: "Currently Unavailable" |

### Price Calculation
```dart
double get totalPrice {
  double base = item.basePrice;
  if (selectedVariant != null) base = selectedVariant!.price;
  double addonsTotal = selectedAddons.fold(0, (sum, a) => sum + a.price);
  return base + addonsTotal;
}
```

---

## U-24 · Favourites Screen
**Priority:** P1 | **Auth Required:** Yes | **API:** EP-59

### Purpose
Shows all vendors the user has bookmarked/hearted. Quick access to favourite food counters.

### UI Elements

| Element | Detail |
|---------|--------|
| Screen title | "Saved" |
| Empty state | Heart illustration + "No saved vendors yet" + "Explore vendors" button → U-19 |
| Vendor cards | Same VendorCard as U-19 (with filled heart + remove option) |
| Long press / swipe | Remove from favourites confirmation |
| Loading | 3 × shimmer vendor card rows |

### API Call
`GET /discovery/favourites/vendors` (EP-59)

### Remove Favourite
- Long press card → bottom sheet: "Remove from Saved?" with "Remove" (red) and "Cancel"
- `DELETE /discovery/favourites/vendors/:vendorId` (EP-60)
- Optimistic: remove card immediately, restore on error

### Navigation
- Tap vendor card → **U-20 Vendor Menu Screen**

---

## U-25 · Rate Order Screen
**Priority:** P1 | **Auth Required:** Yes (USER or GUEST) | **API:** EP-68

### Purpose
After a delivered order, user is prompted to rate the vendor and optionally the items. Triggered from order history (Module 3) or post-delivery notification.

### UI Elements

| Element | Detail |
|---------|--------|
| Screen title | "Rate Your Order" |
| Vendor info | Logo + Name + "Order #1234 · 3 items" |
| Star rating | 5 large stars · Tap to select (1–5) |
| Star labels | 1=Terrible · 2=Bad · 3=OK · 4=Good · 5=Excellent |
| Review text field | "Share your experience (optional)" · Max 500 chars |
| Character counter | "0/500" bottom right of text field |
| Item ratings (optional) | Small star rows per item in the order |
| "Submit Rating" button | Primary · Disabled until ≥1 star selected |
| "Skip" link | Dismisses without rating |

### API Call
`POST /orders/:orderId/ratings` (EP-68):
```json
{
  "vendor_id": "uuid",
  "rating": 4,
  "review": "Really good biryani!"
}
```

### Success
- Toast: "Thanks for your feedback!"
- Navigate back to order history

### Error Handling
| Error Code | Action |
|-----------|--------|
| `ALREADY_RATED` | Show "You have already rated this order." · Disable submit |
| `ORDER_NOT_ELIGIBLE` | Show "Only completed orders can be rated." |

---

## U-26 · My Reviews Screen
**Priority:** P2 | **Auth Required:** Yes | **API:** EP-70

### Purpose
View all ratings and reviews the user has submitted.

### UI Elements

| Element | Detail |
|---------|--------|
| Screen title | "My Reviews" |
| Empty state | "No reviews yet" |
| Review card | Vendor name · Date · ⭐⭐⭐⭐⭐ · Review text (if any) |
| Loading | 3 × shimmer review card rows |

### API Call
`GET /orders/ratings/me` (EP-70)

---

## U-27 · Recently Ordered Vendors Section
**Priority:** P2 | **Auth Required:** Yes (USER only) | **API:** EP-57

> This is a **section widget** inside U-19, not a standalone screen.
> Shown as a horizontal scroll row above "Explore food counters".

### UI Elements

| Element | Detail |
|---------|--------|
| Section header | "Order Again" |
| Vendor chips | Circular logo + vendor name · Horizontal scroll |
| Max items | Show last 5 recently ordered vendors |
| Empty state | Hide section entirely |

### API Call
`GET /discovery/recent-vendors?tenant_id=X&site_id=Y` (EP-57)

---

# ═══════════════════════════════════════
# PART 2 — VENDOR APP (Module 2 · 5 Screens)
# ═══════════════════════════════════════

Screens V-06 through V-10. These extend Module 1's Vendor App.
The Vendor App gains a full menu management system in Module 2.

---

## V-06 · Menu Management Screen
**Priority:** P0 | **Auth Required:** Yes (VENDOR) | **API:** EP-61, EP-62, EP-66, Supabase Realtime

### Purpose
Vendor's main menu management screen. Lists all categories and items. Vendor can toggle item availability (OOS) in real-time. This is the operations screen — what the kitchen staff use during service.

### UI Elements

#### App Bar
| Element | Detail |
|---------|--------|
| Screen title | "My Menu" |
| "Add Item" button | Top right → V-07 Add Item |
| "Add Category" button | Icon or menu option |

#### Tab Bar
| Tab | Content |
|-----|---------|
| "Menu" | Categories + items list |
| "Hours" | Shortcut → V-08 Operating Hours |

#### Category + Items List
| Element | Detail |
|---------|--------|
| Category header | Category name + item count + collapse/expand arrow |
| Each item row | See below |
| Empty category | "No items yet. Add your first item →" |
| "Add Category" | Floating action button |

#### Menu Item Row (Management View)
| Element | Detail |
|---------|--------|
| Food type dot | Green/Red |
| Item name | Bold |
| Price | "₹59" |
| Available toggle | Green toggle (ON) / Grey toggle (OFF = OOS) · Large, easy to tap |
| OOS label | "Out of Stock" red text when toggle is OFF |
| Edit icon | Pencil → V-07 Edit Item |
| Delete icon | Trash (with confirm dialog) |

#### Real-time OOS Badge
When any item is toggled OOS, changes reflect instantly for users browsing U-20.

```dart
// Toggle OOS — calls EP-66 and updates local state immediately
void toggleAvailability(String itemId, bool newValue) async {
  // Optimistic update
  state = state.copyWith(items: updateItemAvailability(itemId, newValue));
  // API call
  await vendorMenuService.toggleAvailability(itemId: itemId, isAvailable: newValue);
  // Supabase Realtime broadcasts to all users on U-20
}
```

### API Calls

| Trigger | Call |
|---------|------|
| Screen loads | `GET /vendor/menu/categories` (EP-61) + `GET /vendor/menu/items` (EP-62) |
| Toggle availability | `PATCH /vendor/menu/items/:id/availability` (EP-66) |
| Pull-to-refresh | Re-call both |
| Real-time | Supabase Realtime subscription (own items) |

### Navigation
- "Add Item" → **V-07 Item Form (create mode)**
- Tap item edit icon → **V-07 Item Form (edit mode)**
- "Hours" tab → **V-08 Operating Hours**

---

## V-07 · Add / Edit Menu Item Screen
**Priority:** P0 | **Auth Required:** Yes (VENDOR) | **API:** EP-63 (create), EP-64 (update), EP-65 (delete)

### Purpose
Create or edit a menu item. Full form with all item details, variants, and add-ons.

### UI Elements

#### Basic Info Section
| Field | Type | Validation | Notes |
|-------|------|------------|-------|
| Item Name | Text | Required, max 100 chars | |
| Category | Dropdown | Required | Shows vendor's own categories |
| Description | Multiline text | Optional, max 500 chars | |
| Base Price (₹) | Number input | Required, min ₹1 | |
| Food Type | Radio chips | Required | VEG / NON-VEG / VEGAN / JAIN |
| Item Image | Image picker | Optional | Upload to Supabase Storage |

#### Nutrition Info Section (collapsible)
| Field | Type | Validation |
|-------|------|------------|
| Calories (kcal) | Number | Optional |
| Protein (g) | Number | Optional |
| Spice Level | Slider 0–3 | Optional |
| Mark as Healthy | Toggle | Optional |

#### Variants Section (collapsible)
| Element | Detail |
|---------|--------|
| "Add Variant" button | Adds a row |
| Variant row | Name (e.g. "Full") + Price delta (e.g. "+₹0") + Delete |
| Example | "Half" = +₹0, "Full" = +₹20 |

#### Add-ons Section (collapsible)
| Element | Detail |
|---------|--------|
| "Add Add-on" button | Adds a row |
| Add-on row | Name + Price + "Required?" toggle + Delete |
| Example | "Extra Cheese" ₹20, Required: No |

#### Bottom Action Bar
| Element | Detail |
|---------|--------|
| "Save Item" | Primary · Creates or updates item |
| "Delete Item" | Destructive · Red · Only shown in edit mode |

### API Calls

| Mode | Call |
|------|------|
| Create | `POST /vendor/menu/items` (EP-63) |
| Update | `PATCH /vendor/menu/items/:id` (EP-64) |
| Delete | `DELETE /vendor/menu/items/:id` (EP-65) |

### Delete Confirmation
"Delete '[Item Name]'? This cannot be undone." — "Delete" (red) + "Cancel"

### Success
- Toast: "Item saved." / "Item deleted."
- Navigate back to **V-06 Menu Management**

---

## V-08 · Operating Hours Screen
**Priority:** P0 | **Auth Required:** Yes (VENDOR) | **API:** EP-67

### Purpose
Set the weekly operating schedule. When vendor is closed, items show as "Closed" to users.

### UI Elements

| Element | Detail |
|---------|--------|
| Screen title | "Operating Hours" |
| Day rows | Mon / Tue / Wed / Thu / Fri / Sat / Sun |
| Each row | Day label + "Closed" toggle + (if open) Open time + Close time |
| Time picker | Native time picker · Shows IST |
| "Closed today" toggle | Disables time pickers for that day |
| "Save Hours" button | Primary, full-width, bottom |

#### Day Row Example
```
Monday     [Closed toggle: OFF]    09:00 AM   ——   10:00 PM
Tuesday    [Closed toggle: ON]     [grayed out — closed all day]
```

### Time Display
- UI shows **IST** times
- Backend stores **UTC** times (`HH:MM` format)
- Conversion happens in the service layer:
```dart
// IST = UTC + 5:30
String istToUtc(String ist) {
  // "09:00" → subtract 5:30 → "03:30"
}
String utcToIst(String utc) {
  // "03:30" → add 5:30 → "09:00"
}
```

### API Call
`PUT /vendor/hours` (EP-67):
```json
{
  "schedules": [
    { "day_of_week": 0, "open_time": "03:30", "close_time": "16:30", "is_closed": false },
    { "day_of_week": 1, "open_time": "03:30", "close_time": "16:30", "is_closed": true }
  ]
}
```

### Success → Toast "Hours saved." → Back to V-06

---

## V-09 · Vendor Ratings Screen
**Priority:** P1 | **Auth Required:** Yes (VENDOR) | **API:** EP-71, EP-72

### Purpose
Vendor sees their rating summary, score breakdown, and individual reviews.

### UI Elements

| Element | Detail |
|---------|--------|
| Screen title | "Ratings & Reviews" |
| Average score | Large "4.8" + ⭐ icon |
| Total reviews | "120 reviews" |
| Star breakdown bar | 5★ 80 · 4★ 25 · 3★ 10 · 2★ 3 · 1★ 2 (horizontal bars) |
| Review list | Each: star count + review text + date |
| Empty state | "No reviews yet. They'll appear here once customers rate you." |
| Flagged reviews | (Vendor cannot see flagged/hidden reviews) |

### API Call
`GET /vendor/discovery/ratings/summary` (EP-71) + `GET /vendor/discovery/ratings/reviews` (EP-72)

---

## V-10 · Vendor Promotions View Screen
**Priority:** P2 | **Auth Required:** Yes (VENDOR) | **API:** EP-73

### Purpose
Read-only screen for vendor to see active promotions where they are featured. Vendors cannot create promotions — only admins can.

### UI Elements

| Element | Detail |
|---------|--------|
| Screen title | "Active Promotions" |
| Empty state | "No active promotions featuring you right now." |
| Promotion card | Banner image + Title + CTA + Start/End dates |
| Performance badge | "X clicks · Y impressions" (if available) |

### API Call
`GET /vendor/discovery/promotions` (EP-73)

---

# ═══════════════════════════════════════
# PART 3 — ADMIN APP (Module 2 · 8 Screens)
# ═══════════════════════════════════════

Screens A-13 through A-20. These extend Module 1's Admin App.
These screens give admins full control over the discovery experience.

---

## A-13 · Site Management Screen (Floors/Locations)
**Priority:** P0 | **Auth Required:** Yes (ADMIN) | **API:** EP-99, EP-100, EP-101

### Purpose
Admin manages the physical floors/locations (Sites) within a company campus.
Each site groups vendors (food counters) together under a floor/building.
Example: Admin adds "Capgemini B6 - 1st Floor", "Capgemini B2" as sites under Capgemini.

### Entry Point
Admin Dashboard → Tenant Detail → "Sites" tab

### UI Elements

| Element | Detail |
|---------|--------|
| Screen title | "Sites — [Tenant Name]" |
| "Add Site" button | Top right → opens Add Site bottom sheet |
| Site card list | Vertical list |
| Each site card | Name · City · "X vendors" count · Active/Inactive badge · Edit + Deactivate actions |

#### Add / Edit Site Bottom Sheet
| Field | Type | Validation |
|-------|------|------------|
| Site Name | Text | Required, unique per tenant, max 100 chars |
| City | Text | Suggested: e.g. "Mumbai" |
| Building | Text | Optional: "B6" |
| Floor | Text | Optional: "1st Floor" |
| Address | Multiline | Optional |
| Display Order | Number | Default 0, controls order in dropdown |

### API Calls

| Trigger | Call |
|---------|------|
| Load | `GET /tenants/:id/sites` (EP-96) |
| Add site | `POST /admin/tenants/:id/sites` (EP-99) |
| Edit site | `PATCH /admin/tenants/:id/sites/:siteId` (EP-100) |
| Deactivate | `DELETE /admin/tenants/:id/sites/:siteId` (EP-101) |

### Deactivate Confirmation
"Deactivate '[Site Name]'? Vendors at this site will no longer appear in the app until reactivated."

---

## A-14 · Tenant-Vendor Assignment Screen
**Priority:** P0 | **Auth Required:** Yes (ADMIN) | **API:** EP-72 → EP-76

### Purpose
Admin assigns food counters (vendors) to specific company floors.
This controls which vendors users see at each location.

### Entry Point
Admin Dashboard → Tenant Detail → "Vendor Assignment" tab

### UI Elements

| Element | Detail |
|---------|--------|
| Screen title | "Vendor Assignment — [Tenant Name]" |
| Site filter tabs | All · [Site 1] · [Site 2] · ... |
| "Assign Vendor" button | Opens vendor search bottom sheet |
| Assigned vendor row | Logo + Name + Site badge + Featured toggle + Visible toggle + Remove |

#### Assign Vendor Bottom Sheet
| Element | Detail |
|---------|--------|
| Search field | "Search vendor name..." |
| Results | Vendor rows from all active vendors |
| Site picker | Which site to assign to |
| "Assign" button | Calls EP-72 |

#### Vendor Row (assignment view)
| Element | Detail |
|---------|--------|
| Logo | 40×40 circular |
| Business name | Bold |
| Site badge | "B6 - 1st Floor" pill |
| Featured toggle | "Featured" — highlights vendor in list |
| Visible toggle | "Visible" — hides/shows vendor without removing |
| Display order | Number input or drag handle |
| Remove button | Red X → confirmation → EP-76 |

### API Calls

| Trigger | Call |
|---------|------|
| Load assignments | `GET /admin/tenant-vendor-mapping?tenant_id=X` (EP-72) |
| Assign vendor | `POST /admin/tenant-vendor-mapping` (EP-73) |
| Update assignment | `PATCH /admin/tenant-vendor-mapping/:id` (EP-74) |
| Remove | `DELETE /admin/tenant-vendor-mapping/:id` (EP-76) |
| Reorder | `PATCH /admin/tenant-vendor-mapping/:id` with `display_order` (EP-75) |

---

## A-15 · Tenant Discovery Config Screen
**Priority:** P1 | **Auth Required:** Yes (ADMIN) | **API:** EP-77, EP-78

### Purpose
Configure discovery-related settings for a tenant: enable/disable discovery, set subsidy type, configure ordering windows, set allowed meal types.

### Entry Point
Admin Dashboard → Tenant Detail → "Discovery Settings" tab

### UI Elements

| Field | Type | Notes |
|-------|------|-------|
| Discovery Enabled | Toggle | Master on/off for this tenant |
| Subsidy Type | Radio | Flat (₹ amount) / Percentage (%) |
| Ordering Windows | Time ranges | Add/remove meal windows: Breakfast 7–9, Lunch 11–2, Dinner 6–8 |
| Allowed Meal Types | Multi-select chips | BREAKFAST · LUNCH · DINNER |

#### Ordering Window Row
```
[Breakfast]  From: 07:00 AM  To: 09:00 AM  [Delete ×]
[Lunch]      From: 11:00 AM  To: 02:00 PM  [Delete ×]
[+ Add Window]
```

### API Calls
| Trigger | Call |
|---------|------|
| Load | `GET /admin/tenants/:id/discovery-config` (EP-77) |
| Save | `PATCH /admin/tenants/:id/discovery-config` (EP-78) |

---

## A-16 · Menu Curation Screen
**Priority:** P1 | **Auth Required:** Yes (ADMIN) | **API:** EP-79 → EP-82

### Purpose
Admin can override vendor menu items for a specific tenant:
- Hide items that aren't appropriate for this company
- Force items out-of-stock (e.g., during Jain months)
- Cap quantity per order for budget control

### Entry Point
Admin Dashboard → Tenant Detail → "Menu Curation" tab

### UI Elements

| Element | Detail |
|---------|--------|
| Vendor filter | Dropdown: "All vendors" or specific vendor |
| Item list | All active items from assigned vendors |
| Each item row | Food type dot + Name + Price + three override controls |

#### Override Controls Per Item Row
| Control | Type | Meaning |
|---------|------|---------|
| "Hide" toggle | Boolean | `is_visible = false` hides item for THIS tenant only |
| "Force OOS" toggle | Boolean | `force_oos = true` shows as unavailable for THIS tenant |
| Max Qty | Number input | Cap per order (e.g., 2) · Empty = no limit |

### API Calls
| Trigger | Call |
|---------|------|
| Load | `GET /admin/menu-curation?tenant_id=X` (EP-79) |
| Set constraint | `POST /admin/menu-curation` (EP-80) |
| Update constraint | `PATCH /admin/menu-curation/:id` (EP-81) |
| Remove constraint | `DELETE /admin/menu-curation/:id` (EP-82) |

---

## A-17 · Vendor Visibility Screen
**Priority:** P1 | **Auth Required:** Yes (ADMIN) | **API:** EP-83, EP-84

### Purpose
Bulk control vendor visibility at a tenant. Quick on/off for each vendor without going to full assignment screen.

### Entry Point
Admin Dashboard → Tenant Detail → "Visibility" tab

### UI Elements

| Element | Detail |
|---------|--------|
| Screen title | "Vendor Visibility — [Tenant]" |
| Vendor rows | Logo + Name + Site badge + "Visible" toggle |
| Bulk toggle | "Show All / Hide All" button at top |

### API Calls
| Trigger | Call |
|---------|------|
| Load | `GET /admin/tenant-vendor-mapping?tenant_id=X` (EP-83) |
| Toggle | `PATCH /admin/tenant-vendor-mapping/:id` with `is_visible` (EP-84) |

---

## A-18 · Promotions Management Screen
**Priority:** P1 | **Auth Required:** Yes (ADMIN) | **API:** EP-85 → EP-89

### Purpose
Admin creates and manages promotional banners that appear in the user app carousel.

### UI Elements

| Element | Detail |
|---------|--------|
| Screen title | "Promotions" |
| "Create Promotion" button | Top right |
| Promotion cards | Image thumbnail + Title + Date range + Status badge (Active/Inactive/Scheduled/Expired) |
| Active toggle | Enable/disable per promotion |

#### Create / Edit Promotion Form
| Field | Type | Validation |
|-------|------|------------|
| Title | Text | Required |
| Banner Image | Image picker | Required · Upload to Supabase Storage |
| CTA Text | Text | Optional: "Order Now" |
| Target Type | Dropdown | Vendor / Menu Category / Menu Item |
| Target | Search/select | Vendor, category, or item to link to |
| Site | Dropdown | All sites or specific site |
| Start Date + Time | Date-time picker | Required |
| End Date + Time | Date-time picker | Required, must be after start |
| Display Order | Number | Lower = shown first |

### Status Badges
| Condition | Badge |
|-----------|-------|
| `is_active = false` | Grey "Inactive" |
| `start_at > now` | Blue "Scheduled" |
| `start_at ≤ now ≤ end_at` AND `is_active = true` | Green "Live" |
| `end_at < now` | Red "Expired" |

### API Calls
| Trigger | Call |
|---------|------|
| Load | `GET /admin/discovery/promotions?tenant_id=X` (EP-85) |
| Create | `POST /admin/discovery/promotions` (EP-86) |
| Update | `PATCH /admin/discovery/promotions/:id` (EP-87) |
| Toggle active | `PATCH /admin/discovery/promotions/:id` with `is_active` (EP-88) |
| Delete | `DELETE /admin/discovery/promotions/:id` (EP-89) |

---

## A-19 · Ratings Moderation Screen
**Priority:** P1 | **Auth Required:** Yes (ADMIN) | **API:** EP-90, EP-91, EP-92

### Purpose
Admin reviews flagged or all reviews. Can hide inappropriate reviews with a reason.

### UI Elements

| Element | Detail |
|---------|--------|
| Screen title | "Ratings Moderation" |
| Filter tabs | "Flagged" · "All Reviews" · "Hidden" |
| Review card | Vendor name + User (anonymised) + Star rating + Review text + Date |
| Flag count | "⚑ 3 flags" badge on flagged reviews |
| "Hide Review" button | Red button on visible reviews |
| "Unhide" button | On hidden reviews |

#### Hide Review Bottom Sheet
| Element | Detail |
|---------|--------|
| Title | "Hide this review?" |
| Reason input | Required text field |
| "Confirm Hide" | Red primary button |

### API Calls
| Trigger | Call |
|---------|------|
| Load flagged | `GET /admin/ratings?flagged=true` (EP-90) |
| Load all | `GET /admin/ratings` (EP-90) |
| Hide | `PATCH /admin/ratings/:id/moderate` with `{ is_hidden: true, reason: "..." }` (EP-91) |
| Unhide | `PATCH /admin/ratings/:id/moderate` with `{ is_hidden: false }` (EP-91) |
| View flags | `GET /admin/ratings/:id/flags` (EP-92) |

---

## A-20 · Discovery Analytics Screen
**Priority:** P2 | **Auth Required:** Yes (ADMIN) | **API:** EP-93, EP-94

### Purpose
Dashboard showing discovery KPIs: favourites count, promotion performance, rating trends, search terms.

### UI Elements

| Element | Detail |
|---------|--------|
| Screen title | "Discovery Analytics" |
| Date range filter | Last 7 days / 30 days / Custom |
| Tenant filter | Dropdown (SUPER_ADMIN sees all) |

#### KPI Tiles (top row)
| Tile | Metric |
|------|--------|
| Total Favourites | Count with trend arrow |
| Promotion Clicks | Total clicks across all active promotions |
| Avg Rating (platform) | Overall platform average |
| Top Searched Term | Most searched keyword |

#### Charts Section
| Chart | Type | Data |
|-------|------|------|
| Vendor Popularity | Horizontal bar | Top 5 vendors by favourite count |
| Promotion CTR | Line chart | Daily clicks over selected date range |
| Rating Distribution | Donut | 1★–5★ breakdown |

#### Export Button
"Export CSV" → `GET /admin/discovery/analytics/export?tenant_id=X&from=&to=` (EP-94)

### API Calls
| Trigger | Call |
|---------|------|
| Load | `GET /admin/discovery/analytics?tenant_id=X&from=&to=` (EP-93) |
| Export | `GET /admin/discovery/analytics/export` (EP-94) |

---

# ═══════════════════════════════════════
# APPENDIX A — Navigation Map (Module 2)
# ═══════════════════════════════════════

## User App Navigation (Module 2 additions)

```
After Login (Module 1 flow)
  │
  ├─ USER (employee): JWT has tenant_id
  │    ├─ Has default_site_id saved → skip to Home (U-19)
  │    └─ No default_site_id → Location Selection (U-18)
  │              └─ Proceed → Home (U-19)
  │
  └─ GUEST: JWT has tenant_id=null
       └─ Location Selection (U-18) [shows Company + City + Cafeteria]
                └─ Proceed → Home (U-19)

Home (U-19) — bottom nav tab 0
  ├─ Tap location pill → Location Selection (U-18)
  ├─ Tap search icon → Search (U-21)
  ├─ Tap heart icon on card → Toggle Favourite (optimistic, no navigation)
  ├─ Tap vendor card → Vendor Menu (U-20)
  └─ Promotions carousel tap → (future: deep link to vendor/item)

Vendor Menu (U-20)
  ├─ Tap item → Item Detail Bottom Sheet (U-23)
  └─ Tap heart (app bar) → Toggle Favourite

Search (U-21) — bottom nav tab 1
  ├─ Tap filter → Filter Bottom Sheet (U-22)
  ├─ Tap vendor result → Vendor Menu (U-20)
  └─ Tap item result → Vendor Menu (U-20) [scrolled to item]

Favourites (U-24) — bottom nav tab 2
  └─ Tap vendor card → Vendor Menu (U-20)

Profile (U-12) — bottom nav tab 4
  └─ "My Reviews" → My Reviews (U-26)

Order History [Module 3]
  └─ "Rate Order" → Rate Order (U-25) → My Reviews (U-26)
```

## Vendor App Navigation (Module 2 additions)

```
Vendor Dashboard (V-04) — existing
  ├─ "Menu" nav item → Menu Management (V-06)
  │    ├─ "Add Item" → Item Form (V-07, create)
  │    ├─ Tap item edit → Item Form (V-07, edit)
  │    └─ "Hours" tab → Operating Hours (V-08)
  ├─ "Ratings" nav item → Vendor Ratings (V-09)
  └─ "Promotions" nav item → Vendor Promotions View (V-10)
```

## Admin App Navigation (Module 2 additions)

```
Admin Dashboard (A-03) — existing
  └─ Tenant Detail (existing A-07 extended)
       ├─ "Sites" tab → Site Management (A-13)
       ├─ "Vendors" tab → Tenant-Vendor Assignment (A-14)
       ├─ "Discovery" tab → Tenant Discovery Config (A-15)
       ├─ "Menu Curation" tab → Menu Curation (A-16)
       ├─ "Visibility" tab → Vendor Visibility (A-17)
       ├─ "Promotions" tab → Promotions Management (A-18)
       ├─ "Ratings" tab → Ratings Moderation (A-19)
       └─ "Analytics" tab → Discovery Analytics (A-20)
```

---

# ═══════════════════════════════════════
# APPENDIX B — API to Screen Mapping
# ═══════════════════════════════════════

| Endpoint | Screen(s) |
|----------|-----------|
| EP-53 `GET /discovery/menu` | U-20 |
| EP-54 `GET /discovery/search` | U-21 |
| EP-55 `GET /discovery/promotions` | U-19 (carousel) |
| EP-56 `POST /discovery/promotions/:id/click` | U-19 (on tap) |
| EP-57 `GET /discovery/recent-vendors` | U-19 (section widget) / U-27 |
| EP-58 `POST /discovery/favourites/vendors` | U-19, U-20 (heart) |
| EP-59 `GET /discovery/favourites/vendors` | U-24 |
| EP-60 `DELETE /discovery/favourites/vendors/:id` | U-24 |
| EP-61 `GET /vendor/menu/categories` | V-06 |
| EP-62 `GET /vendor/menu/items` | V-06 |
| EP-63 `POST /vendor/menu/items` | V-07 (create) |
| EP-64 `PATCH /vendor/menu/items/:id` | V-07 (edit) |
| EP-65 `DELETE /vendor/menu/items/:id` | V-07 (delete) |
| EP-66 `PATCH /vendor/menu/items/:id/availability` | V-06 (OOS toggle) |
| EP-67 `PUT /vendor/hours` | V-08 |
| EP-68 `POST /orders/:id/ratings` | U-25 |
| EP-69 `PUT /orders/:id/ratings` | U-25 (edit) |
| EP-70 `GET /orders/ratings/me` | U-26 |
| EP-71 `GET /vendor/discovery/ratings/summary` | V-09 |
| EP-72 `GET /vendor/discovery/ratings/reviews` | V-09 |
| EP-73 `GET /vendor/discovery/promotions` | V-10 |
| EP-74–76 Tenant-Vendor Mapping CRUD | A-14 |
| EP-77–78 Discovery Config | A-15 |
| EP-79–82 Menu Curation | A-16 |
| EP-83–84 Visibility | A-17 |
| EP-85–89 Promotions CRUD | A-18 |
| EP-90–92 Ratings Moderation | A-19 |
| EP-93–94 Analytics | A-20 |
| EP-96 `GET /tenants/:id/sites` | U-18, A-13 |
| EP-97 `GET /tenants/:id/sites/:siteId/vendors` | U-19 |
| EP-98 `PATCH /auth/profile/default-location` | U-18 |
| EP-99–101 Admin Sites CRUD | A-13 |

---

# ═══════════════════════════════════════
# APPENDIX C — Service Interfaces (Strategy 3)
# ═══════════════════════════════════════

Define these interfaces before building screens. Mock and Real must implement all methods.

```dart
// ─── User App Discovery ───────────────────────────────────
abstract class IDiscoveryService {
  Future<List<TenantSiteModel>> getSites({required String tenantId});
  Future<SiteVendorsResponse> getVendors({required String tenantId, required String siteId, String? foodType, bool? isOpen, String? sortBy});
  Future<VendorMenuModel> getMenu({required String vendorId, required String tenantId});
  Future<SearchResultModel> search({required String q, required String tenantId, required String siteId, String? foodType, String? sortBy});
  Future<List<PromotionModel>> getPromotions({required String tenantId, String? siteId});
  Future<void> trackPromotionClick({required String promotionId});
  Future<List<VendorCardModel>> getRecentVendors({required String tenantId, required String siteId});
}

abstract class IFavouritesService {
  Future<List<VendorCardModel>> getFavourites();
  Future<void> addFavourite({required String vendorProfileId});    // sends vendor_profile_id in body (EP-58)
  Future<void> removeFavourite({required String vendorProfileId}); // DELETE .../vendors/:vendorProfileId (EP-60)
}

abstract class IRatingsService {
  Future<void> submitRating({required String orderId, required String vendorId, required int rating, String? review});
  Future<List<UserReviewModel>> getMyReviews();
}

// ─── Vendor App Menu Management ──────────────────────────
abstract class IVendorMenuService {
  Future<List<MenuCategoryModel>> getCategories();
  Future<List<MenuItemModel>> getItems({String? categoryId});
  Future<MenuItemModel> createItem({required CreateMenuItemDto dto});
  Future<MenuItemModel> updateItem({required String itemId, required UpdateMenuItemDto dto});
  Future<void> deleteItem({required String itemId});
  Future<void> toggleAvailability({required String itemId, required bool isAvailable});
  Future<List<VendorScheduleModel>> getHours();
  Future<void> saveHours({required List<VendorScheduleModel> schedules});
}

// ─── Admin Discovery ──────────────────────────────────────
abstract class IAdminSiteService {
  Future<List<TenantSiteModel>> getSites({required String tenantId});
  Future<TenantSiteModel> createSite({required String tenantId, required CreateSiteDto dto});
  Future<TenantSiteModel> updateSite({required String tenantId, required String siteId, required UpdateSiteDto dto});
  Future<void> deactivateSite({required String tenantId, required String siteId});
}

abstract class IAdminPromotionsService {
  Future<List<PromotionModel>> getPromotions({required String tenantId});
  Future<PromotionModel> createPromotion({required CreatePromotionDto dto});
  Future<PromotionModel> updatePromotion({required String promotionId, required UpdatePromotionDto dto});
  Future<void> togglePromotion({required String promotionId, required bool isActive});
  Future<void> deletePromotion({required String promotionId});
}
```

---

# ═══════════════════════════════════════
# APPENDIX D — Dart MCP Workflow
# ═══════════════════════════════════════

Use this workflow when building each screen with the Dart MCP tools:

```
Step 1: Write model + mock data + provider + screen
Step 2: dart_format → clean formatting
Step 3: analyze_files → fix any static errors
Step 4: (flutter app running) connect_dart_tooling_daemon
Step 5: hot_reload → app updates
Step 6: get_runtime_errors → fix crashes
Step 7: get_widget_tree → verify widget structure
Step 8: Repeat steps 5-7 until screen is correct
Step 9: ✅ Mark screen complete
```

**Switch to real API:**
```bash
flutter run --dart-define=USE_MOCK=false
```
Then only write the `RealService` implementation — screens and providers stay unchanged.

---

## Changelog

| Date | Version | Change |
|------|---------|--------|
| 2026-04-29 | 1.0 | Initial Module 2 UI Spec — 23 screens across User (U-18→U-27), Vendor (V-06→V-10), Admin (A-13→A-20) |
| 2026-04-30 | 1.1 | Sync with API contracts v1.4 — `VendorCardModel.id` → `vendorProfileId`, `SubsidyBadge.amount` → `subsidyPerMeal`, mock data updated, `IFavouritesService` params renamed to `vendorProfileId` |
