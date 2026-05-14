import 'package:vendor_app/core/api/api_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../features/auth/providers/vendor_auth_provider.dart';
import '../../../core/api/api_client.dart';
import '../services/vendor_notification_prefs_api_service.dart';

final vendorNotificationPrefsApiProvider =
    Provider<VendorNotificationPrefsApiService>((ref) {
  return VendorNotificationPrefsApiService(ref.watch(apiClientProvider));
});

/// NOTIF-V01 — mirrors `VendorNotificationPref` + sensible defaults.
class VendorNotificationPrefsState {
  final bool pushEnabled;
  final bool soundEnabled;
  final int volumeLevel;
  final int repeatIntervalSeconds;
  final bool newOrder;
  final bool orderCancelled;
  final bool orderReady;
  final bool lowStock;
  final bool dailySummary;

  final bool loading;
  final bool saving;
  final String? errorMessage;

  const VendorNotificationPrefsState({
    this.pushEnabled = true,
    this.soundEnabled = true,
    this.volumeLevel = 80,
    this.repeatIntervalSeconds = 30,
    this.newOrder = true,
    this.orderCancelled = true,
    this.orderReady = true,
    this.lowStock = false,
    this.dailySummary = false,
    this.loading = false,
    this.saving = false,
    this.errorMessage,
  });

  VendorNotificationPrefsState copyWith({
    bool? pushEnabled,
    bool? soundEnabled,
    int? volumeLevel,
    int? repeatIntervalSeconds,
    bool? newOrder,
    bool? orderCancelled,
    bool? orderReady,
    bool? lowStock,
    bool? dailySummary,
    bool? loading,
    bool? saving,
    String? errorMessage,
    bool clearError = false,
  }) {
    return VendorNotificationPrefsState(
      pushEnabled: pushEnabled ?? this.pushEnabled,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      volumeLevel: volumeLevel ?? this.volumeLevel,
      repeatIntervalSeconds:
          repeatIntervalSeconds ?? this.repeatIntervalSeconds,
      newOrder: newOrder ?? this.newOrder,
      orderCancelled: orderCancelled ?? this.orderCancelled,
      orderReady: orderReady ?? this.orderReady,
      lowStock: lowStock ?? this.lowStock,
      dailySummary: dailySummary ?? this.dailySummary,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  Map<String, dynamic> toPatchBody() {
    return {
      'push_enabled': pushEnabled,
      'sound_enabled': soundEnabled,
      'volume_level': volumeLevel,
      'repeat_interval_seconds': repeatIntervalSeconds,
      'new_order': newOrder,
      'order_cancelled': orderCancelled,
      'order_ready': orderReady,
      'low_stock': lowStock,
      'daily_summary': dailySummary,
    };
  }

  factory VendorNotificationPrefsState.fromJson(Map<String, dynamic> j) {
    bool b(String key, bool def) {
      final v = j[key];
      if (v is bool) return v;
      return def;
    }

    int i(String key, int def) {
      final v = j[key];
      if (v is int) return v;
      if (v is num) return v.toInt();
      return def;
    }

    return VendorNotificationPrefsState(
      pushEnabled: b('push_enabled', true),
      soundEnabled: b('sound_enabled', true),
      volumeLevel: i('volume_level', 80).clamp(0, 100),
      repeatIntervalSeconds:
          i('repeat_interval_seconds', 30).clamp(10, 300),
      newOrder: b('new_order', true),
      orderCancelled: b('order_cancelled', true),
      orderReady: b('order_ready', true),
      lowStock: b('low_stock', false),
      dailySummary: b('daily_summary', false),
    );
  }
}

class VendorNotificationPrefsNotifier
    extends StateNotifier<VendorNotificationPrefsState> {
  VendorNotificationPrefsNotifier(this._api)
      : super(const VendorNotificationPrefsState());

  final VendorNotificationPrefsApiService _api;

  Future<void> load() async {
    state = state.copyWith(loading: true, clearError: true);
    try {
      final json = await _api.getNotificationPrefs();
      state = VendorNotificationPrefsState.fromJson(json).copyWith(
        loading: false,
      );
    } catch (e) {
      state = state.copyWith(
        loading: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  void setPushEnabled(bool v) => state = state.copyWith(pushEnabled: v);
  void setSoundEnabled(bool v) => state = state.copyWith(soundEnabled: v);
  void setVolumeLevel(int v) =>
      state = state.copyWith(volumeLevel: v.clamp(0, 100));
  void setRepeatSeconds(int v) =>
      state = state.copyWith(repeatIntervalSeconds: v.clamp(10, 300));
  void setNewOrder(bool v) => state = state.copyWith(newOrder: v);
  void setOrderCancelled(bool v) => state = state.copyWith(orderCancelled: v);
  void setOrderReady(bool v) => state = state.copyWith(orderReady: v);
  void setLowStock(bool v) => state = state.copyWith(lowStock: v);
  void setDailySummary(bool v) => state = state.copyWith(dailySummary: v);

  Future<bool> save() async {
    state = state.copyWith(saving: true, clearError: true);
    try {
      final updated =
          await _api.updateNotificationPrefs(state.toPatchBody());
      state = VendorNotificationPrefsState.fromJson(updated).copyWith(
        saving: false,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        saving: false,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
      return false;
    }
  }

  Future<String?> sendTestPush() async {
    try {
      final res = await _api.sendTestPush();
      final sent = res['sent'] == true;
      if (!sent) {
        return res['reason']?.toString() ??
            'Could not send test notification.';
      }
      return null;
    } catch (e) {
      return e.toString().replaceFirst('Exception: ', '');
    }
  }
}

final vendorNotificationPrefsNotifierProvider = StateNotifierProvider<
    VendorNotificationPrefsNotifier, VendorNotificationPrefsState>((ref) {
  return VendorNotificationPrefsNotifier(
    ref.watch(vendorNotificationPrefsApiProvider),
  );
});


