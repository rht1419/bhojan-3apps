import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/app_config.dart';

/// Realtime topic for Module 2 menu OOS broadcasts (`menu:{vendor_profile_id}`).
String menuOosChannelName(String vendorProfileId) => 'menu:$vendorProfileId';

/// Unwraps server broadcast envelope: inner fields may live under `payload` or at top level.
Map<String, dynamic>? unwrapMenuOosPayload(Map<String, dynamic> envelope) {
  final nested = envelope['payload'];
  if (nested is Map) {
    return Map<String, dynamic>.from(nested);
  }
  if (envelope.containsKey('item_id') || envelope.containsKey('itemId')) {
    return Map<String, dynamic>.from(envelope);
  }
  return null;
}

/// Invokes [onMatch] when [envelope] is a valid `oos` message for [expectedVendorProfileId].
void handleMenuOosPayload(
  Map<String, dynamic> envelope, {
  required String expectedVendorProfileId,
  required void Function(String itemId, bool isAvailable) onMatch,
}) {
  final data = unwrapMenuOosPayload(envelope);
  if (data == null) return;
  final vid = data['vendor_id']?.toString();
  if (vid != null && vid.isNotEmpty && vid != expectedVendorProfileId) {
    return;
  }
  final itemId = data['item_id']?.toString() ?? data['itemId']?.toString();
  if (itemId == null || itemId.isEmpty) return;
  final raw = data['is_available'] ?? data['isAvailable'];
  final bool isAvailable;
  if (raw is bool) {
    isAvailable = raw;
  } else if (raw is num) {
    isAvailable = raw != 0;
  } else if (raw is String) {
    isAvailable = raw.toLowerCase() == 'true' || raw == '1';
  } else {
    isAvailable = false;
  }
  onMatch(itemId, isAvailable);
}

/// Long-lived subscription to menu availability broadcast (event `oos`).
///
/// Call only when [AppConfig.supabaseRealtimeEnabled] is true (Supabase initialized in [main]).
class MenuOosRealtimeSubscription {
  MenuOosRealtimeSubscription._(this._channel);

  final RealtimeChannel _channel;

  static MenuOosRealtimeSubscription? subscribe({
    required String vendorProfileId,
    required void Function(String itemId, bool isAvailable) onAvailability,
    void Function(bool isOpen)? onVendorStatus,
  }) {
    if (!AppConfig.supabaseRealtimeEnabled) return null;
    final channel = Supabase.instance.client.channel(menuOosChannelName(vendorProfileId));
    channel
        .onBroadcast(
          event: 'oos',
          callback: (payload) {
            handleMenuOosPayload(
              payload,
              expectedVendorProfileId: vendorProfileId,
              onMatch: onAvailability,
            );
          },
        )
        .onBroadcast(
          event: 'status',
          callback: (payload) {
            if (onVendorStatus == null) return;
            final data = unwrapMenuOosPayload(payload);
            if (data == null) return;
            final isOpen = data['is_open'] as bool?;
            if (isOpen != null) {
              onVendorStatus(isOpen);
            }
          },
        )
        .subscribe();
    return MenuOosRealtimeSubscription._(channel);
  }

  Future<void> cancel() async {
    await Supabase.instance.client.removeChannel(_channel);
  }
}




