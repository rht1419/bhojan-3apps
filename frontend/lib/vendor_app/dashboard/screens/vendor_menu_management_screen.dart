import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/config/app_config.dart';
import '../../../core/realtime/menu_oos_realtime.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../features/discovery/models/vendor_menu_model.dart';
import '../../../features/discovery/models/mock_discovery_data.dart';
import '../../auth/providers/vendor_auth_provider.dart';
import '../../menu/providers/vendor_menu_provider.dart';

class VendorMenuManagementScreen extends ConsumerStatefulWidget {
  const VendorMenuManagementScreen({super.key});
  @override
  ConsumerState<VendorMenuManagementScreen> createState() => _VendorMenuManagementScreenState();
}

class _VendorMenuManagementScreenState extends ConsumerState<VendorMenuManagementScreen>
    with SingleTickerProviderStateMixin {
  List<MenuCategoryModel> _categories = [];
  bool _isLoading = true;
  final Map<String, bool> _expandedCategories = {};
  MenuOosRealtimeSubscription? _menuOosSub;
  String? _menuOosProfileId;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isSearching = false;

  @override
  void initState() {
    super.initState();
    _loadMenu();
  }

  @override
  void dispose() {
    final oos = _menuOosSub;
    _menuOosSub = null;
    oos?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _detachMenuOos() {
    _menuOosProfileId = null;
    final oos = _menuOosSub;
    _menuOosSub = null;
    oos?.cancel();
  }

  void _applyMenuOosToCategories(String itemId, bool isAvailable) {
    if (!mounted) return;
    setState(() {
      for (final cat in _categories) {
        for (final item in cat.items) {
          if (item.id == itemId) {
            item.isAvailable = isAvailable;
            return;
          }
        }
      }
    });
  }

  void _tryAttachMenuOos() {
    if (!AppConfig.supabaseRealtimeEnabled) return;
    final profileId = ref.read(vendorAuthNotifierProvider).profile?.id;
    if (profileId == null || profileId.isEmpty) return;
    if (_isLoading) return;
    if (_menuOosProfileId == profileId && _menuOosSub != null) return;
    _detachMenuOos();
    _menuOosProfileId = profileId;
    _menuOosSub = MenuOosRealtimeSubscription.subscribe(
      vendorProfileId: profileId,
      onAvailability: _applyMenuOosToCategories,
    );
  }

  List<MenuCategoryModel> _categoriesFromApi(
    List<Map<String, dynamic>> cats,
    List<Map<String, dynamic>> items,
  ) {
    num _ord(dynamic v) => v is num ? v : num.tryParse(v?.toString() ?? '') ?? 0;
    final sorted = [...cats]
      ..sort((a, b) => _ord(a['display_order']).compareTo(_ord(b['display_order'])));
    final byCatId = <String, List<MenuItemModel>>{};
    for (final c in sorted) {
      byCatId[c['id']?.toString() ?? ''] = [];
    }
    for (final raw in items) {
      final m = Map<String, dynamic>.from(raw);
      final nested = m['category'];
      var catId = m['category_id']?.toString() ?? '';
      if (catId.isEmpty && nested is Map) {
        catId = nested['id']?.toString() ?? '';
      }
      m.remove('category');
      final item = MenuItemModel.fromJson(m);
      byCatId.putIfAbsent(catId, () => []);
      byCatId[catId]!.add(item);
    }
    return sorted
        .map((c) {
          final id = c['id']?.toString() ?? '';
          return MenuCategoryModel(
            id: id,
            name: c['name']?.toString() ?? 'Category',
            displayOrder: _ord(c['display_order']).toInt(),
            items: byCatId[id] ?? [],
          );
        })
        .toList();
  }

  Future<void> _loadMenu() async {
    setState(() => _isLoading = true);
    try {
      if (AppConfig.useMockServices) {
        await Future.delayed(const Duration(milliseconds: 300));
        final menu = MockDiscoveryData.getMenuForVendor('v-001');
        if (!mounted) return;
        setState(() {
          _categories = menu.categories;
          for (var cat in _categories) {
            _expandedCategories[cat.id] = true;
          }
          _isLoading = false;
        });
        _tryAttachMenuOos();
        return;
      }
      final api = ref.read(vendorMenuApiProvider);
      final cats = await api.getCategories();
      final its = await api.getItems();
      if (!mounted) return;
      setState(() {
        _categories = _categoriesFromApi(cats, its);
        for (var cat in _categories) {
          _expandedCategories.putIfAbsent(cat.id, () => true);
        }
        _isLoading = false;
      });
      _tryAttachMenuOos();
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not load menu: $e', style: GoogleFonts.manrope()),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _toggleItemAvailability(String itemId, bool newValue) async {
    if (AppConfig.useMockServices) {
      setState(() {
        for (var cat in _categories) {
          for (var item in cat.items) {
            if (item.id == itemId) {
              item.isAvailable = newValue;
              return;
            }
          }
        }
      });
      return;
    }
    setState(() {
      for (var cat in _categories) {
        for (var item in cat.items) {
          if (item.id == itemId) {
            item.isAvailable = newValue;
            break;
          }
        }
      }
    });
    try {
      await ref.read(vendorMenuApiProvider).toggleAvailability(itemId, newValue);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        for (var cat in _categories) {
          for (var item in cat.items) {
            if (item.id == itemId) {
              item.isAvailable = !newValue;
              return;
            }
          }
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not update availability: $e', style: GoogleFonts.manrope()),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  void _deleteItem(MenuItemModel item) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 20),
          Text('Delete Item?', style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          const SizedBox(height: 8),
          Text('"${item.name}" will be permanently removed from your menu.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500, fontSize: 14)),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(child: SizedBox(height: 48, child: OutlinedButton(
              onPressed: () => Navigator.of(sheetCtx).pop(),
              style: OutlinedButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), side: BorderSide(color: Colors.grey.shade300)),
              child: Text('Cancel', style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
            ))),
            const SizedBox(width: 12),
            Expanded(child: SizedBox(height: 48, child: ElevatedButton(
              onPressed: () async {
                Navigator.of(sheetCtx).pop();
                if (AppConfig.useMockServices) {
                  setState(() {
                    for (var cat in _categories) {
                      cat.items.removeWhere((i) => i.id == item.id);
                    }
                  });
                  return;
                }
                try {
                  await ref.read(vendorMenuApiProvider).deleteItem(item.id);
                  if (!mounted) return;
                  await _loadMenu();
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Could not delete: $e', style: GoogleFonts.manrope()),
                      backgroundColor: Colors.red.shade700,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade600, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)), elevation: 0),
              child: Text('Delete', style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w700, color: Colors.white)),
            ))),
          ]),
        ]),
      ),
    );
  }

  void _addCategory() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Add Category', style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Category name',
            hintStyle: GoogleFonts.manrope(color: Colors.grey.shade400),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 2)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogCtx).pop(), child: Text('Cancel', style: GoogleFonts.manrope(color: Colors.grey.shade600))),
          ElevatedButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isEmpty) return;
              if (AppConfig.useMockServices) {
                setState(() {
                  final newCat = MenuCategoryModel(
                    id: 'cat-${DateTime.now().millisecondsSinceEpoch}',
                    name: name,
                    displayOrder: _categories.length + 1,
                    items: [],
                  );
                  _categories.add(newCat);
                  _expandedCategories[newCat.id] = true;
                });
                Navigator.of(dialogCtx).pop();
                return;
              }
              Navigator.of(dialogCtx).pop();
              try {
                await ref.read(vendorMenuApiProvider).createCategory(
                      name,
                      displayOrder: _categories.length,
                    );
                if (!mounted) return;
                await _loadMenu();
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Could not add category: $e', style: GoogleFonts.manrope()),
                    backgroundColor: Colors.red.shade700,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), elevation: 0),
            child: Text('Add', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _editCategory(MenuCategoryModel category) {
    final controller = TextEditingController(text: category.name);
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Edit Category', style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800)),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Category name',
            hintStyle: GoogleFonts.manrope(color: Colors.grey.shade400),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 2)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogCtx).pop(), child: Text('Cancel', style: GoogleFonts.manrope(color: Colors.grey.shade600))),
          ElevatedButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isEmpty || name == category.name) return;
              if (AppConfig.useMockServices) {
                setState(() {
                  final idx = _categories.indexWhere((c) => c.id == category.id);
                  if (idx != -1) {
                    _categories[idx] = _categories[idx].copyWith(name: name);
                  }
                });
                Navigator.of(dialogCtx).pop();
                return;
              }
              Navigator.of(dialogCtx).pop();
              try {
                await ref.read(vendorMenuApiProvider).updateCategory(category.id, name);
                if (!mounted) return;
                await _loadMenu();
              } catch (e) {
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Could not update category: $e', style: GoogleFonts.manrope()),
                    backgroundColor: Colors.red.shade700,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)), elevation: 0),
            child: Text('Save', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Color _foodTypeColor(String type) {
    switch (type) {
      case 'VEG': return const Color(0xFF388E3C);
      case 'NON_VEG': return Colors.red.shade700;
      case 'VEGAN': return Colors.purple.shade600;
      case 'JAIN': return Colors.orange.shade700;
      default: return Colors.grey;
    }
  }

  // ── Build ─────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    ref.listen(vendorAuthNotifierProvider, (prev, next) {
      final id = next.profile?.id;
      if (id == null || id.isEmpty) {
        _detachMenuOos();
        return;
      }
      _tryAttachMenuOos();
    });

    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        title: _isSearching 
          ? TextField(
              controller: _searchController,
              autofocus: true,
              onChanged: (v) => setState(() => _searchQuery = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search menu...',
                hintStyle: GoogleFonts.manrope(color: Colors.grey.shade400, fontSize: 14),
                border: InputBorder.none,
              ),
              style: GoogleFonts.manrope(fontSize: 15),
            )
          : Text('My Menu', style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
        actions: [
          IconButton(
            onPressed: () {
              setState(() {
                _isSearching = !_isSearching;
                if (!_isSearching) {
                  _searchController.clear();
                  _searchQuery = '';
                }
              });
            },
            icon: Icon(_isSearching ? Icons.close_rounded : Icons.search_rounded, color: AppColors.primary, size: 22),
          ),
          IconButton(
            onPressed: _addCategory,
            icon: const Icon(Icons.create_new_folder_outlined, color: AppColors.primary, size: 22),
            tooltip: 'Add Category',
          ),
          const SizedBox(width: 4),
          TextButton.icon(
            onPressed: () async {
              await context.push('/vendor/menu/item-form');
              if (mounted) _loadMenu();
            },
            icon: const Icon(Icons.add_rounded, size: 18, color: AppColors.primary),
            label: Text('Add Item', style: GoogleFonts.manrope(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primary)),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          if (!_isSearching)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.primary, AppColors.primary.withValues(alpha: 0.8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(color: AppColors.primary.withValues(alpha: 0.2), blurRadius: 10, offset: const Offset(0, 4)),
                  ],
                ),
                child: Row(
                  children: [
                    _buildStatItem('Categories', _categories.length.toString(), Icons.folder_open_rounded),
                    Container(width: 1, height: 30, color: Colors.white24),
                    _buildStatItem('Total Items', _categories.fold(0, (sum, cat) => sum + cat.items.length).toString(), Icons.restaurant_menu_rounded),
                    Container(width: 1, height: 30, color: Colors.white24),
                    _buildStatItem('Active', _categories.fold(0, (sum, cat) => sum + cat.items.where((i) => i.isAvailable).length).toString(), Icons.check_circle_outline_rounded),
                  ],
                ),
              ),
            ),
          Expanded(
            child: _isLoading ? _buildSkeleton() : _buildMenuTab(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.push('/vendor/menu/hours'),
        backgroundColor: AppColors.primary,
        child: const Icon(Icons.access_time_rounded, color: Colors.white),
      ),
    );
  }

  // ── Skeleton ──────────────────────────────────────────────────────

  Widget _buildSkeleton() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: List.generate(3, (_) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _shimmer(180, 20, 8),
          const SizedBox(height: 12),
          ...List.generate(2, (_) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              _shimmer(16, 16, 4),
              const SizedBox(width: 10),
              Expanded(child: _shimmer(double.infinity, 16, 6)),
              const SizedBox(width: 10),
              _shimmer(50, 28, 14),
            ]),
          )),
        ]),
      )),
    );
  }

  Widget _shimmer(double w, double h, double r) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.3, end: 1.0),
      duration: const Duration(milliseconds: 1200),
      curve: Curves.easeInOut,
      builder: (_, v, __) => Opacity(
        opacity: v < 0.65 ? v : 1.3 - v,
        child: Container(width: w, height: h, decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(r))),
      ),
      onEnd: () {},
    );
  }

  // ── Menu Tab ──────────────────────────────────────────────────────

  Widget _buildMenuTab() {
    var filteredCategories = _categories;
    if (_searchQuery.isNotEmpty) {
      filteredCategories = _categories.map((cat) {
        final filteredItems = cat.items.where((item) {
          return item.name.toLowerCase().contains(_searchQuery);
        }).toList();
        return cat.copyWith(items: filteredItems);
      }).where((cat) => cat.items.isNotEmpty).toList();
    }

    if (filteredCategories.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.restaurant_menu_rounded, size: 56, color: Colors.grey.shade300),
          const SizedBox(height: 12),
          Text(_searchQuery.isEmpty ? 'No categories yet' : 'No items match your search', 
            style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
          const SizedBox(height: 6),
          Text(_searchQuery.isEmpty ? 'Tap + to add your first category' : 'Try searching for something else', 
            style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500)),
        ]),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadMenu,
      color: AppColors.primary,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 80),
        itemCount: filteredCategories.length,
        itemBuilder: (_, i) => _buildCategoryCard(filteredCategories[i]),
      ),
    );
  }

  Widget _buildCategoryCard(MenuCategoryModel category) {
    final isExpanded = _expandedCategories[category.id] ?? true;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 3))],
      ),
      child: Column(children: [
        // Category header
        GestureDetector(
          onTap: () => setState(() => _expandedCategories[category.id] = !isExpanded),
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.04),
              borderRadius: BorderRadius.vertical(
                top: const Radius.circular(16),
                bottom: isExpanded ? Radius.zero : const Radius.circular(16),
              ),
            ),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                child: Icon(Icons.restaurant_rounded, size: 16, color: AppColors.primary),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(category.name, style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  Text('${category.items.length} item${category.items.length == 1 ? '' : 's'}',
                    style: GoogleFonts.manrope(fontSize: 11, color: Colors.grey.shade500)),
                ]),
              ),
              // Edit category
              IconButton(
                onPressed: () => _editCategory(category),
                icon: Icon(Icons.edit_rounded, size: 16, color: Colors.grey.shade500),
                visualDensity: VisualDensity.compact,
              ),
              AnimatedRotation(
                turns: isExpanded ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: Icon(Icons.keyboard_arrow_down_rounded, size: 24, color: Colors.grey.shade500),
              ),
            ]),
          ),
        ),
        // Items
        if (isExpanded) ...[
          if (category.items.isEmpty)
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(children: [
                Icon(Icons.info_outline_rounded, size: 16, color: Colors.grey.shade400),
                const SizedBox(width: 8),
                Text('No items yet. Add your first item →', style: GoogleFonts.manrope(fontSize: 13, color: Colors.grey.shade400)),
              ]),
            )
          else
            ...category.items.map((item) => _buildItemRow(item)),
        ],
      ]),
    );
  }

  Widget _buildItemRow(MenuItemModel item) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.grey.shade100))),
      child: Row(children: [
        // Food type dot
        Container(
          width: 16, height: 16,
          decoration: BoxDecoration(
            border: Border.all(color: _foodTypeColor(item.foodType), width: 1.5),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Center(child: Container(width: 8, height: 8, decoration: BoxDecoration(color: _foodTypeColor(item.foodType), shape: BoxShape.circle))),
        ),
        const SizedBox(width: 10),
        // Name + price
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.name, style: GoogleFonts.plusJakartaSans(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: item.isAvailable ? AppColors.textPrimary : Colors.grey.shade400,
              decoration: item.isAvailable ? null : TextDecoration.lineThrough,
            )),
            const SizedBox(height: 2),
            Row(children: [
              Text('₹${item.basePrice.toStringAsFixed(item.basePrice.truncateToDouble() == item.basePrice ? 0 : 2)}',
                style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700, color: item.isAvailable ? AppColors.textPrimary : Colors.grey.shade400)),
              if (!item.isAvailable) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(4)),
                  child: Text('Out of Stock', style: GoogleFonts.manrope(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.red.shade600)),
                ),
              ],
            ]),
          ]),
        ),
        // Toggle switch
        SizedBox(
          width: 52,
          child: Transform.scale(
            scale: 0.8,
            child: Switch.adaptive(
              value: item.isAvailable,
              onChanged: (v) => _toggleItemAvailability(item.id, v),
              activeColor: AppColors.primary,
              activeTrackColor: AppColors.primary.withValues(alpha: 0.3),
              inactiveThumbColor: Colors.grey.shade400,
              inactiveTrackColor: Colors.grey.shade200,
            ),
          ),
        ),
        // Edit
        IconButton(
          onPressed: () async {
            await context.push('/vendor/menu/item-form?id=${item.id}');
            if (mounted) _loadMenu();
          },
          icon: Icon(Icons.edit_rounded, size: 16, color: Colors.grey.shade500),
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
        ),
        // Delete
        IconButton(
          onPressed: () => _deleteItem(item),
          icon: Icon(Icons.delete_outline_rounded, size: 16, color: Colors.red.shade400),
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
        ),
      ]),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: Colors.white, size: 20),
          const SizedBox(height: 4),
          Text(value, style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
          Text(label, style: GoogleFonts.manrope(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.7))),
        ],
      ),
    );
  }
}
