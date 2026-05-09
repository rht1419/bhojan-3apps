import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/order_tracker_model.dart';
import '../services/order_service.dart';

final orderTrackerProvider =
    AsyncNotifierProviderFamily<OrderTrackerNotifier, OrderTrackerState, String>(
  () => OrderTrackerNotifier(),
);

class OrderTrackerNotifier
    extends FamilyAsyncNotifier<OrderTrackerState, String> {
  late String _orderId;
  StreamSubscription<List<Map<String, dynamic>>>? _realtimeSub;
  Timer? _pollTimer;

  num? _asNum(dynamic value) {
    if (value is num) return value;
    if (value is String) return num.tryParse(value);
    return null;
  }

  @override
  FutureOr<OrderTrackerState> build(String arg) async {
    _orderId = arg;

    // Cleanup on dispose
    ref.onDispose(() {
      _realtimeSub?.cancel();
      _pollTimer?.cancel();
    });

    final initial = await ref.read(orderServiceProvider).trackOrder(_orderId);
    _subscribeRealtime();
    _startFallbackPoll();
    return initial;
  }

  void _subscribeRealtime() {
    // Keep polling as a reliability fallback even when realtime is connected.
    _startFallbackPoll();
    try {
      _realtimeSub = Supabase.instance.client
          .from('orders')
          .stream(primaryKey: ['id'])
          .eq('id', _orderId)
          .listen(_applyServerUpdate, onError: (_) => _startFallbackPoll());
    } catch (_) {
      _startFallbackPoll();
    }
  }

  void _applyServerUpdate(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty || !state.hasValue) { return; }
    final row = rows.first;
    final current = state.value!;

    final newStatus = _statusFromString(row['status'] as String?);
    final etaMins = _asNum(row['eta_mins'] ?? row['eta_minutes'])?.toInt();

    final updatedTimeline =
        Map<OrderStatus, DateTime>.from(current.timeline);

    // Populate timeline from DB timestamps
    final Map<String, OrderStatus> tsMap = {
      'placed_at': OrderStatus.placed,
      'accepted_at': OrderStatus.accepted,
      'ready_at': OrderStatus.ready,
      'completed_at': OrderStatus.completed,
      'cancelled_at': OrderStatus.cancelled,
    };
    tsMap.forEach((col, status) {
      final ts = row[col] as String?;
      if (ts != null) updatedTimeline[status] = DateTime.parse(ts);
    });

    final estimatedReady = row['estimated_ready_at'] != null
        ? DateTime.parse(row['estimated_ready_at'] as String)
        : row['ready_at'] != null
            ? DateTime.parse(row['ready_at'] as String)
        : DateTime.now().add(Duration(minutes: etaMins ?? 30));

    final newTotal = _asNum(row['total_amount'])?.toDouble();
    final wasEdited = newTotal != null && newTotal != current.totalAmount;

    state = AsyncData(current.copyWith(
      currentStatus: newStatus,
      timeline: updatedTimeline,
      etaMins: etaMins,
      estimatedReadyTime: estimatedReady,
      totalAmount: newTotal ?? current.totalAmount,
      hasBeenEdited: wasEdited,
    ));

    // Full refresh to pull updated items when total changed
    if (wasEdited) {
      ref.read(orderServiceProvider).trackOrder(_orderId).then((s) {
        state = AsyncData(s.copyWith(hasBeenEdited: true));
      }).catchError((_) {});
    }

    // Stop polling/subscription once terminal
    if (newStatus == OrderStatus.completed ||
        newStatus == OrderStatus.cancelled ||
        newStatus == OrderStatus.rejected) {
      _realtimeSub?.cancel();
      _pollTimer?.cancel();
      // For rejected orders, fetch full state to get the rejection reason from history
      if (newStatus == OrderStatus.rejected) {
        ref.read(orderServiceProvider).trackOrder(_orderId).then((s) {
          state = AsyncData(s);
        }).catchError((_) {});
      }
    }
  }

  void _startFallbackPoll() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (!state.hasValue) return;
      try {
        final current = state.value!;
        final updated =
            await ref.read(orderServiceProvider).trackOrder(_orderId);
        final wasEdited = !current.hasBeenEdited &&
            ((updated.totalAmount - current.totalAmount).abs() > 0.01 ||
             updated.items.length != current.items.length);
        state = AsyncData(updated.copyWith(
          hasBeenEdited: current.hasBeenEdited || wasEdited,
        ));
        if (updated.currentStatus == OrderStatus.completed ||
            updated.currentStatus == OrderStatus.cancelled) {
          _pollTimer?.cancel();
        }
      } catch (e) {
        debugPrint('[OrderTracker] poll error: $e');
      }
    });
  }

  Future<bool> cancelOrder({String? reason}) async {
    if (!state.hasValue) return false;
    final current = state.value!;
    if (current.currentStatus != OrderStatus.placed &&
        current.currentStatus != OrderStatus.accepted &&
        current.currentStatus != OrderStatus.preparing &&
        current.currentStatus != OrderStatus.ready) {
      return false;
    }
    try {
      await ref.read(orderServiceProvider).cancelOrder(_orderId, reason: reason);
      _realtimeSub?.cancel();
      _pollTimer?.cancel();
      final updatedTimeline =
          Map<OrderStatus, DateTime>.from(current.timeline)
            ..[OrderStatus.cancelled] = DateTime.now();
      state = AsyncData(current.copyWith(
        currentStatus: OrderStatus.cancelled,
        timeline: updatedTimeline,
      ));
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Adjusts the quantity of an item on an in-progress order (EP-111).
  Future<void> updateQuantity(String itemId, int newQuantity) async {
    if (!state.hasValue) return;
    final current = state.value!;
    if (current.currentStatus != OrderStatus.placed &&
        current.currentStatus != OrderStatus.accepted) {
      return;
    }
    // Optimistic local update
    final newItems = current.items
        .map((i) => i.id == itemId ? i.copyWith(quantity: newQuantity) : i)
        .where((i) => i.quantity > 0)
        .toList();
    state = AsyncData(current.copyWith(items: newItems));
    // Persist via edit endpoint; Realtime will confirm
    await editOrder({'items': newItems.map((i) => {'id': i.id, 'quantity': i.quantity}).toList()});
  }

  Future<void> editOrder(Map<String, dynamic> changes) async {
    if (!state.hasValue) return;
    await ref.read(orderServiceProvider).editOrder(_orderId, changes);
    // Realtime subscription will push the confirmed update
  }

  OrderStatus _statusFromString(String? raw) {
    switch (raw?.toLowerCase()) {
      case 'placed':
        return OrderStatus.placed;
      case 'accepted':
        return OrderStatus.accepted;
      case 'preparing':
        return OrderStatus.preparing;
      case 'ready':
        return OrderStatus.ready;
      case 'completed':
        return OrderStatus.completed;
      case 'cancelled':
        return OrderStatus.cancelled;
      case 'rejected':
        return OrderStatus.rejected;
      default:
        return OrderStatus.placed;
    }
  }
}
