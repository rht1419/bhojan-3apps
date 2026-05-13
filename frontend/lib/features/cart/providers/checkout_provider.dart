import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../../orders/services/order_service.dart';
import '../../orders/providers/orders_provider.dart';
import '../providers/cart_provider.dart';

enum OrderType { instant, preOrder, bulk }

// CASH hardcoded this sprint; WALLET/UPI deferred to payment module
enum PaymentMethod { cash, wallet, upi, postpaid, split }

enum DeliveryType { dineIn, takeaway, deskDelivery }

extension DeliveryTypeApi on DeliveryType {
  String get apiValue {
    switch (this) {
      case DeliveryType.dineIn:
        return 'DINE_IN';
      case DeliveryType.takeaway:
        return 'TAKEAWAY';
      case DeliveryType.deskDelivery:
        return 'DESK_DELIVERY';
    }
  }

  String get label {
    switch (this) {
      case DeliveryType.dineIn:
        return 'Dine In';
      case DeliveryType.takeaway:
        return 'Takeaway';
      case DeliveryType.deskDelivery:
        return 'Desk Delivery';
    }
  }

  String get emoji {
    switch (this) {
      case DeliveryType.dineIn:
        return '🪑';
      case DeliveryType.takeaway:
        return '🥡';
      case DeliveryType.deskDelivery:
        return '🏢';
    }
  }
}

class CheckoutState {
  final OrderType orderType;
  final DateTime? scheduledDate;
  final TimeOfDay? scheduledTime;
  final String specialInstructions;
  final Set<String> dietaryTags;
  final PaymentMethod paymentMethod;
  final DeliveryType deliveryType;
  final String deliveryAddress; // only used when deliveryType == deskDelivery
  final bool isSubmitting;
  final String? error;

  CheckoutState({
    this.orderType = OrderType.instant,
    this.scheduledDate,
    this.scheduledTime,
    this.specialInstructions = '',
    this.dietaryTags = const {},
    this.paymentMethod = PaymentMethod.cash,
    this.deliveryType = DeliveryType.dineIn,
    this.deliveryAddress = '',
    this.isSubmitting = false,
    this.error,
  });

  bool get isValid {
    if (orderType != OrderType.instant) {
      if (scheduledDate == null || scheduledTime == null) return false;
    }
    if (deliveryType == DeliveryType.deskDelivery && deliveryAddress.trim().isEmpty) {
      return false;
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
    DeliveryType? deliveryType,
    String? deliveryAddress,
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
      deliveryType: deliveryType ?? this.deliveryType,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      error: error, // intentionally null-clears on every copyWith call
    );
  }
}

class CheckoutNotifier extends StateNotifier<CheckoutState> {
  final Ref _ref;

  CheckoutNotifier(this._ref) : super(CheckoutState());

  void setOrderType(OrderType type) => state = state.copyWith(orderType: type);

  void setSchedule(DateTime date, TimeOfDay time) =>
      state = state.copyWith(scheduledDate: date, scheduledTime: time);

  void setInstructions(String instructions) =>
      state = state.copyWith(specialInstructions: instructions);

  void toggleDietaryTag(String tag) {
    final tags = Set<String>.from(state.dietaryTags);
    tags.contains(tag) ? tags.remove(tag) : tags.add(tag);
    state = state.copyWith(dietaryTags: tags);
  }

  void setPaymentMethod(PaymentMethod method) =>
      state = state.copyWith(paymentMethod: method);

  void setDeliveryType(DeliveryType type) =>
      state = state.copyWith(deliveryType: type);

  void setDeliveryAddress(String address) =>
      state = state.copyWith(deliveryAddress: address);

  /// EP-108 POST /orders — returns ids on success (UUID + optional display number).
  Future<PlaceOrderResult?> submitOrder() async {
    if (!state.isValid) return null;

    final cart = _ref.read(cartProvider).value;
    if (cart == null || cart.cartSessionId.isEmpty) {
      state = state.copyWith(error: 'Cart is empty or session expired.');
      return null;
    }
    if (cart.items.isEmpty) {
      state = state.copyWith(error: 'Cart is empty.');
      return null;
    }

    // Debug: Log cart session ID to verify it's being sent correctly
    print('DEBUG: Placing order with cart session ID: ${cart.cartSessionId}');

    state = state.copyWith(isSubmitting: true, error: null);

    try {
      String? scheduledFor;
      if (state.orderType != OrderType.instant &&
          state.scheduledDate != null &&
          state.scheduledTime != null) {
        final dt = DateTime(
          state.scheduledDate!.year,
          state.scheduledDate!.month,
          state.scheduledDate!.day,
          state.scheduledTime!.hour,
          state.scheduledTime!.minute,
        );
        scheduledFor = dt.toUtc().toIso8601String();
      }

      final placed = await _ref.read(orderServiceProvider).placeOrder(
            cartSessionId: cart.cartSessionId,
            orderType: state.orderType == OrderType.instant ? 'INSTANT' : 'PRE_ORDER',
            paymentMethod: 'CASH',
            deliveryType: state.deliveryType.apiValue,
            deliveryAddress: state.deliveryType == DeliveryType.deskDelivery
                ? state.deliveryAddress
                : null,
            scheduledFor: scheduledFor,
            notes: state.specialInstructions.isNotEmpty
                ? state.specialInstructions
                : null,
          );

      // Important: prevent reuse of a stale cart session after placing an order.
      // This also keeps UI consistent (cart should be empty after checkout).
      await _ref.read(cartProvider.notifier).clearCart();

      // Refresh orders list so "My Orders" shows the new order immediately.
      _ref.invalidate(ordersProvider);

      state = state.copyWith(isSubmitting: false);
      return placed;
    } catch (e) {
      String errorMessage = 'Failed to place order. Please try again.';
      if (e is DioException) {
        final data = e.response?.data;
        if (data is Map) {
          final msg = data['message'];
          if (msg is String && msg.isNotEmpty) errorMessage = msg;
        }
      }
      state = state.copyWith(isSubmitting: false, error: errorMessage);
      return null;
    }
  }
}

final checkoutProvider = StateNotifierProvider.autoDispose<CheckoutNotifier, CheckoutState>(
  (ref) => CheckoutNotifier(ref),
);
