import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/interceptors/auth_interceptor.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../auth/providers/admin_auth_provider.dart';
import '../../../features/auth/models/tenant_model.dart';
import 'admin_site_management_screen.dart';
import 'admin_vendor_assignment_screen.dart';
import 'admin_discovery_config_screen.dart';
import 'admin_menu_curation_screen.dart';
import 'admin_vendor_visibility_screen.dart';
import 'admin_promotions_screen.dart';
import 'admin_ratings_moderation_screen.dart';
import 'admin_discovery_analytics_screen.dart';

class AdminTenantDiscoveryScreen extends ConsumerStatefulWidget {
  final String tenantId;
  final String tenantName;
  final int initialTab;

  const AdminTenantDiscoveryScreen({
    super.key,
    required this.tenantId,
    required this.tenantName,
    this.initialTab = 0,
  });

  @override
  ConsumerState<AdminTenantDiscoveryScreen> createState() => _AdminTenantDiscoveryScreenState();
}

class _AdminTenantDiscoveryScreenState extends ConsumerState<AdminTenantDiscoveryScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late String _currentTenantId;
  late String _currentTenantName;
  List<TenantModel> _tenants = [];
  bool _loadingTenants = false;

  static const _tabLabels = ['Sites', 'Vendors', 'Discovery', 'Menu', 'Visibility', 'Promos', 'Ratings', 'Analytics'];

  @override
  void initState() {
    super.initState();
    _currentTenantId = widget.tenantId;
    _currentTenantName = widget.tenantName;
    _tabs = TabController(length: _tabLabels.length, vsync: this, initialIndex: widget.initialTab);
    
    // Defer the fetch to after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final role = ref.read(adminAuthNotifierProvider).profile?.role;
      if (role == 'SUPER_ADMIN' || role == 'TECH_ADMIN') {
        _fetchTenants();
      }
    });
  }

  Future<void> _fetchTenants() async {
    setState(() => _loadingTenants = true);
    try {
      final api = ApiClient();
      api.dio.interceptors.add(AuthInterceptor(StorageService.instance, api.dio));
      final res = await api.get('/tenants');
      final list = (res.data['data'] as List)
          .map((e) => TenantModel.fromJson(e))
          .toList();
      setState(() {
        _tenants = list;
        _loadingTenants = false;
        // If we matched by ID, update the name to the real one from list
        final match = list.where((t) => t.id == _currentTenantId);
        if (match.isNotEmpty) _currentTenantName = match.first.name;
      });
    } catch (e) {
      setState(() => _loadingTenants = false);
    }
  }

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  bool _switching = false;

  @override
  Widget build(BuildContext context) {
    if (_currentTenantId.isEmpty) {
      return Scaffold(
        backgroundColor: AppColors.neutral,
        appBar: AppBar(
          backgroundColor: AppColors.tertiary,
          iconTheme: const IconThemeData(color: Colors.white),
          title: const Text('Discovery', style: TextStyle(color: Colors.white, fontSize: 18)),
        ),
        body: const Center(child: Text('No tenant selected.')),
      );
    }

    final isSuper = ref.watch(adminAuthNotifierProvider).profile?.role == 'SUPER_ADMIN';

    return Scaffold(
    backgroundColor: AppColors.neutral,
    appBar: AppBar(
      backgroundColor: AppColors.tertiary,
      iconTheme: const IconThemeData(color: Colors.white),
      title: isSuper ? _buildTenantSelector() : Text(_currentTenantName, style: const TextStyle(color: Colors.white, fontSize: 18)),
      centerTitle: true,
      bottom: TabBar(
        controller: _tabs,
        isScrollable: true,
        indicatorColor: AppColors.secondary,
        indicatorWeight: 3,
        labelColor: Colors.white,
        unselectedLabelColor: Colors.white60,
        labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
        tabAlignment: TabAlignment.start,
        tabs: _tabLabels.map((l) => Tab(text: l)).toList(),
      ),
    ),
    body: Stack(
      children: [
        TabBarView(
          key: ValueKey(_currentTenantId), // Forces refresh of all tabs on switch
          controller: _tabs,
          children: [
            AdminSiteManagementScreen(tenantId: _currentTenantId, tenantName: _currentTenantName),
            AdminVendorAssignmentScreen(tenantId: _currentTenantId, tenantName: _currentTenantName),
            AdminDiscoveryConfigScreen(tenantId: _currentTenantId, tenantName: _currentTenantName),
            AdminMenuCurationScreen(tenantId: _currentTenantId, tenantName: _currentTenantName),
            AdminVendorVisibilityScreen(tenantId: _currentTenantId, tenantName: _currentTenantName),
            AdminPromotionsScreen(tenantId: _currentTenantId, tenantName: _currentTenantName),
            AdminRatingsModerationScreen(tenantId: _currentTenantId, tenantName: _currentTenantName),
            AdminDiscoveryAnalyticsScreen(tenantId: _currentTenantId, tenantName: _currentTenantName),
          ],
        ),
        if (_switching)
          Container(
            color: Colors.black.withOpacity(0.3),
            child: const Center(
              child: Card(
                elevation: 4,
                child: Padding(
                  padding: EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: AppColors.primary),
                      SizedBox(height: 16),
                      Text('Switching tenant...', style: TextStyle(fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
  }

  Widget _buildTenantSelector() {
    if (_loadingTenants && _tenants.isEmpty) {
      return const SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
      );
    }

    // Defensive check: Ensure _currentTenantId exists in items
    final hasCurrent = _tenants.any((t) => t.id == _currentTenantId);
    final displayItems = List<TenantModel>.from(_tenants);
    if (!hasCurrent && _currentTenantId.isNotEmpty) {
      displayItems.add(TenantModel(id: _currentTenantId, name: _currentTenantName, companyCode: '', hasActiveCafeteria: true));
    }

    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: _currentTenantId,
        dropdownColor: AppColors.tertiary,
        icon: const Icon(Icons.arrow_drop_down, color: Colors.white70),
        selectedItemBuilder: (context) {
          return displayItems.map((t) {
            return Center(
              child: Text(
                t.name,
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
            );
          }).toList();
        },
        items: displayItems.map((t) {
          return DropdownMenuItem(
            value: t.id,
            child: Text(
              t.name,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
            ),
          );
        }).toList(),
        onChanged: (id) async {
          if (id != null && id != _currentTenantId) {
            final t = displayItems.firstWhere((element) => element.id == id);
            setState(() => _switching = true);
            
            // Artificial delay to show the loading screen and ensure clean tab teardown
            await Future.delayed(const Duration(milliseconds: 600));
            
            if (mounted) {
              setState(() {
                _currentTenantId = id;
                _currentTenantName = t.name;
                _switching = false;
              });
            }
          }
        },
      ),
    );
  }

  void _showTenantPicker() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => ListView.builder(
        itemCount: _tenants.length,
        itemBuilder: (c, i) {
          final t = _tenants[i];
          return ListTile(
            title: Text(t.name),
            selected: t.id == _currentTenantId,
            trailing: t.id == _currentTenantId ? const Icon(Icons.check, color: AppColors.primary) : null,
            onTap: () {
              setState(() {
                _currentTenantId = t.id;
                _currentTenantName = t.name;
              });
              Navigator.pop(ctx);
            },
          );
        },
      ),
    );
  }
}

