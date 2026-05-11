import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/providers/auth_provider.dart';
import '../features/auth/screens/welcome_screen.dart';
import '../features/auth/screens/onboarding_carousel_screen.dart';
import '../features/auth/screens/sign_up_type_screen.dart';
import '../features/auth/screens/guest_register_screen.dart';
import '../features/auth/screens/employee_register_screen.dart';
import '../features/auth/screens/tenant_selection_screen.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/login_password_screen.dart';
import '../features/auth/screens/otp_screen.dart';
import '../features/auth/screens/sso_email_screen.dart';
import '../features/auth/screens/sso_loading_screen.dart';
import '../features/auth/screens/sso_callback_screen.dart';
import '../features/auth/screens/sso_error_screen.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/profile/screens/edit_profile_screen.dart';
import '../features/profile/screens/forgot_password_screen.dart';
import '../features/profile/screens/change_contact_screen.dart';
import '../features/profile/screens/upgrade_to_employee_screen.dart';
import '../features/profile/screens/delete_account_screen.dart';
import '../features/discovery/screens/location_selection_screen.dart';
import '../features/discovery/screens/vendor_home_screen.dart';
import '../features/discovery/screens/vendor_menu_screen.dart';
import '../features/discovery/screens/search_screen.dart';
import '../features/discovery/screens/favourites_screen.dart';
import '../features/discovery/screens/rate_order_screen.dart';
import '../features/discovery/screens/my_reviews_screen.dart';
import '../features/discovery/providers/location_provider.dart';
import '../features/cart/screens/cart_screen.dart';
import '../features/cart/screens/checkout_screen.dart';
import '../features/cart/screens/order_confirmation_screen.dart';
import '../features/orders/screens/order_tracker_screen.dart';
import '../features/orders/screens/order_detail_screen.dart';
import '../features/orders/screens/orders_list_screen.dart';
import '../features/orders/screens/recurring_order_setup_screen.dart';
import '../features/orders/screens/recurring_orders_list_screen.dart';
import '../features/orders/screens/recurring_order_detail_screen.dart';
import '../features/notifications/screens/notification_history_screen.dart';
import '../features/notifications/screens/notification_preferences_screen.dart';

// ── Vendor App Imports ──────────────────────────────────────────────
import '../vendor_app/auth/screens/vendor_welcome_screen.dart';
import '../vendor_app/features/orders/screens/vendor_orders_screen.dart';
import '../vendor_app/features/orders/screens/vendor_bulk_orders_screen.dart';
import '../vendor_app/features/orders/screens/vendor_order_detail_screen.dart';
import '../vendor_app/features/kitchen/screens/vendor_kitchen_screen.dart';
import '../vendor_app/features/kitchen/screens/vendor_batch_summary_screen.dart';
import '../vendor_app/features/subscriptions/screens/vendor_subscriptions_screen.dart';
import '../vendor_app/features/settings/screens/vendor_notification_settings_screen.dart';
import '../vendor_app/features/kitchen/screens/vendor_kitchen_pairing_screen.dart';
import '../vendor_app/features/kitchen/screens/vendor_kitchen_display_screen.dart';
import '../vendor_app/features/settings/screens/vendor_order_limits_screen.dart';
import '../vendor_app/auth/screens/vendor_register_screen.dart';
import '../admin_app/features/orders/screens/admin_live_orders_screen.dart';
import '../admin_app/features/orders/screens/admin_order_detail_screen.dart';
import '../admin_app/features/broadcasts/screens/admin_broadcast_composer_screen.dart';
import '../admin_app/features/broadcasts/screens/admin_broadcast_history_screen.dart';
import '../admin_app/features/analytics/screens/admin_notif_analytics_screen.dart';
import '../vendor_app/auth/screens/vendor_verify_phone_screen.dart';
import '../vendor_app/auth/screens/vendor_registration_status_screen.dart';
import '../vendor_app/auth/screens/vendor_activate_screen.dart';
import '../vendor_app/auth/screens/vendor_login_screen.dart';
import '../vendor_app/auth/screens/vendor_pending_screen.dart';
import '../vendor_app/auth/screens/vendor_loading_screen.dart';
import '../vendor_app/auth/screens/vendor_session_expired_screen.dart';
import '../vendor_app/profile/screens/vendor_profile_screen.dart';
import '../vendor_app/profile/screens/vendor_edit_profile_screen.dart';
import '../vendor_app/dashboard/screens/vendor_dashboard_screen.dart';
import '../vendor_app/dashboard/screens/vendor_access_denied_screen.dart';
import '../vendor_app/dashboard/screens/vendor_search_screen.dart';
import '../vendor_app/dashboard/screens/vendor_menu_management_screen.dart';
import '../vendor_app/dashboard/screens/vendor_item_form_screen.dart';
import '../vendor_app/dashboard/screens/vendor_operating_hours_screen.dart';
import '../vendor_app/profile/screens/vendor_ratings_screen.dart';
import '../vendor_app/profile/screens/vendor_promotions_screen.dart';
import '../vendor_app/shared/widgets/vendor_shell_screen.dart';

