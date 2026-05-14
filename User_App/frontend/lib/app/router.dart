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

/// Routes that unauthenticated users are allowed to visit.
const _publicPrefixes = [
  '/welcome', '/carousel', '/login-otp', '/login-password', '/register', '/tenant-select',
  '/sign-up-type', '/verify-otp', '/forgot-password',
  '/sso', '/sso-loading', '/sso-callback', '/sso-error',
  '/location-select',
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
    ],
  );
});
