import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum OrderType { instant, preOrder, bulk }
enum PaymentMethod { cash, creditCard, upi }

class CheckoutState {
  final OrderType orderType;
  final DateTime? scheduledDate;
  final TimeOfDay? scheduledTime;
  final String specialInstructions;
  final Set<String> dietaryTags;
  final PaymentMethod paymentMethod;
  final bool isSubmitting;
  final String? error;

  CheckoutState({
    this.orderType = OrderType.instant,
    this.scheduledDate,
    this.scheduledTime,
    this.specialInstructions = '',
    this.dietaryTags = const {},
    this.paymentMethod = PaymentMethod.upi,
    this.isSubmitting = false,
    this.error,
  });

  bool get isValid {
    if (orderType != OrderType.instant) {
      if (scheduledDate == null || scheduledTime == null) return false;
    }
    return true;
  }

  CheckoutState copyWith({
    OrderType? orderType,
    DateTime? scheduledDate,
    TimeOfDay? scheduledTime,
    String? specialInstructions,
    Set<String>? dietaryTags,
    PaymentMethod? paymentMethod,
    bool? isSubmitting,
    String? error,
  }) {
    return CheckoutState(
      orderType: orderType ?? this.orderType,
      scheduledDate: scheduledDate ?? this.scheduledDate,
      scheduledTime: scheduledTime ?? this.scheduledTime,
      specialInstructions: specialInstructions ?? this.specialInstructions,
      dietaryTags: dietaryTags ?? this.dietaryTags,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      error: error, // Clear error if not provided
    );
  }
}

class CheckoutNotifier extends StateNotifier<CheckoutState> {
  CheckoutNotifier() : super(CheckoutState());

  void setOrderType(OrderType type) {
    state = state.copyWith(orderType: type);
  }

  void setSchedule(DateTime date, TimeOfDay time) {
    state = state.copyWith(scheduledDate: date, scheduledTime: time);
  }

  void setInstructions(String instructions) {
    state = state.copyWith(specialInstructions: instructions);
  }

  void toggleDietaryTag(String tag) {
    final tags = Set<String>.from(state.dietaryTags);
    if (tags.contains(tag)) {
      tags.remove(tag);
    } else {
      tags.add(tag);
    }
    state = state.copyWith(dietaryTags: tags);
  }

  void setPaymentMethod(PaymentMethod method) {
    state = state.copyWith(paymentMethod: method);
  }

  Future<String?> submitOrder() async {
    if (!state.isValid) return null;

    state = state.copyWith(isSubmitting: true, error: null);

    try {
      // Simulate EP-107
      await Future.delayed(const Duration(seconds: 2));
      
      // Mock validation failure example
      if (state.orderType == OrderType.preOrder && state.scheduledTime?.hour == 3) {
        throw Exception("Meal window violation: Cannot order for 3 AM.");
      }

      final mockOrderId = 'ORD-${DateTime.now().millisecondsSinceEpoch}';
      state = state.copyWith(isSubmitting: false);
      return mockOrderId;
    } catch (e) {
      state = state.copyWith(isSubmitting: false, error: e.toString());
      return null;
    }
  }
}

final checkoutProvider = StateNotifierProvider.autoDispose<CheckoutNotifier, CheckoutState>((ref) {
  return CheckoutNotifier();
});