// ── Admin App Imports ───────────────────────────────────────────────
import '../admin_app/auth/screens/admin_login_screen.dart';
import '../admin_app/auth/screens/admin_verify_otp_screen.dart';
import '../admin_app/auth/screens/admin_role_selection_screen.dart';
import '../admin_app/auth/screens/admin_sso_loading_screen.dart';
import '../admin_app/auth/screens/admin_sso_error_screen.dart';
import '../admin_app/dashboard/screens/admin_shell_screen.dart';
import '../admin_app/dashboard/screens/admin_dashboard_screen.dart';
import '../admin_app/tenants/screens/admin_tenant_switch_screen.dart';
import '../admin_app/tenants/screens/admin_analytics_screen.dart';
import '../admin_app/vendors/screens/admin_vendor_list_screen.dart';
import '../admin_app/employees/screens/admin_bulk_upload_screen.dart';
import '../admin_app/delegation/screens/admin_delegation_screen.dart';
import '../admin_app/audit/screens/admin_audit_logs_screen.dart';
import '../admin_app/sessions/screens/admin_active_sessions_screen.dart';
import '../admin_app/sessions/screens/admin_session_expired_screen.dart';
import '../admin_app/permissions/screens/admin_permission_matrix_screen.dart';
import '../admin_app/vendors/screens/admin_create_vendor_screen.dart';
import '../admin_app/vendors/screens/admin_vendor_detail_screen.dart';
import '../admin_app/employees/screens/admin_employee_offboard_screen.dart';
import '../admin_app/profile/screens/admin_profile_screen.dart';
import '../admin_app/discovery/screens/admin_tenant_discovery_screen.dart';

/// Routes that unauthenticated users are allowed to visit.
const _publicPrefixes = [
  '/welcome', '/carousel', '/login-otp', '/login-password', '/register', '/tenant-select',
  '/sign-up-type', '/verify-otp', '/forgot-password',
  '/sso', '/sso-loading', '/sso-callback', '/sso-error',
  // Location selection (accessible after auth)
  '/location-select',
  // Vendor public routes
  '/vendor/welcome', '/vendor/register', '/vendor/verify-phone',
  '/vendor/registration-status', '/vendor/activate', '/vendor/login',
  '/vendor/pending', '/vendor/session-expired', '/vendor/access-denied',
  // Admin public routes
  '/admin/login', '/admin/verify-otp', '/admin/sso-loading', '/admin/sso-error',
  '/admin/session-expired',
];

bool _isPublicRoute(String location) {
  return _publicPrefixes.any((p) => location.startsWith(p));
}

bool _needsSavedOfficeLocation(String location) {
  return location == '/home' ||
      location == '/search' ||
      location == '/favourites' ||
      location.startsWith('/vendor-menu');
}

// ── Router Provider ─────────────────────────────────────────────────

