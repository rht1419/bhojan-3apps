import 'package:flutter_riverpod/flutter_riverpod.dart';

enum NotificationCategory { orders, offers, system }

class BhojanNotification {
  final String id;
  final String title;
  final String body;
  final DateTime timestamp;
  final NotificationCategory category;
  final bool isRead;
  final String? deepLink;

  BhojanNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.timestamp,
    required this.category,
    this.isRead = false,
    this.deepLink,
  });

  BhojanNotification copyWith({bool? isRead}) {
    return BhojanNotification(
      id: id,
      title: title,
      body: body,
      timestamp: timestamp,
      category: category,
      isRead: isRead ?? this.isRead,
      deepLink: deepLink,
    );
  }
}

final notificationsProvider = StateNotifierProvider<NotificationsNotifier, AsyncValue<List<BhojanNotification>>>((ref) {
  return NotificationsNotifier();
});

class NotificationsNotifier extends StateNotifier<AsyncValue<List<BhojanNotification>>> {
  NotificationsNotifier() : super(const AsyncValue.loading()) {
    _load();
  }

  Future<void> _load() async {
    state = const AsyncValue.loading();
    await Future.delayed(const Duration(milliseconds: 800));
    state = AsyncValue.data([
      BhojanNotification(
        id: '1',
        title: 'Order Delivered!',
        body: 'Your order from The Green Bowl has been picked up.',
        timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
        category: NotificationCategory.orders,
        deepLink: '/orders/123/track',
      ),
      BhojanNotification(
        id: '2',
        title: '50% OFF on Salads',
        body: 'Special offer just for you! Order now and save big.',
        timestamp: DateTime.now().subtract(const Duration(hours: 2)),
        category: NotificationCategory.offers,
        isRead: true,
      ),
      BhojanNotification(
        id: '3',
        title: 'System Update',
        body: 'We have updated our terms of service. Please review.',
        timestamp: DateTime.now().subtract(const Duration(days: 1)),
        category: NotificationCategory.system,
      ),
    ]);
  }

  void markAsRead(String id) {
    if (state.hasValue) {
      state = AsyncValue.data(
        state.value!.map((n) => n.id == id ? n.copyWith(isRead: true) : n).toList()
      );
    }
  }

  void markAllAsRead() {
    if (state.hasValue) {
      state = AsyncValue.data(
        state.value!.map((n) => n.copyWith(isRead: true)).toList()
      );
    }
  }
}
