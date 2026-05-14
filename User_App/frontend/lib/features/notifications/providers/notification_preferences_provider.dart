import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';

import '../services/notification_service.dart';

class NotificationPreferencesState {
  final bool isLoading;
  final bool isSaving;
  final NotificationPref? pref;
  final String? error;

  const NotificationPreferencesState({
    this.isLoading = false,
    this.isSaving = false,
    this.pref,
    this.error,
  });

  NotificationPreferencesState copyWith({
    bool? isLoading,
    bool? isSaving,
    NotificationPref? pref,
    String? error,
  }) {
    return NotificationPreferencesState(
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      pref: pref ?? this.pref,
      error: error,
    );
  }
}

class NotificationPreferencesNotifier extends StateNotifier<NotificationPreferencesState> {
  final Ref _ref;

  NotificationPreferencesNotifier(this._ref)
      : super(const NotificationPreferencesState(isLoading: true)) {
    load();
  }

  Future<void> load() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final pref = await _ref.read(notificationsDataServiceProvider).getPreferences();
      state = state.copyWith(isLoading: false, pref: pref);
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) {
        state = state.copyWith(
          isLoading: false,
          error: 'Notification preferences are not available for this account.',
        );
        return;
      }
      state = state.copyWith(
        isLoading: false,
        error: e.response?.data?['message']?.toString() ?? e.message ?? 'Failed to load preferences.',
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void updateLocal(NotificationPref pref) {
    state = state.copyWith(pref: pref, error: null);
  }

  Future<bool> save() async {
    final pref = state.pref;
    if (pref == null) return false;
    state = state.copyWith(isSaving: true, error: null);
    try {
      final saved = await _ref.read(notificationsDataServiceProvider).updatePreferences(pref);
      state = state.copyWith(isSaving: false, pref: saved);
      return true;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      state = state.copyWith(
        isSaving: false,
        error: (code == 401 || code == 403)
            ? 'You do not have permission to update notification preferences.'
            : (e.response?.data?['message']?.toString() ?? e.message ?? 'Failed to save preferences.'),
      );
      return false;
    } catch (e) {
      state = state.copyWith(isSaving: false, error: e.toString());
      return false;
    }
  }
}

final notificationPreferencesProvider =
    StateNotifierProvider<NotificationPreferencesNotifier, NotificationPreferencesState>((ref) {
  return NotificationPreferencesNotifier(ref);
});
