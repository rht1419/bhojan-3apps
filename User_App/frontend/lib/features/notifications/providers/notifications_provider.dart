import 'package:user_app/core/api/api_client.dart';
import 'package:user_app/core/utils/api_datetime.dart';
import 'package:user_app/features/auth/providers/auth_provider.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/notification_service.dart';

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
      timestamp: parseApiDateTimeToLocal(json['sent_at']?.toString() ?? ''),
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

final notificationsProvider =
    StateNotifierProvider<NotificationsNotifier, AsyncValue<List<BhojanNotification>>>((ref) {
  return NotificationsNotifier(ref);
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
  final Ref _ref;

  NotificationsNotifier(this._ref) : super(const AsyncValue.loading()) {
    load();
  }

  Future<void> load() async => _load();

  Future<void> _load() async {
    if (state is AsyncLoading && state.hasValue) return; // Already loading
    state = const AsyncValue.loading();
    try {
      final response = await _ref.read(notificationsDataServiceProvider).list(limit: 50);
      final mapped = response.items.map(_mapToModel).toList();
      debugPrint('[Notifications] Loaded ${mapped.length} notifications. Unread=${response.unreadCount}');
      state = AsyncValue.data(mapped);
    } on DioException catch (e, st) {
      final code = e.response?.statusCode;
      debugPrint('[Notifications] DioError: $code - ${e.message}');
      if (code == 401 || code == 403) {
        state = AsyncValue.error(
          'Notifications are not available for this account.',
          st,
        );
        return;
      }
      state = AsyncValue.error(
        e.response?.data?['message']?.toString() ?? e.message ?? 'Failed to load notifications.',
        st,
      );
    } catch (e, st) {
      debugPrint('[Notifications] Unknown Error: $e');
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> markAsRead(String id) async {
    final previous = state;
    if (state.hasValue) {
      state = AsyncValue.data(
        state.value!.map((n) => n.id == id ? n.copyWith(isRead: true) : n).toList(),
      );
    }
    try {
      await _ref.read(notificationsDataServiceProvider).markRead(id);
    } catch (_) {
      state = previous;
    }
  }

  Future<void> markBroadcastOpened(String broadcastId) async {
    try {
      await _ref.read(apiClientProvider).patch('/notifications/broadcasts/$broadcastId/opened');
    } catch (_) {}
  }

  Future<void> markAllAsRead() async {
    final previous = state;
    if (state.hasValue) {
      state = AsyncValue.data(
        state.value!.map((n) => n.copyWith(isRead: true)).toList(),
      );
    }
    try {
      await _ref.read(notificationsDataServiceProvider).markAllRead();
    } catch (_) {
      state = previous;
    }
  }

  Future<void> clearAll() async {
    final previous = state;
    state = const AsyncValue.data([]);
    try {
      await _ref.read(notificationsDataServiceProvider).clearAll();
    } catch (_) {
      state = previous;
      rethrow;
    }
  }

  Future<void> refresh() => _load();

  BhojanNotification _mapToModel(NotificationLogDto dto) {
    final data = dto.data;
    final deepLink = data != null && data['deep_link'] is String
        ? data['deep_link'] as String
        : (dto.type == 'ORDER_UPDATE' && data?['order_id'] is String)
            ? '/orders/${data!['order_id']}/track'
            : null;
    final broadcastId = dto.data != null && dto.data!['broadcast_id'] is String
        ? dto.data!['broadcast_id'] as String
        : null;
    return BhojanNotification(
      id: dto.id,
      title: dto.title,
      body: dto.body,
      timestamp: dto.sentAt,
      category: _categoryFromType(dto.type),
      isRead: dto.isRead,
      deepLink: deepLink,
      broadcastId: broadcastId,
    );
  }

  NotificationCategory _categoryFromType(String? type) {
    final key = (type ?? '').toUpperCase();
    if (key.contains('ORDER')) return NotificationCategory.orders;
    if (key.contains('PROMO') || key.contains('OFFER') || key.contains('BROADCAST')) {
      return NotificationCategory.offers;
    }
    return NotificationCategory.system;
  }
}