final _authListenableProvider = Provider<ValueNotifier<AuthState>>((ref) {
  final notifier = ValueNotifier<AuthState>(ref.read(authNotifierProvider));
  ref.listen<AuthState>(authNotifierProvider, (_, next) {
    notifier.value = next;
  });
  return notifier;
});

/// Re-run redirects when persisted office/site hydrates after auth.
final _routerRefreshListenableProvider = Provider<Listenable>((ref) {
  final authNs = ref.watch(_authListenableProvider);
  final locTick = ValueNotifier<int>(0);
  ref.listen(locationNotifierProvider, (_, __) {
    locTick.value++;
  });
  ref.onDispose(locTick.dispose);
  return Listenable.merge([authNs, locTick]);
});

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ref.watch(_routerRefreshListenableProvider);

  return GoRouter(
    initialLocation: '/welcome',
    refreshListenable: refresh,
    redirect: (context, state) {
      final authState = ref.read(authNotifierProvider);

      if (state.matchedLocation.startsWith('/vendor/')) return null;
      if (state.matchedLocation.startsWith('/admin/')) return null;

      // During startup/loading transitions, stay on current route (no flash to login)
      if (authState.status == AuthStatus.initial ||
          authState.status == AuthStatus.loading) {
        return null;
      }

      final isAuth = authState.status == AuthStatus.authenticated;
      final isPublic = _isPublicRoute(state.matchedLocation);

      if (isAuth &&
          isPublic &&
          !state.matchedLocation.startsWith('/forgot-password')) {
        // Allow /location-select so users can view or change office/site.
        if (state.matchedLocation == '/location-select') {
          return null;
        }
        final locationState = ref.read(locationNotifierProvider);
        if (!locationState.hasLocation) {
          return '/location-select';
        }
        return '/home';
      }

      if (isAuth && _needsSavedOfficeLocation(state.matchedLocation)) {
        final locationState = ref.read(locationNotifierProvider);
        if (!locationState.hasLocation) {
          return '/location-select';
        }
      }

      if (!isAuth && !isPublic) return '/welcome';
      return null;
    },
    routes: [
      // ── Onboarding ────────────────────────────────────────────
      GoRoute(path: '/welcome', builder: (_, __) => const WelcomeScreen()),
      GoRoute(
          path: '/carousel',
          builder: (_, __) => const OnboardingCarouselScreen()),

      // ── Registration ──────────────────────────────────────────
      GoRoute(
          path: '/sign-up-type', builder: (_, __) => const SignUpTypeScreen()),
      GoRoute(
          path: '/tenant-select',
          builder: (_, __) => const TenantSelectionScreen()),
      GoRoute(
          path: '/register/guest',
          builder: (_, __) => const GuestRegisterScreen()),
      GoRoute(
        path: '/register/employee',
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return EmployeeRegisterScreen(
            tenantId: extra['tenantId'] as String? ?? '',
            tenantName: extra['tenantName'] as String? ?? '',
          );
        },
      ),

      // ── OTP ───────────────────────────────────────────────────
      GoRoute(
        path: '/verify-otp',
        builder: (_, state) {
          final extra = state.extra;
          if (extra is Map<String, dynamic>) {
            return OtpScreen(
              phone: extra['phone'] as String? ?? '',
              otpReference: extra['otpReference'] as String?,
              otpContext: extra['context'] as String? ?? 'registration',
            );
          }
          return OtpScreen(phone: extra as String? ?? '');
        },
      ),

      // ── Login ─────────────────────────────────────────────────
      GoRoute(path: '/login-otp', builder: (_, __) => const LoginScreen()),
      GoRoute(
          path: '/login-password',
          builder: (_, __) => const LoginPasswordScreen()),
      GoRoute(path: '/sso', builder: (_, __) => const SsoEmailScreen()),
      GoRoute(path: '/sso-loading', builder: (_, __) => const SsoLoadingScreen()),
      GoRoute(path: '/sso-callback', builder: (_, __) => const SsoCallbackScreen()),
      GoRoute(path: '/sso-error', builder: (_, __) => const SsoErrorScreen()),

      // ── Password Reset ────────────────────────────────────────
      GoRoute(
          path: '/forgot-password',
          builder: (_, __) => const ForgotPasswordScreen()),

      // ── Location Selection (U-18) ────────────────────────────
      GoRoute(
          path: '/location-select',
          builder: (_, __) => const LocationSelectionScreen()),

      // ── Home / Vendor List (U-19) ──────────────────────────────
      GoRoute(path: '/home', builder: (_, __) => const VendorHomeScreen()),

      // ── Vendor Menu (U-20) ─────────────────────────────────────
      GoRoute(
        path: '/vendor-menu/:vendorId',
        builder: (_, state) {
          String? initialName;
          final extra = state.extra;
          if (extra is Map && extra['vendorName'] is String) {
            initialName = extra['vendorName'] as String;
          }
          return VendorMenuScreen(
            vendorId: state.pathParameters['vendorId']!,
            initialBusinessName: initialName,
          );
        },
      ),

      // ── Search (U-21) ─────────────────────────────────────────
      GoRoute(path: '/search', builder: (_, __) => const SearchScreen()),

      // ── Favourites (U-24) ───────────────────────────────────
      GoRoute(
          path: '/favourites', builder: (_, __) => const FavouritesScreen()),

      // ── Cart & Checkout (U-28, U-32, U-33) ────────────────────────
      GoRoute(path: '/cart', builder: (_, __) => const CartScreen()),
      GoRoute(path: '/checkout', builder: (_, __) => const CheckoutScreen()),
      GoRoute(
        path: '/order-confirmation/:orderId',
        builder: (context, state) {
          final id = state.pathParameters['orderId']!;
          final extra = state.extra as Map<String, dynamic>?;
          return OrderConfirmationScreen(
            orderId: id,
            orderNumber: extra?['orderNumber'] as String?,
            vendorName: extra?['vendorName'] as String?,
            itemName: extra?['itemName'] as String?,
            deliveryTypeLabel: extra?['deliveryType'] as String?,
          );
        },
      ),
      GoRoute(
        path: '/orders/:orderId/track',
        builder: (context, state) {
          final id = state.pathParameters['orderId']!;
          return OrderTrackerScreen(orderId: id);
        },
      ),
      GoRoute(
        path: '/orders/:orderId',
        builder: (context, state) {
          final id = state.pathParameters['orderId']!;
          return OrderDetailScreen(orderId: id);
        },
      ),
      GoRoute(
        path: '/orders',
        builder: (context, state) => const OrdersListScreen(),
      ),
      GoRoute(
        path: '/recurring-setup',
        builder: (context, state) => const RecurringOrderSetupScreen(),
      ),
      GoRoute(
        path: '/recurring-orders',
        builder: (context, state) => const RecurringOrdersListScreen(),
      ),
      GoRoute(
        path: '/recurring-orders/:orderId',
        builder: (context, state) => RecurringOrderDetailScreen(
          orderId: state.pathParameters['orderId']!,
        ),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationHistoryScreen(),
      ),
      GoRoute(
        path: '/notification-preferences',
        builder: (context, state) => const NotificationPreferencesScreen(),
      ),

      // ── Ratings / reviews (U-25, U-26) ───────────────────────────
      GoRoute(
        path: '/rate-order',
        builder: (_, state) => RateOrderScreen(
          initialOrderId: state.uri.queryParameters['orderId'],
        ),
      ),
      GoRoute(
        path: '/my-reviews',
        builder: (_, __) => const MyReviewsScreen(),
      ),

      // ── Profile ───────────────────────────────────────────────
      GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
      GoRoute(
          path: '/profile/edit', builder: (_, __) => const EditProfileScreen()),
      GoRoute(
          path: '/change-contact',
          builder: (_, __) => const ChangeContactScreen()),
      GoRoute(
          path: '/upgrade-to-employee',
          builder: (_, __) => const UpgradeToEmployeeScreen()),
      GoRoute(
          path: '/delete-account',
          builder: (_, __) => const DeleteAccountScreen()),

      // ── Vendor App Routes ──────────────────────────────────────
      GoRoute(
          path: '/vendor/welcome',
          builder: (_, __) => const VendorWelcomeScreen()),
      GoRoute(
          path: '/vendor/orders',
          builder: (_, __) => const VendorOrdersScreen()),
      GoRoute(
          path: '/vendor/orders/:id',
          builder: (context, state) => VendorOrderDetailScreen(orderId: state.pathParameters['id']!)),
      GoRoute(
          path: '/vendor/bulk-orders',
          builder: (_, __) => const VendorBulkOrdersScreen()),
      GoRoute(
          path: '/vendor/kitchen',
          builder: (_, state) => VendorKitchenScreen(
            filterItem: state.uri.queryParameters['filter'],
          )),
      GoRoute(
          path: '/vendor/kitchen/batch',
          builder: (_, __) => const VendorBatchSummaryScreen()),
      GoRoute(
          path: '/vendor/kitchen/pairing',
          builder: (_, __) => const VendorKitchenPairingScreen()),
      GoRoute(
          path: '/vendor/kitchen/display',
          builder: (_, __) => const VendorKitchenDisplayScreen()),
      GoRoute(
          path: '/vendor/subscriptions',
          builder: (_, __) => const VendorSubscriptionsScreen()),
      GoRoute(
          path: '/vendor/register',
          builder: (_, __) => const VendorRegisterScreen()),
      GoRoute(
        path: '/vendor/verify-phone',
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return VendorVerifyPhoneScreen(
            phone: extra['phone'] as String? ?? '',
            nextRoute: extra['nextRoute'] as String? ?? '/vendor/dashboard',
          );
        },
      ),
      GoRoute(
          path: '/vendor/registration-status',
          builder: (_, __) => const VendorRegistrationStatusScreen()),
      GoRoute(
        path: '/vendor/activate',
        builder: (_, state) {
          final token = state.uri.queryParameters['token'] ??
              state.uri.queryParameters['activation_token'];
          return VendorActivateScreen(activationToken: token);
        },
      ),
      GoRoute(
          path: '/vendor/login', builder: (_, __) => const VendorLoginScreen()),
      GoRoute(
        path: '/vendor/pending',
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return VendorPendingScreen(
            reason: extra?['reason'] as String?,
            errorCode: extra?['errorCode'] as String?,
          );
        },
      ),
      GoRoute(
          path: '/vendor/loading',
          builder: (_, __) => const VendorLoadingScreen()),
      GoRoute(
          path: '/vendor/session-expired',
          builder: (_, __) => const VendorSessionExpiredScreen()),
      GoRoute(
          path: '/vendor/access-denied',
          builder: (_, __) => const VendorAccessDeniedScreen()),

      ShellRoute(
        builder: (context, state, child) => VendorShellScreen(child: child),
        routes: [
          GoRoute(
              path: '/vendor/dashboard',
              builder: (_, __) => const VendorDashboardScreen()),
          GoRoute(
            path: '/vendor/menu-management',
            builder: (_, __) => const VendorMenuManagementScreen(),
          ),
          GoRoute(
              path: '/vendor/search',
              builder: (_, __) => const VendorSearchScreen()),
          GoRoute(
              path: '/vendor/ratings',
              builder: (_, __) => const VendorRatingsScreen()),
          GoRoute(
              path: '/vendor/promotions',
              builder: (_, __) => const VendorPromotionsScreen()),
          GoRoute(
              path: '/vendor/profile',
              builder: (_, __) => const VendorProfileScreen()),
          GoRoute(
              path: '/vendor/profile/edit',
              builder: (_, __) => const VendorEditProfileScreen()),
          GoRoute(
              path: '/vendor/settings/order-limits',
              builder: (_, __) => const VendorOrderLimitsScreen()),
          GoRoute(
              path: '/vendor/settings/notifications',
              builder: (_, __) => const VendorNotificationSettingsScreen()),
        ],
      ),
      // Item form should be a full screen route (not inside the shell bottom nav)
      GoRoute(
        path: '/vendor/menu/item-form',
        builder: (_, state) =>
            VendorItemFormScreen(itemId: state.uri.queryParameters['id']),
      ),
      GoRoute(
        path: '/vendor/menu/hours',
        builder: (_, __) => const VendorOperatingHoursScreen(),
      ),
      // ── Admin App Routes ───────────────────────────────────────
      GoRoute(
          path: '/admin/login', builder: (_, __) => const AdminLoginScreen()),
      GoRoute(
          path: '/admin/verify-otp',
          builder: (_, __) => const AdminVerifyOtpScreen()),
      GoRoute(
          path: '/admin/select-role',
          builder: (_, __) => const AdminRoleSelectionScreen()),
      GoRoute(
          path: '/admin/sso-loading',
          builder: (_, __) => const AdminSsoLoadingScreen()),
      GoRoute(
          path: '/admin/sso-error',
          builder: (_, __) => const AdminSsoErrorScreen()),
      GoRoute(
          path: '/admin/session-expired',
          builder: (_, __) => const AdminSessionExpiredScreen()),

      ShellRoute(
        builder: (context, state, child) => AdminShellScreen(child: child),
        routes: [
          GoRoute(
              path: '/admin/dashboard',
              builder: (_, __) => const AdminDashboardScreen()),
          GoRoute(
              path: '/admin/vendors',
              builder: (_, __) => const AdminVendorListScreen()),
          GoRoute(
              path: '/admin/logs',
              builder: (_, __) => const AdminAuditLogsScreen()),
          GoRoute(
              path: '/admin/profile',
              builder: (_, __) => const AdminProfileScreen()),
          GoRoute(
              path: '/admin/live-orders',
              builder: (_, __) => const AdminLiveOrdersScreen()),
          GoRoute(
              path: '/admin/orders/:id',
              builder: (context, state) => AdminOrderDetailScreen(orderId: state.pathParameters['id']!)),
          GoRoute(
              path: '/admin/broadcasts',
              builder: (_, __) => const AdminBroadcastHistoryScreen()),
          GoRoute(
              path: '/admin/broadcasts/new',
              builder: (_, __) => const AdminBroadcastComposerScreen()),
          GoRoute(
              path: '/admin/notif-analytics',
              builder: (_, __) => const AdminNotifAnalyticsScreen()),
        ],
      ),

      // Admin inner routes (no bottom nav)
      GoRoute(
          path: '/admin/switch-tenant',
          builder: (_, __) => const AdminTenantSwitchScreen()),
      GoRoute(
          path: '/admin/analytics',
          builder: (_, __) => const AdminAnalyticsScreen()),
      GoRoute(
          path: '/admin/employees/upload',
          builder: (_, __) => const AdminBulkUploadScreen()),
      GoRoute(
          path: '/admin/employees/offboard',
          builder: (_, __) => const AdminEmployeeOffboardScreen()),
      GoRoute(
          path: '/admin/delegation',
          builder: (_, __) => const AdminDelegationScreen()),
      GoRoute(
          path: '/admin/sessions',
          builder: (_, __) => const AdminActiveSessionsScreen()),
      GoRoute(
          path: '/admin/permissions',
          builder: (_, __) => const AdminPermissionMatrixScreen()),
      GoRoute(
          path: '/admin/audit',
          builder: (_, __) => const AdminAuditLogsScreen()),
      GoRoute(
          path: '/admin/vendors/create',
          builder: (_, __) => const AdminCreateVendorScreen()),
      GoRoute(
        path: '/admin/vendors/detail',
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return AdminVendorDetailScreen(
            vendorId: extra['vendorId'] as String? ?? '',
            vendorName: extra['vendorName'] as String?,
          );
        },
      ),
      GoRoute(
        path: '/admin/tenant-discovery',
        builder: (_, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return AdminTenantDiscoveryScreen(
            tenantId: extra['tenantId'] as String? ?? '',
            tenantName: extra['tenantName'] as String? ?? 'Tenant',
            initialTab: extra['tab'] as int? ?? 0,
          );
        },
      ),
    ],
  );
});
