import 'vendor_card_model.dart';
import 'vendor_menu_model.dart';

/// Search results model for EP-52 GET /discovery/search.
class SearchResults {
  final List<VendorCardModel> vendors;
  final List<SearchItemResult> items;

  SearchResults({this.vendors = const [], this.items = const []});

  bool get isEmpty => vendors.isEmpty && items.isEmpty;
}

/// A menu item search result with its parent vendor info.
class SearchItemResult {
  final MenuItemModel item;
  final String vendorId;
  final String vendorName;

  SearchItemResult({
    required this.item,
    required this.vendorId,
    required this.vendorName,
  });
}
