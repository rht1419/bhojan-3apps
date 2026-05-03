import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/interceptors/auth_interceptor.dart';
import '../../../../core/api/interceptors/error_interceptor.dart';
import '../../../../core/utils/storage_service.dart';
import '../../auth/providers/admin_auth_provider.dart';
import '../../audit/services/admin_audit_service.dart';
import '../../sessions/services/admin_session_service.dart';
import '../../vendors/services/admin_vendor_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import 'widgets/dashboard_shared_components.dart';

class AdminDashboardScreen extends ConsumerStatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  ConsumerState<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends ConsumerState<AdminDashboardScreen> {
  late final AdminVendorService _vendorService;
  late final AdminSessionService _sessionService;
  late final AdminAuditService _auditService;

  bool _loading = true;
  int _vendorCount = 0;
  int _activeSessionCount = 0;
  int _auditTodayCount = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    final storage = StorageService.instance;
    final api = ApiClient();
    api.dio.interceptors.add(AuthInterceptor(storage, api.dio));
    api.dio.interceptors.add(ErrorInterceptor());
    _vendorService = AdminVendorService(api);
    _sessionService = AdminSessionService(api);
    _auditService = AdminAuditService(api);
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final vendorsFuture = _vendorService.listVendors(status: 'all');
      final sessionsFuture = _sessionService.listSessions(isActive: true);

      final now = DateTime.now();
      final fromDate = DateTime(now.year, now.month, now.day).toIso8601String();
      final auditFuture = _auditService.getLogs(
        page: 1,
        limit: 100,
        fromDate: fromDate,
      );

      final results = await Future.wait([
        vendorsFuture,
        sessionsFuture,
        auditFuture,
      ]);

      final vendors = results[0] as List;
      final sessions = results[1] as List;
      final audit = results[2] as AuditLogsResponse;

      if (!mounted) return;
      setState(() {
        _vendorCount = vendors.length;
        _activeSessionCount = sessions.length;
        _auditTodayCount = audit.logs.length;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(adminAuthNotifierProvider);
    final profile = authState.profile;

    if (profile == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.tertiary,
        title: Row(
          children: [
            const Icon(Icons.restaurant_menu, color: Colors.white, size: 24),
            const SizedBox(width: 8),
            Text('Dashboard', style: AppTextStyles.headlineSmall.copyWith(color: Colors.white)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: CircleAvatar(
              backgroundColor: Colors.white24,
              radius: 16,
              child: Text(
                _getInitials(profile.role),
                style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDashboardData,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    profile.role.replaceAll('_', ' '),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: _loading ? null : _loadDashboardData,
                  icon: const Icon(Icons.refresh),
                  tooltip: 'Refresh',
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_error != null)
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'Failed to load dashboard data: $_error',
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            if (_loading) const LinearProgressIndicator(),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.35,
              children: [
                StatCard(
                  title: 'TOTAL VENDORS',
                  value: _loading ? '...' : '$_vendorCount',
                  icon: Icons.store,
                  isPrimary: true,
                ),
                StatCard(
                  title: 'ACTIVE SESSIONS',
                  value: _loading ? '...' : '$_activeSessionCount',
                  icon: Icons.devices,
                  isPrimary: true,
                ),
                StatCard(
                  title: 'AUDIT EVENTS',
                  value: _loading ? '...' : '$_auditTodayCount',
                  suffix: 'Today',
                  icon: Icons.history_edu,
                ),
                StatCard(
                  title: 'MY ROLE',
                  value: _getInitials(profile.role),
                  icon: Icons.admin_panel_settings,
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'Modules',
              style: AppTextStyles.headlineMedium.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.9,
              children: [
                const ModuleCard(title: 'Audit Logs', icon: Icons.history_edu, route: '/admin/audit'),
                ModuleCard(
                  title: 'Vendors',
                  icon: Icons.store,
                  route: profile.role == 'TECH_ADMIN' ? null : '/admin/vendors',
                  isLocked: profile.role == 'TECH_ADMIN',
                ),
                ModuleCard(
                  title: 'Bulk Upload',
                  icon: Icons.cloud_upload,
                  route: profile.role == 'TECH_ADMIN' ? null : '/admin/employees/upload',
                  isLocked: profile.role == 'TECH_ADMIN',
                ),
                ModuleCard(
                  title: 'Delegation',
                  icon: Icons.manage_accounts,
                  route: profile.role == 'TECH_ADMIN' ? null : '/admin/delegation',
                  isLocked: profile.role == 'TECH_ADMIN',
                ),
                const ModuleCard(title: 'Sessions', icon: Icons.devices, route: '/admin/sessions'),
                const ModuleCard(title: 'Permissions', icon: Icons.vpn_key, route: '/admin/permissions'),
                ModuleCard(
                  title: 'Discovery',
                  icon: Icons.explore,
                  route: (profile.tenantId != null && profile.tenantId!.isNotEmpty)
                      ? '/admin/tenant-discovery'
                      : '/admin/switch-tenant',
                  extra: (profile.tenantId != null && profile.tenantId!.isNotEmpty)
                      ? {
                          'tenantId': profile.tenantId!,
                          'tenantName': 'Tenant',
                          'tab': 0,
                        }
                      : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _getInitials(String role) {
    if (role == 'SUPER_ADMIN') return 'SA';
    if (role == 'OPS_ADMIN') return 'OA';
    if (role == 'TECH_ADMIN') return 'TA';
    return 'AD';
  }
}
