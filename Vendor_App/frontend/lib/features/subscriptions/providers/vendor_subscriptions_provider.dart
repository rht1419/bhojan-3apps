import 'package:vendor_app/core/api/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/auth/providers/vendor_auth_provider.dart';
import '../../../core/api/api_client.dart';
import '../models/vendor_subscription_model.dart';
import '../services/vendor_subscriptions_api_service.dart';

final vendorSubscriptionsApiProvider =
    Provider<VendorSubscriptionsApiService>((ref) {
  return VendorSubscriptionsApiService(ref.watch(apiClientProvider));
});

class VendorSubscriptionsState {
  final List<VendorSubscriptionModel> subscriptions;
  final bool isLoading;
  final String? errorMessage;

  VendorSubscriptionsState({
    required this.subscriptions,
    this.isLoading = false,
    this.errorMessage,
  });

  VendorSubscriptionsState copyWith({
    List<VendorSubscriptionModel>? subscriptions,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return VendorSubscriptionsState(
      subscriptions: subscriptions ?? this.subscriptions,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class VendorSubscriptionsNotifier
    extends StateNotifier<VendorSubscriptionsState> {
  VendorSubscriptionsNotifier(this._api)
      : super(VendorSubscriptionsState(subscriptions: [])) {
    loadSubscriptions();
  }

  final VendorSubscriptionsApiService _api;

  Future<void> loadSubscriptions() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final rows = await _api.listSubscriptions();
      final list = rows.map(VendorSubscriptionModel.fromApiJson).toList();
      state = state.copyWith(subscriptions: list, isLoading: false);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<bool> pauseSubscription(String id, String reason) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _api.pauseSubscription(id, reason: reason);
      await loadSubscriptions();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<bool> resumeSubscription(String id) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      await _api.resumeSubscription(id);
      await loadSubscriptions();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }
}

final vendorSubscriptionsProvider = StateNotifierProvider<
    VendorSubscriptionsNotifier, VendorSubscriptionsState>((ref) {
  return VendorSubscriptionsNotifier(ref.watch(vendorSubscriptionsApiProvider));
});


