import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/providers/admin_auth_provider.dart';
import '../features/auth/screens/admin_login_screen.dart';
import '../features/auth/screens/admin_verify_otp_screen.dart';
import '../features/auth/screens/admin_role_selection_screen.dart';
import '../features/auth/screens/admin_sso_loading_screen.dart';
import '../features/auth/screens/admin_sso_error_screen.dart';
import '../features/dashboard/screens/admin_shell_screen.dart';
import '../features/dashboard/screens/admin_dashboard_screen.dart';
import '../features/tenants/screens/admin_tenant_switch_screen.dart';
import '../features/tenants/screens/admin_analytics_screen.dart';
import '../features/vendors/screens/admin_vendor_list_screen.dart';
import '../features/vendors/screens/admin_vendor_detail_screen.dart';
import '../features/vendors/screens/admin_create_vendor_screen.dart';
import '../features/employees/screens/admin_bulk_upload_screen.dart';
import '../features/employees/screens/admin_employee_offboard_screen.dart';
import '../features/delegation/screens/admin_delegation_screen.dart';
import '../features/audit/screens/admin_audit_logs_screen.dart';
import '../features/sessions/screens/admin_active_sessions_screen.dart';
import '../features/sessions/screens/admin_session_expired_screen.dart';
import '../features/permissions/screens/admin_permission_matrix_screen.dart';
import '../features/profile/screens/admin_profile_screen.dart';
import '../features/orders/screens/admin_live_orders_screen.dart';
import '../features/orders/screens/admin_order_detail_screen.dart';
import '../features/broadcasts/screens/admin_broadcast_history_screen.dart';
import '../features/broadcasts/screens/admin_broadcast_composer_screen.dart';
import '../features/analytics/screens/admin_notif_analytics_screen.dart';
import '../features/discovery/screens/admin_tenant_discovery_screen.dart';

final _publicRoutes = [
  '/login',
  '/verify-otp',
  '/sso-loading',
  '/sso-error',
  '/session-expired',
];

final routerProvider = Provider<GoRouter>((ref) {
  final listenable = ref.watch(adminAuthListenableProvider);

  return GoRouter(
    initialLocation: '/dashboard',
    refreshListenable: listenable,
    debugLogDiagnostics: true,
    redirect: (context, state) {
      final authState = ref.read(adminAuthNotifierProvider);
      final isAuth = authState.isAuthenticated;
      final isPublic = _publicRoutes.any((p) => state.matchedLocation.startsWith(p));
      
      debugPrint('[ADMIN-ROUTER] redirect matchedLocation=${state.matchedLocation} isAuth=$isAuth isPublic=$isPublic status=${authState.status}');

      if (!isAuth && !isPublic) {
        debugPrint('[ADMIN-ROUTER] Redirecting to /login');
        return '/login';
      }
      if (isAuth && isPublic) {
        debugPrint('[ADMIN-ROUTER] Redirecting to /dashboard');
        return '/dashboard';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const AdminLoginScreen()),
      GoRoute(path: '/verify-otp', builder: (_, __) => const AdminVerifyOtpScreen()),
      GoRoute(path: '/role-selection', builder: (_, __) => const AdminRoleSelectionScreen()),
      GoRoute(path: '/sso-loading', builder: (_, __) => const AdminSsoLoadingScreen()),
      GoRoute(path: '/sso-error', builder: (_, __) => const AdminSsoErrorScreen()),
      GoRoute(path: '/session-expired', builder: (_, __) => const AdminSessionExpiredScreen()),

      ShellRoute(
        builder: (context, state, child) => AdminShellScreen(child: child),
        routes: [
          GoRoute(path: '/dashboard', builder: (_, __) => const AdminDashboardScreen()),
          GoRoute(path: '/vendors', builder: (_, __) => const AdminVendorListScreen()),
          GoRoute(path: '/logs', builder: (_, __) => const AdminAuditLogsScreen()),
          GoRoute(path: '/profile', builder: (_, __) => const AdminProfileScreen()),
          GoRoute(path: '/live-orders', builder: (_, __) => const AdminLiveOrdersScreen()),
          GoRoute(
            path: '/orders/:id',
            builder: (context, state) => AdminOrderDetailScreen(orderId: state.pathParameters['id']!),
          ),
          GoRoute(path: '/broadcasts', builder: (_, __) => const AdminBroadcastHistoryScreen()),
          GoRoute(path: '/broadcasts/new', builder: (_, __) => const AdminBroadcastComposerScreen()),
          GoRoute(path: '/notif-analytics', builder: (_, __) => const AdminNotifAnalyticsScreen()),
        ],
      ),

      GoRoute(path: '/switch-tenant', builder: (_, __) => const AdminTenantSwitchScreen()),
      GoRoute(path: '/analytics', builder: (_, __) => const AdminAnalyticsScreen()),
      GoRoute(path: '/employees/upload', builder: (_, __) => const AdminBulkUploadScreen()),
      GoRoute(path: '/employees/offboard', builder: (_, __) => const AdminEmployeeOffboardScreen()),
      GoRoute(path: '/delegation', builder: (_, __) => const AdminDelegationScreen()),
      GoRoute(path: '/sessions', builder: (_, __) => const AdminActiveSessionsScreen()),
      GoRoute(path: '/permissions', builder: (_, __) => const AdminPermissionMatrixScreen()),
      GoRoute(path: '/vendors/create', builder: (_, __) => const AdminCreateVendorScreen()),
      GoRoute(
        path: '/tenant-discovery',
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return AdminTenantDiscoveryScreen(
            tenantId: extra['tenantId'] as String? ?? '',
            tenantName: extra['tenantName'] as String? ?? 'Tenant',
            initialTab: extra['tab'] as int? ?? 0,
          );
        },
      ),
      GoRoute(
        path: '/vendors/detail',
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return AdminVendorDetailScreen(
            vendorId: extra['vendorId'] as String? ?? '',
            vendorName: extra['vendorName'] as String?,
          );
        },
      ),
    ],
  );
});

final adminAuthListenableProvider = Provider<ValueNotifier<AdminAuthState>>((ref) {
  final notifier = ValueNotifier<AdminAuthState>(ref.read(adminAuthNotifierProvider));
  ref.listen<AdminAuthState>(adminAuthNotifierProvider, (_, next) {
    notifier.value = next;
  });
  return notifier;
});



