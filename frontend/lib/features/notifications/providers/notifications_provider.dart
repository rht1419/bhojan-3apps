import 'package:bhojan_frontend/core/api/api_client.dart';
import 'package:bhojan_frontend/core/api/api_endpoints.dart';
import 'package:bhojan_frontend/features/auth/providers/auth_provider.dart';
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
  final String? broadcastId;

  BhojanNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.timestamp,
    required this.category,
    this.isRead = false,
    this.deepLink,
    this.broadcastId,
  });

  factory BhojanNotification.fromJson(Map<String, dynamic> json) {
    final data = json['data'] as Map<String, dynamic>? ?? {};
    return BhojanNotification(
      id: json['id'],
      title: json['title'],
      body: json['body'],
      timestamp: DateTime.parse(json['sent_at']),
      category: json['type'] == 'BROADCAST' ? NotificationCategory.offers : NotificationCategory.orders,
      isRead: json['is_read'] ?? false,
      deepLink: data['deep_link'],
      broadcastId: data['broadcast_id'],
    );
  }

  BhojanNotification copyWith({bool? isRead}) {
    return BhojanNotification(
      id: id,
      title: title,
      body: body,
      timestamp: timestamp,
      category: category,
      isRead: isRead ?? this.isRead,
      deepLink: deepLink,
      broadcastId: broadcastId,
    );
  }
}

final notificationsProvider = StateNotifierProvider<NotificationsNotifier, AsyncValue<List<BhojanNotification>>>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return NotificationsNotifier(apiClient);
});

final unreadNotificationsCountProvider = Provider<int>((ref) {
  final notifs = ref.watch(notificationsProvider);
  return notifs.when(
    data: (list) => list.where((n) => !n.isRead).length,
    loading: () => 0,
    error: (_, __) => 0,
  );
});

class NotificationsNotifier extends StateNotifier<AsyncValue<List<BhojanNotification>>> {
  final ApiClient _apiClient;
  NotificationsNotifier(this._apiClient) : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load() async {
    try {
      state = const AsyncValue.loading();
      final response = await _apiClient.get('/notifications');
      if (response.data['success'] == true) {
        final List rows = response.data['data']['data'] ?? [];
        state = AsyncValue.data(rows.map((json) => BhojanNotification.fromJson(json)).toList());
      }
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> markAsRead(String id) async {
    try {
      await _apiClient.patch('/notifications/$id/read');
      if (state.hasValue) {
        state = AsyncValue.data(
          state.value!.map((n) => n.id == id ? n.copyWith(isRead: true) : n).toList()
        );
      }
    } catch (e) {
      // Silent error for UI
    }
  }

  Future<void> markBroadcastOpened(String broadcastId) async {
    try {
      // This is the CTR tracking endpoint
      await _apiClient.patch('/notifications/broadcasts/$broadcastId/opened');
    } catch (e) {
      // Analytics error should not block UI
    }
  }

  Future<void> markAllAsRead() async {
    try {
      await _apiClient.patch('/notifications/read-all');
      if (state.hasValue) {
        state = AsyncValue.data(
          state.value!.map((n) => n.copyWith(isRead: true)).toList()
        );
      }
    } catch (e) {
      // Silent error
    }
  }
}
