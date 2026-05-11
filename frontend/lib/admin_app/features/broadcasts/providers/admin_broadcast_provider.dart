import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/admin_app/features/broadcasts/models/admin_broadcast_model.dart';
import 'package:bhojan_frontend/admin_app/features/broadcasts/services/admin_broadcast_service.dart';

class AdminBroadcastState {
  final List<AdminBroadcastModel> broadcasts;
  final bool isLoading;
  final String? error;

  AdminBroadcastState({required this.broadcasts, this.isLoading = false, this.error});

  AdminBroadcastState copyWith({List<AdminBroadcastModel>? broadcasts, bool? isLoading, String? error}) {
    return AdminBroadcastState(
      broadcasts: broadcasts ?? this.broadcasts,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class AdminBroadcastNotifier extends StateNotifier<AdminBroadcastState> {
  final AdminBroadcastService _service;

  AdminBroadcastNotifier(this._service) : super(AdminBroadcastState(broadcasts: [])) {
    loadBroadcasts();
  }

  Future<void> loadBroadcasts() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final broadcasts = await _service.listBroadcasts();
      state = state.copyWith(broadcasts: broadcasts, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> createBroadcast(Map<String, dynamic> data) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _service.createBroadcast(data);
      await loadBroadcasts();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }

  Future<void> deleteBroadcast(String id) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      await _service.deleteBroadcast(id);
      await loadBroadcasts();
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      rethrow;
    }
  }
}

final adminBroadcastProvider = StateNotifierProvider<AdminBroadcastNotifier, AdminBroadcastState>((ref) {
  final service = ref.watch(adminBroadcastServiceProvider);
  return AdminBroadcastNotifier(service);
});
