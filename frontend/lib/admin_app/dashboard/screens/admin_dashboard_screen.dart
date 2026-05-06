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
import 'package:go_router/go_router.dart';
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
  int _pendingVendorCount = 0;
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
      final vendorsAllFuture = _vendorService.listVendors(status: 'all');
      final vendorsPendingFuture = _vendorService.listVendors(status: 'pending');
      final sessionsFuture = _sessionService.listSessions(isActive: true);

      final now = DateTime.now();
      final fromDate = DateTime(now.year, now.month, now.day).toIso8601String();
      final auditFuture = _auditService.getLogs(
        page: 1,
        limit: 100,
        fromDate: fromDate,
      );

      final results = await Future.wait([
        vendorsAllFuture,
        vendorsPendingFuture,
        sessionsFuture,
        auditFuture,
      ]);

      final vendors = results[0] as List;
      final pending = results[1] as List;
      final sessions = results[2] as List;
      final audit = results[3] as AuditLogsResponse;

      if (!mounted) return;
      setState(() {
        _vendorCount = vendors.length;
        _pendingVendorCount = pending.length;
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
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    const primaryGreen = Color(0xFF1B4332);
    const accentGreen = Color(0xFF95D5B2);

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F7),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: const Icon(Icons.menu, color: primaryGreen),
        title: const Text(
          'BHOJAN ADMIN',
          style: TextStyle(color: primaryGreen, fontWeight: FontWeight.bold, fontSize: 16, letterSpacing: 1.2),
        ),
        actions: [
          IconButton(
            onPressed: () {},
            icon: const Icon(Icons.account_circle_outlined, color: primaryGreen),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDashboardData,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          children: [
            // --- HERO SECTION ---
            const Text(
              'System Health',
              style: TextStyle(
                color: primaryGreen,
                fontSize: 28,
                fontWeight: FontWeight.w900,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 16),

            // --- SYSTEM ACTIVITY TRENDS ---
            _buildActivityCard(primaryGreen, accentGreen),
            const SizedBox(height: 16),

            // --- PENDING APPROVALS ---
            _buildAnalyticsCard(
              title: 'PENDING APPROVALS',
              value: _loading ? '...' : _pendingVendorCount.toString(),
              subtitle: 'Vendors awaiting registration',
              progress: _pendingVendorCount > 0 ? 0.4 : 0.0, // Visual only
              color: primaryGreen,
            ),
            const SizedBox(height: 12),

            // --- ACTIVE SESSIONS ---
            _buildAnalyticsCard(
              title: 'ACTIVE SESSIONS',
              value: _loading ? '...' : _activeSessionCount.toString(),
              subtitle: 'Concurrent users',
              progress: 0.65, // Arbitrary visual
              color: accentGreen,
            ),
            
            const SizedBox(height: 24),
            
            // --- MODULES HEADER ---
            Row(
              children: [
                const Text(
                  'Quick Actions',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: primaryGreen),
                ),
                const Spacer(),
                if (_loading) const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ),
            const SizedBox(height: 12),

            // --- MODULES GRID (Restored to 3-column) ---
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
                const ModuleCard(title: 'Live Orders', icon: Icons.shutter_speed, route: '/admin/live-orders'),
                const ModuleCard(title: 'Broadcasts', icon: Icons.campaign, route: '/admin/broadcasts'),
                const ModuleCard(title: 'Notif Analytics', icon: Icons.bar_chart, route: '/admin/notif-analytics'),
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
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityCard(Color primaryGreen, Color accentGreen) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('System\nActivity', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, height: 1.2)),
                  const SizedBox(height: 4),
                  Text('Actions recorded today: $_auditTodayCount', style: TextStyle(color: Colors.grey.shade500, fontSize: 11)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFD8F3DC),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text('REAL\nTIME', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF2D6A4F), fontSize: 9, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Placeholder for chart using Bars
          SizedBox(
            height: 80,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _bar(40, Colors.grey.shade200),
                _bar(60, Colors.grey.shade200),
                _bar(50, Colors.grey.shade200),
                _bar(_auditTodayCount > 100 ? 80 : 30, Colors.grey.shade200),
                _bar(_auditTodayCount > 50 ? 60 : 20, Colors.grey.shade200),
                _bar(55, accentGreen.withOpacity(0.4)),
                _bar(_auditTodayCount > 0 ? 80 : 5, primaryGreen),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bar(double height, Color color) => Container(
    width: 24,
    height: height,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4)),
  );

  Widget _buildAnalyticsCard({
    required String title,
    required String value,
    required String subtitle,
    required double progress,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10)],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(color: Colors.grey.shade500, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
                const SizedBox(height: 4),
                Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                Text(subtitle, style: TextStyle(color: Colors.grey.shade400, fontSize: 10)),
              ],
            ),
          ),
          SizedBox(
            width: 44,
            height: 44,
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 6,
              backgroundColor: Colors.grey.shade100,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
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
