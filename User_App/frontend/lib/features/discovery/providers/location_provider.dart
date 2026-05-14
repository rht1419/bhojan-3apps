import 'package:user_app/core/utils/storage_service.dart';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/utils/storage_service.dart';
import '../../auth/providers/auth_provider.dart';
import '../models/tenant_site_model.dart';
import '../services/discovery_service.dart';

// ── Location State ──────────────────────────────────────────────────

class LocationSelectionState {
  final LocationState? savedLocation;
  final bool isLoading;
  final String? errorMessage;

  const LocationSelectionState({
    this.savedLocation,
    this.isLoading = false,
    this.errorMessage,
  });

  bool get hasLocation => savedLocation != null;

  LocationSelectionState copyWith({
    LocationState? savedLocation,
    bool? isLoading,
    String? errorMessage,
  }) {
    return LocationSelectionState(
      savedLocation: savedLocation ?? this.savedLocation,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
    );
  }
}

// ── Location Notifier ───────────────────────────────────────────────

class LocationNotifier extends StateNotifier<LocationSelectionState> {
  final Ref _ref;
  final DiscoveryServiceInterface _service;
  final StorageService _storage;

  static const String _locationKey = 'saved_location';

  LocationNotifier(this._ref, this._service, this._storage)
      : super(const LocationSelectionState()) {
    _ref.listen<AuthState>(authNotifierProvider, (prev, next) {
      if (next.status == AuthStatus.authenticated) {
        _loadSavedLocation();
      }
      if (next.status == AuthStatus.unauthenticated &&
          prev != null &&
          prev.status != AuthStatus.unauthenticated &&
          prev.status != AuthStatus.initial) {
        state = const LocationSelectionState();
      }
    });

    final auth = _ref.read(authNotifierProvider);
    if (auth.status == AuthStatus.authenticated) {
      _loadSavedLocation();
    }
  }

  /// Load persisted location from secure storage on startup / login.
  Future<void> _loadSavedLocation() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final json = await _storage.read(_locationKey);
      if (json == null) {
        state = state.copyWith(isLoading: false);
        return;
      }
      final map = jsonDecode(json) as Map<String, dynamic>;
      final loc = LocationState.fromJson(map);
      final prefsUserId = map['prefs_user_id'] as String?;
      final user = _ref.read(authNotifierProvider).user;
      if (user != null) {
        if (prefsUserId != null && prefsUserId != user.id) {
          state = state.copyWith(isLoading: false);
          return;
        }
        if (prefsUserId == null &&
            user.role == 'USER' &&
            (user.tenantId?.isNotEmpty ?? false) &&
            loc.tenantId != user.tenantId) {
          state = state.copyWith(isLoading: false);
          return;
        }
      }
      state = state.copyWith(savedLocation: loc, isLoading: false);
    } catch (_) {
      // No saved location — stay with null
      state = state.copyWith(isLoading: false);
    }
  }

  /// Set the selected location and optionally save as default.
  Future<void> setLocation({
    required LocationState location,
    bool setAsDefault = false,
  }) async {
    state = state.copyWith(isLoading: true);
    try {
      if (setAsDefault) {
        await _service.setDefaultLocation(
          tenantId: location.tenantId,
          siteId: location.siteId,
        );
      }
      final userId = _ref.read(authNotifierProvider).user?.id;
      final payload = <String, dynamic>{
        ...location.toJson(),
        if (userId != null) 'prefs_user_id': userId,
      };
      await _storage.write(
        _locationKey,
        jsonEncode(payload),
      );
      state = state.copyWith(
        savedLocation: location,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to save location. Please try again.',
      );
    }
  }

  /// Clear saved location (e.g., explicit reset — not used on normal logout).
  Future<void> clearLocation() async {
    await _storage.delete(_locationKey);
    state = const LocationSelectionState();
  }
}

// ── Providers ───────────────────────────────────────────────────────

final locationNotifierProvider =
    StateNotifierProvider<LocationNotifier, LocationSelectionState>((ref) {
  return LocationNotifier(
    ref,
    ref.watch(discoveryServiceProvider),
    ref.watch(storageServiceProvider),
  );
});

/// Fetches all sites for a given tenant.
final tenantSitesProvider =
    FutureProvider.family<List<TenantSiteModel>, String>((ref, tenantId) async {
  return await ref.read(discoveryServiceProvider).getSites(tenantId: tenantId);
});

