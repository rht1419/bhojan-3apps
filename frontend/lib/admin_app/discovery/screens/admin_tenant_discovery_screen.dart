import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import 'admin_site_management_screen.dart';
import 'admin_vendor_assignment_screen.dart';
import 'admin_discovery_config_screen.dart';
import 'admin_menu_curation_screen.dart';
import 'admin_vendor_visibility_screen.dart';
import 'admin_promotions_screen.dart';
import 'admin_ratings_moderation_screen.dart';
import 'admin_discovery_analytics_screen.dart';

/// Tenant Detail — Discovery Module
/// Entry point from Admin Dashboard → Tenant Detail
/// Tabs: Sites | Vendors | Discovery | Menu | Visibility | Promotions | Ratings | Analytics
class AdminTenantDiscoveryScreen extends StatefulWidget {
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
  State<AdminTenantDiscoveryScreen> createState() => _State();
}

class _State extends State<AdminTenantDiscoveryScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  static const _tabLabels = ['Sites', 'Vendors', 'Discovery', 'Menu', 'Visibility', 'Promos', 'Ratings', 'Analytics'];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: _tabLabels.length, vsync: this, initialIndex: widget.initialTab);
  }

  @override
  void dispose() { _tabs.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (widget.tenantId.isEmpty) {
      return Scaffold(
        backgroundColor: AppColors.neutral,
        appBar: AppBar(
          backgroundColor: AppColors.tertiary,
          iconTheme: const IconThemeData(color: Colors.white),
          title: Text(
            'Discovery',
            style: AppTextStyles.headlineSmall.copyWith(color: Colors.white, fontSize: 18),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'No tenant is selected. Super admins should switch to a tenant (or use an ops admin account scoped to one tenant) before managing discovery, sites, and vendors.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700, height: 1.4),
            ),
          ),
        ),
      );
    }

    return Scaffold(
    backgroundColor: AppColors.neutral,
    appBar: AppBar(
      backgroundColor: AppColors.tertiary,
      iconTheme: const IconThemeData(color: Colors.white),
      title: Text(widget.tenantName, style: AppTextStyles.headlineSmall.copyWith(color: Colors.white, fontSize: 18)),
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
    body: TabBarView(
      controller: _tabs,
      children: [
        AdminSiteManagementScreen(tenantId: widget.tenantId, tenantName: widget.tenantName),
        AdminVendorAssignmentScreen(tenantId: widget.tenantId, tenantName: widget.tenantName),
        AdminDiscoveryConfigScreen(tenantId: widget.tenantId, tenantName: widget.tenantName),
        AdminMenuCurationScreen(tenantId: widget.tenantId, tenantName: widget.tenantName),
        AdminVendorVisibilityScreen(tenantId: widget.tenantId, tenantName: widget.tenantName),
        AdminPromotionsScreen(tenantId: widget.tenantId, tenantName: widget.tenantName),
        AdminRatingsModerationScreen(tenantId: widget.tenantId, tenantName: widget.tenantName),
        AdminDiscoveryAnalyticsScreen(tenantId: widget.tenantId, tenantName: widget.tenantName),
      ],
    ),
  );
  }
}
