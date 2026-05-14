import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/providers/vendor_auth_provider.dart';
import '../features/auth/screens/vendor_welcome_screen.dart';
import '../features/auth/screens/vendor_register_screen.dart';
import '../features/auth/screens/vendor_verify_phone_screen.dart';
import '../features/auth/screens/vendor_registration_status_screen.dart';
import '../features/auth/screens/vendor_activate_screen.dart';
import '../features/auth/screens/vendor_login_screen.dart';
import '../features/auth/screens/vendor_pending_screen.dart';
import '../features/auth/screens/vendor_loading_screen.dart';
import '../features/auth/screens/vendor_session_expired_screen.dart';

import '../features/dashboard/screens/vendor_dashboard_screen.dart';
import '../features/dashboard/screens/vendor_access_denied_screen.dart';
import '../features/dashboard/screens/vendor_search_screen.dart';
import '../features/dashboard/screens/vendor_menu_management_screen.dart';
import '../features/dashboard/screens/vendor_item_form_screen.dart';
import '../features/dashboard/screens/vendor_operating_hours_screen.dart';

import '../features/orders/screens/vendor_orders_screen.dart';
import '../features/orders/screens/vendor_bulk_orders_screen.dart';
import '../features/orders/screens/vendor_order_detail_screen.dart';

import '../features/kitchen/screens/vendor_kitchen_screen.dart';
import '../features/kitchen/screens/vendor_batch_summary_screen.dart';
import '../features/kitchen/screens/vendor_kitchen_pairing_screen.dart';
import '../features/kitchen/screens/vendor_kitchen_display_screen.dart';

import '../features/subscriptions/screens/vendor_subscriptions_screen.dart';

import '../features/settings/screens/vendor_notification_settings_screen.dart';
import '../features/settings/screens/vendor_order_limits_screen.dart';

import '../features/profile/screens/vendor_profile_screen.dart';
import '../features/profile/screens/vendor_edit_profile_screen.dart';
import '../features/profile/screens/vendor_ratings_screen.dart';
import '../features/profile/screens/vendor_promotions_screen.dart';

import '../features/shared/widgets/vendor_shell_screen.dart';

const _publicVendorRoutes = [
  '/welcome',
  '/login',
  '/register',
  '/verify-phone',
  '/activate',
  '/loading',
  '/session-expired',
  '/access-denied',
];

bool _isPublicVendorRoute(String location) {
  return _publicVendorRoutes.any((route) => location.startsWith(route));
}

final _vendorAuthListenableProvider = Provider<ValueNotifier<VendorAuthState>>((ref) {
  final notifier = ValueNotifier<VendorAuthState>(ref.read(vendorAuthNotifierProvider));
  ref.listen<VendorAuthState>(vendorAuthNotifierProvider, (_, next) {
    notifier.value = next;
  });
  return notifier;
});

final routerProvider = Provider<GoRouter>((ref) {
  final authNotifier = ref.watch(_vendorAuthListenableProvider);

  return GoRouter(
    initialLocation: '/welcome',
    refreshListenable: authNotifier,
    redirect: (context, state) {
      final authState = ref.read(vendorAuthNotifierProvider);
      final isPublic = _isPublicVendorRoute(state.matchedLocation);

      if (authState.status == VendorAuthStatus.initial ||
          authState.status == VendorAuthStatus.loading) {
        return null;
      }

      final isAuth = authState.status == VendorAuthStatus.authenticated;

      if (isAuth) {
        if (state.matchedLocation == '/welcome' ||
            state.matchedLocation == '/login' ||
            state.matchedLocation == '/register') {
          return '/dashboard';
        }
        return null;
      }

      if (!isAuth && !isPublic) {
        return '/welcome';
      }

      return null;
    },
    routes: [
      GoRoute(
          path: '/welcome',
          builder: (_, __) => const VendorWelcomeScreen()),
      GoRoute(
          path: '/login', builder: (_, __) => const VendorLoginScreen()),
      GoRoute(
          path: '/register',
          builder: (_, __) => const VendorRegisterScreen()),
      GoRoute(
        path: '/verify-phone',
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return VendorVerifyPhoneScreen(
            phone: extra['phone'] as String? ?? '',
            nextRoute: extra['nextRoute'] as String? ?? '/dashboard',
          );
        },
      ),
      GoRoute(
          path: '/registration-status',
          builder: (_, __) => const VendorRegistrationStatusScreen()),
      GoRoute(
        path: '/activate',
        builder: (_, state) {
          final token = state.uri.queryParameters['token'] ??
              state.uri.queryParameters['activation_token'];
          return VendorActivateScreen(activationToken: token);
        },
      ),
      GoRoute(
        path: '/pending',
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return VendorPendingScreen(
            reason: extra?['reason'] as String?,
            errorCode: extra?['errorCode'] as String?,
          );
        },
      ),
      GoRoute(
          path: '/loading',
          builder: (_, __) => const VendorLoadingScreen()),
      GoRoute(
          path: '/session-expired',
          builder: (_, __) => const VendorSessionExpiredScreen()),
      GoRoute(
          path: '/access-denied',
          builder: (_, __) => const VendorAccessDeniedScreen()),
      GoRoute(
          path: '/orders',
          builder: (_, __) => const VendorOrdersScreen()),
      GoRoute(
          path: '/orders/:id',
          builder: (context, state) => VendorOrderDetailScreen(orderId: state.pathParameters['id']!)),
      GoRoute(
          path: '/bulk-orders',
          builder: (_, __) => const VendorBulkOrdersScreen()),
      GoRoute(
          path: '/kitchen',
          builder: (_, state) => VendorKitchenScreen(
            filterItem: state.uri.queryParameters['filter'],
          )),
      GoRoute(
          path: '/kitchen/batch',
          builder: (_, __) => const VendorBatchSummaryScreen()),
      GoRoute(
          path: '/kitchen/pairing',
          builder: (_, __) => const VendorKitchenPairingScreen()),
      GoRoute(
          path: '/kitchen/display',
          builder: (_, __) => const VendorKitchenDisplayScreen()),
      GoRoute(
          path: '/subscriptions',
          builder: (_, __) => const VendorSubscriptionsScreen()),
      GoRoute(
          path: '/operating-hours',
          builder: (_, __) => const VendorOperatingHoursScreen()),
      GoRoute(
          path: '/item-form',
          builder: (_, state) {
            final extra = state.extra as Map<String, dynamic>?;
            return VendorItemFormScreen(
              itemId: extra?['itemId'] as String?,
            );
          }),
      ShellRoute(
        builder: (context, state, child) => VendorShellScreen(child: child),
        routes: [
          GoRoute(
              path: '/dashboard',
              builder: (_, __) => const VendorDashboardScreen()),
          GoRoute(
            path: '/menu-management',
            builder: (_, __) => const VendorMenuManagementScreen(),
          ),
          GoRoute(
              path: '/search',
              builder: (_, __) => const VendorSearchScreen()),
          GoRoute(
              path: '/ratings',
              builder: (_, __) => const VendorRatingsScreen()),
          GoRoute(
              path: '/promotions',
              builder: (_, __) => const VendorPromotionsScreen()),
          GoRoute(
              path: '/profile',
              builder: (_, __) => const VendorProfileScreen()),
          GoRoute(
              path: '/profile/edit',
              builder: (_, __) => const VendorEditProfileScreen()),
          GoRoute(
              path: '/settings/order-limits',
              builder: (_, __) => const VendorOrderLimitsScreen()),
          GoRoute(
              path: '/settings/notifications',
              builder: (_, __) => const VendorNotificationSettingsScreen()),
        ],
      ),
    ],
  );
});

