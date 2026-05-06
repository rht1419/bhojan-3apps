import 'package:flutter_riverpod/flutter_riverpod.dart';

class RecurringOrder {
  final String id;
  final String vendorName;
  final String frequency;
  final String nextRun;
  final bool isActive;

  RecurringOrder({
    required this.id,
    required this.vendorName,
    required this.frequency,
    required this.nextRun,
    this.isActive = true,
  });
}

final recurringOrdersProvider = StateNotifierProvider<RecurringOrdersNotifier, AsyncValue<List<RecurringOrder>>>((ref) {
  return RecurringOrdersNotifier();
});

class RecurringOrdersNotifier extends StateNotifier<AsyncValue<List<RecurringOrder>>> {
  RecurringOrdersNotifier() : super(const AsyncValue.loading()) {
    _load();
  }

  Future<void> _load() async {
    state = const AsyncValue.loading();
    await Future.delayed(const Duration(milliseconds: 800));
    state = AsyncValue.data([
      RecurringOrder(
        id: '1',
        vendorName: 'The Green Bowl Co.',
        frequency: 'Every Monday, Wednesday, Friday',
        nextRun: 'Today, 12:45 PM',
      ),
      RecurringOrder(
        id: '2',
        vendorName: 'Artisan Pasta Bar',
        frequency: 'Daily',
        nextRun: 'Tomorrow, 7:30 PM',
      ),
    ]);
  }

  void cancel(String id) {
    if (state.hasValue) {
      state = AsyncValue.data(
        state.value!.map((o) => o.id == id ? RecurringOrder(id: o.id, vendorName: o.vendorName, frequency: o.frequency, nextRun: o.nextRun, isActive: false) : o).toList()
      );
    }
  }
}
