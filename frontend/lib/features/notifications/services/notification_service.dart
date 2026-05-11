import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/utils/api_datetime.dart';
import '../../../core/api/api_endpoints.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../vendor_app/auth/providers/vendor_auth_provider.dart';

class NotificationPref {
  final bool pushOrderUpdates;
  final bool emailOrderUpdates;
  final bool smsOrderUpdates;
  final bool pushPromotions;
  final bool pushBroadcasts;
  final bool emailDigest;

  const NotificationPref({
    required this.pushOrderUpdates,
    required this.emailOrderUpdates,
    required this.smsOrderUpdates,
    required this.pushPromotions,
    required this.pushBroadcasts,
    required this.emailDigest,
  });

  factory NotificationPref.fromJson(Map<String, dynamic> json) {
    bool asBool(dynamic value, {bool fallback = false}) {
      if (value is bool) return value;
      return fallback;
    }

    return NotificationPref(
      pushOrderUpdates: asBool(json['push_order_updates'], fallback: true),
      emailOrderUpdates: asBool(json['email_order_updates'], fallback: true),
      smsOrderUpdates: asBool(json['sms_order_updates']),
      pushPromotions: asBool(json['push_promotions'], fallback: true),
      pushBroadcasts: asBool(json['push_broadcasts'], fallback: true),
      emailDigest: asBool(json['email_digest']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'push_order_updates': pushOrderUpdates,
      'email_order_updates': emailOrderUpdates,
      'sms_order_updates': smsOrderUpdates,
      'push_promotions': pushPromotions,
      'push_broadcasts': pushBroadcasts,
      'email_digest': emailDigest,
    };
  }
}

class NotificationLogDto {
  final String id;
  final String title;
  final String body;
  final String? type;
  final bool isRead;
  final DateTime sentAt;
  final Map<String, dynamic>? data;

  const NotificationLogDto({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.isRead,
    required this.sentAt,
    this.data,
  });

  factory NotificationLogDto.fromJson(Map<String, dynamic> json) {
    final sentRaw = json['sent_at'] as String?;
    return NotificationLogDto(
      id: (json['id'] ?? '') as String,
      title: (json['title'] ?? '') as String,
      body: (json['body'] ?? '') as String,
      type: json['type'] as String?,
      isRead: (json['is_read'] as bool?) ?? false,
      sentAt: sentRaw != null
          ? (tryParseApiDateTimeToLocal(sentRaw) ?? DateTime.now())
          : DateTime.now(),
      data: (json['data'] as Map?)?.cast<String, dynamic>(),
    );
  }
}

class NotificationListResponse {
  final List<NotificationLogDto> items;
  final String? nextCursor;
  final int unreadCount;

  const NotificationListResponse({
    required this.items,
    required this.nextCursor,
    required this.unreadCount,
  });
}

class NotificationService {
  final ApiClient _client;
  final Ref _ref;

  NotificationService(this._client, this._ref);

  Future<NotificationListResponse> list({String? cursor, int limit = 30}) async {
    final res = await _client.get(
      ApiEndpoints.notifications,
      queryParameters: {
        if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
        'limit': limit,
      },
    );

    final body = res.data as Map<String, dynamic>;
    final payload = body['data'];

    // Backend can return either:
    // 1) { success, data: [ ... ] }
    // 2) { success, data: { data: [ ... ], next_cursor, unread_count } }
    final rows = payload is List
        ? payload
        : (payload is Map<String, dynamic> ? (payload['data'] as List?) : null) ??
            const [];
    final items = rows
        .whereType<Map>()
        .map((row) => NotificationLogDto.fromJson(Map<String, dynamic>.from(row)))
        .toList();

    final nextCursor = payload is Map<String, dynamic>
        ? payload['next_cursor'] as String?
        : body['next_cursor'] as String?;
    final unreadCountRaw = payload is Map<String, dynamic>
        ? payload['unread_count']
        : body['unread_count'];

    return NotificationListResponse(
      items: items,
      nextCursor: nextCursor,
      unreadCount: (unreadCountRaw as num?)?.toInt() ?? 0,
    );
  }

  Future<void> registerDevice({
    required String fcmToken,
    required String platform,
  }) async {
    final vendorState = _ref.read(vendorAuthNotifierProvider);
    final isVendor = vendorState.status == VendorAuthStatus.authenticated;
    final path = isVendor
        ? ApiEndpoints.vendorNotificationsRegisterDevice
        : ApiEndpoints.notificationsRegisterDevice;
    final appType = isVendor ? 'VENDOR' : 'USER';
    await _client.post(
      path,
      data: {
        'fcm_token': fcmToken,
        'platform': platform,
        'app_type': appType,
      },
    );
  }

  Future<void> markRead(String id) async {
    await _client.dio.patch(ApiEndpoints.notificationMarkRead(id));
  }

  Future<void> markAllRead() async {
    await _client.dio.patch(ApiEndpoints.notificationsMarkAllRead);
  }

  Future<int> clearAll() async {
    final res = await _client.dio.delete(ApiEndpoints.notificationsClearAll);
    final body = res.data;
    if (body is Map<String, dynamic>) {
      final raw = body['data'] ?? body;
      if (raw is Map && raw['deleted'] != null) {
        return (raw['deleted'] as num).toInt();
      }
    }
    return 0;
  }

  Future<NotificationPref> getPreferences() async {
    final res = await _client.get(ApiEndpoints.notificationPreferences);
    final body = res.data;
    final raw = body is Map<String, dynamic> ? (body['data'] ?? body) : body;
    if (raw is! Map) {
      throw StateError('Invalid notification preferences response');
    }
    return NotificationPref.fromJson(Map<String, dynamic>.from(raw));
  }

  Future<NotificationPref> updatePreferences(NotificationPref pref) async {
    final res = await _client.dio.patch(
      ApiEndpoints.notificationPreferences,
      data: pref.toJson(),
    );
    final body = res.data;
    final raw = body is Map<String, dynamic> ? (body['data'] ?? body) : body;
    if (raw is! Map) {
      throw StateError('Invalid notification preferences response');
    }
    return NotificationPref.fromJson(Map<String, dynamic>.from(raw));
  }
}

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return NotificationService(ref.read(apiClientProvider), ref);
});
