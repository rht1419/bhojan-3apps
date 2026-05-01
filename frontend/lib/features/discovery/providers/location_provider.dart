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
  final DiscoveryServiceInterface _service;
  final StorageService _storage;

  static const String _locationKey = 'saved_location';

  LocationNotifier(this._service, this._storage)
      : super(const LocationSelectionState()) {
    _loadSavedLocation();
  }

  /// Load persisted location from secure storage on startup.
  Future<void> _loadSavedLocation() async {
    try {
      final json = await _storage.read(_locationKey);
      if (json != null) {
        final map = jsonDecode(json) as Map<String, dynamic>;
        state = state.copyWith(savedLocation: LocationState.fromJson(map));
      }
    } catch (_) {
      // No saved location — stay with null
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
        await _service.setDefaultLocation(siteId: location.siteId);
      }
      // Always persist locally for this session
      await _storage.write(
        _locationKey,
        jsonEncode(location.toJson()),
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

  /// Clear saved location (e.g., on logout).
  Future<void> clearLocation() async {
    await _storage.delete(_locationKey);
    state = const LocationSelectionState();
  }
}

// ── Providers ───────────────────────────────────────────────────────

final locationNotifierProvider =
    StateNotifierProvider<LocationNotifier, LocationSelectionState>((ref) {
  return LocationNotifier(
    ref.watch(discoveryServiceProvider),
    ref.watch(storageServiceProvider),
  );
});

/// Fetches all sites for a given tenant.
final tenantSitesProvider =
    FutureProvider.family<List<TenantSiteModel>, String>((ref, tenantId) async {
  return await ref.read(discoveryServiceProvider).getSites(tenantId: tenantId);
});
