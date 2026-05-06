import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/admin_app/features/broadcasts/models/admin_broadcast_model.dart';

class AdminBroadcastState {
  final List<AdminBroadcastModel> broadcasts;
  final bool isLoading;

  AdminBroadcastState({required this.broadcasts, this.isLoading = false});

  AdminBroadcastState copyWith({List<AdminBroadcastModel>? broadcasts, bool? isLoading}) {
    return AdminBroadcastState(
      broadcasts: broadcasts ?? this.broadcasts,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

class AdminBroadcastNotifier extends StateNotifier<AdminBroadcastState> {
  AdminBroadcastNotifier() : super(AdminBroadcastState(broadcasts: [])) {
    loadBroadcasts();
  }

  Future<void> loadBroadcasts() async {
    state = state.copyWith(isLoading: true);
    await Future.delayed(const Duration(milliseconds: 800));
    
    state = state.copyWith(
      broadcasts: [
        AdminBroadcastModel.mock(),
        AdminBroadcastModel(
          id: 'BR-002',
          title: 'Dinner Special',
          body: 'Order your dinner now and get free delivery.',
          channels: ['PUSH'],
          segmentType: 'ALL',
          sentBy: 'Sarah K',
          sentAt: DateTime.now().subtract(const Duration(hours: 5)),
          totalSent: 1200,
          deliveredCount: 1150,
          openedCount: 450,
          ctrPct: 39.1,
          status: BroadcastStatus.sent,
        ),
      ],
      isLoading: false,
    );
  }

  Future<void> createBroadcast(Map<String, dynamic> data) async {
    state = state.copyWith(isLoading: true);
    // Simulated EP-157
    await Future.delayed(const Duration(seconds: 1));
    
    final newBroadcast = AdminBroadcastModel(
      id: 'BR-${DateTime.now().millisecond}',
      title: data['title'],
      body: data['body'],
      channels: List<String>.from(data['channels']),
      segmentType: data['segmentType'],
      sentBy: 'Admin (SA)',
      sentAt: DateTime.now(),
      totalSent: 0,
      deliveredCount: 0,
      openedCount: 0,
      ctrPct: 0,
      status: BroadcastStatus.queued,
    );

    state = state.copyWith(
      broadcasts: [newBroadcast, ...state.broadcasts],
      isLoading: false,
    );
  }
}

final adminBroadcastProvider = StateNotifierProvider<AdminBroadcastNotifier, AdminBroadcastState>((ref) {
  return AdminBroadcastNotifier();
});
