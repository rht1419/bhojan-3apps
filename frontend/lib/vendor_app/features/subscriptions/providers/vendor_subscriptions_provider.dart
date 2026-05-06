import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/vendor_app/features/subscriptions/models/vendor_subscription_model.dart';

class VendorSubscriptionsState {
  final List<VendorSubscriptionModel> subscriptions;
  final bool isLoading;

  VendorSubscriptionsState({
    required this.subscriptions,
    this.isLoading = false,
  });

  VendorSubscriptionsState copyWith({
    List<VendorSubscriptionModel>? subscriptions,
    bool? isLoading,
  }) {
    return VendorSubscriptionsState(
      subscriptions: subscriptions ?? this.subscriptions,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class VendorSubscriptionsNotifier extends StateNotifier<VendorSubscriptionsState> {
  VendorSubscriptionsNotifier() : super(VendorSubscriptionsState(subscriptions: [])) {
    _loadMockSubscriptions();
  }

  void _loadMockSubscriptions() {
    state = state.copyWith(isLoading: true);
    
    // Simulated EP-128
    final mocks = [
      VendorSubscriptionModel(
        id: 'SUB-101',
        userAlias: 'John D.',
        frequency: 'Daily',
        nextRun: DateTime.now().add(const Duration(hours: 14)),
        status: SubscriptionStatus.active,
        items: ['Mini Meals', 'Butter Milk'],
        dailyAmount: 120,
      ),
      VendorSubscriptionModel(
        id: 'SUB-102',
        userAlias: 'Sarah K.',
        frequency: 'Weekdays',
        nextRun: DateTime.now().add(const Duration(hours: 18)),
        status: SubscriptionStatus.active,
        items: ['Executive Thali'],
        dailyAmount: 180,
      ),
      VendorSubscriptionModel(
        id: 'SUB-103',
        userAlias: 'Mike R.',
        frequency: 'Daily',
        nextRun: DateTime.now().add(const Duration(days: 1)),
        status: SubscriptionStatus.paused,
        items: ['Standard Thali'],
        dailyAmount: 150,
        pauseReason: 'Customer on vacation',
      ),
    ];

    state = state.copyWith(subscriptions: mocks, isLoading: false);
  }

  Future<void> pauseSubscription(String id, String reason) async {
    // Simulated EP-129
    state = state.copyWith(isLoading: true);
    await Future.delayed(const Duration(milliseconds: 800));
    
    final updated = state.subscriptions.map((s) {
      if (s.id == id) {
        return s.copyWith(status: SubscriptionStatus.paused, pauseReason: reason);
      }
      return s;
    }).toList();

    state = state.copyWith(subscriptions: updated, isLoading: false);
  }

  Future<void> resumeSubscription(String id) async {
    // Simulated EP-130
    state = state.copyWith(isLoading: true);
    await Future.delayed(const Duration(milliseconds: 800));
    
    final updated = state.subscriptions.map((s) {
      if (s.id == id) {
        return s.copyWith(status: SubscriptionStatus.active, pauseReason: null);
      }
      return s;
    }).toList();

    state = state.copyWith(subscriptions: updated, isLoading: false);
  }
}

final vendorSubscriptionsProvider = StateNotifierProvider<VendorSubscriptionsNotifier, VendorSubscriptionsState>((ref) {
  return VendorSubscriptionsNotifier();
});
