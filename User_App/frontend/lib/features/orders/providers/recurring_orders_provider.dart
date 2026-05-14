import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import '../models/recurring_order_model.dart';
import '../services/recurring_order_service.dart';

export '../models/recurring_order_model.dart' show RecurringOrder;

final recurringOrdersProvider =
    StateNotifierProvider<RecurringOrdersNotifier, AsyncValue<List<RecurringOrder>>>(
  (ref) => RecurringOrdersNotifier(ref),
);

class RecurringOrdersNotifier
    extends StateNotifier<AsyncValue<List<RecurringOrder>>> {
  final Ref _ref;

  RecurringOrdersNotifier(this._ref) : super(const AsyncValue.loading()) {
    _load();
  }

  Future<void> _load({bool? isActive}) async {
    state = const AsyncValue.loading();
    try {
      final orders =
          await _ref.read(recurringOrderServiceProvider).list(isActive: isActive);
      state = AsyncValue.data(orders);
    } on DioException catch (e, st) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) {
        state = AsyncValue.error(
          'Recurring orders are not available for this account.',
          st,
        );
        return;
      }
      state = AsyncValue.error(
        e.response?.data?['message']?.toString() ?? e.message ?? 'Failed to load recurring orders.',
        st,
      );
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> refresh() => _load();

  Future<void> pause(String id, {String? reason}) async {
    try {
      await _ref.read(recurringOrderServiceProvider).pause(id, reason: reason);
      _updateLocal(id, (o) => o.copyWith(isPaused: true, pauseReason: reason));
    } catch (_) {
      await _load();
    }
  }

  Future<void> resume(String id) async {
    try {
      await _ref.read(recurringOrderServiceProvider).resume(id);
      _updateLocal(id, (o) => o.copyWith(isPaused: false, pauseReason: null));
    } catch (_) {
      await _load();
    }
  }

  Future<void> cancel(String id) async {
    try {
      await _ref.read(recurringOrderServiceProvider).cancel(id);
      _updateLocal(id, (o) => o.copyWith(isActive: false));
    } catch (_) {
      await _load();
    }
  }

  void _updateLocal(String id, RecurringOrder Function(RecurringOrder) updater) {
    if (!state.hasValue) return;
    state = AsyncValue.data(
      state.value!.map((o) => o.id == id ? updater(o) : o).toList(),
    );
  }
}
