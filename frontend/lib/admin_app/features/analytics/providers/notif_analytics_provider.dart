import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/core/utils/api_datetime.dart';
import 'package:bhojan_frontend/admin_app/features/analytics/models/notif_analytics_model.dart';
import 'package:bhojan_frontend/admin_app/features/analytics/services/admin_analytics_service.dart';

class AdminNotifAnalyticsState {
  final NotifAnalyticsKPIs kpis;
  final List<NotifTrendPoint> trend;
  final List<NotifTemplatePerformance> templates;
  final Map<String, ChannelStats> byChannel;
  final bool isLoading;
  final List<String> availableTenants;
  final String? error;

  AdminNotifAnalyticsState({
    required this.kpis,
    required this.trend,
    required this.templates,
    this.byChannel = const {},
    this.isLoading = false,
    this.availableTenants = const ['ALL'],
    this.error,
  });

  AdminNotifAnalyticsState copyWith({
    NotifAnalyticsKPIs? kpis,
    List<NotifTrendPoint>? trend,
    List<NotifTemplatePerformance>? templates,
    Map<String, ChannelStats>? byChannel,
    bool? isLoading,
    List<String>? availableTenants,
    String? error,
  }) {
    return AdminNotifAnalyticsState(
      kpis: kpis ?? this.kpis,
      trend: trend ?? this.trend,
      templates: templates ?? this.templates,
      byChannel: byChannel ?? this.byChannel,
      isLoading: isLoading ?? this.isLoading,
      availableTenants: availableTenants ?? this.availableTenants,
      error: error ?? this.error,
    );
  }
}

class AdminNotifAnalyticsNotifier extends StateNotifier<AdminNotifAnalyticsState> {
  final AdminAnalyticsService _service;
  String? _currentTenantId;
  DateTimeRange? _currentDateRange;

  AdminNotifAnalyticsNotifier(this._service) : super(AdminNotifAnalyticsState(
    kpis: NotifAnalyticsKPIs(totalSent: 0, deliveryRate: 0, openRate: 0, ctr: 0),
    trend: [],
    templates: [],
  )) {
    loadAnalytics();
  }

  Future<void> loadAnalytics({String? tenantId, DateTimeRange? dateRange}) async {
    if (tenantId != null) _currentTenantId = tenantId;
    if (dateRange != null) _currentDateRange = dateRange;

    state = state.copyWith(isLoading: true, error: null);
    
    try {
      final data = await _service.getNotificationAnalytics(
        tenantId: _currentTenantId == 'ALL' ? null : _currentTenantId,
        from: _currentDateRange?.start.toIso8601String(),
        to: _currentDateRange?.end.toIso8601String(),
      );

      final kpisJson = data['kpis'] as Map<String, dynamic>;
      final trendJson = data['trend'] as List? ?? [];
      final templatesJson = data['templates'] as List? ?? [];
      final byChannelJson = data['byChannel'] as Map<String, dynamic>? ?? {};

      final byChannel = byChannelJson.map((key, value) => MapEntry(
        key,
        ChannelStats(
          sent: value['sent'] ?? 0,
          delivered: value['delivered'] ?? 0,
          opened: value['opened'] ?? 0,
        ),
      ));

      state = state.copyWith(
        kpis: NotifAnalyticsKPIs(
          totalSent: kpisJson['totalSent'] ?? 0,
          deliveryRate: (kpisJson['deliveryRate'] ?? 0).toDouble(),
          openRate: (kpisJson['openRate'] ?? 0).toDouble(),
          ctr: (kpisJson['ctr'] ?? 0).toDouble(),
        ),
        trend: trendJson.map((t) => NotifTrendPoint(
          date: parseApiDateTimeToLocal(t['date'].toString()),
          volume: t['volume'] ?? 0,
          openRate: (t['openRate'] ?? 0).toDouble(),
          clickRate: (t['clickRate'] ?? 0).toDouble(),
        )).toList(),
        templates: templatesJson.map((t) => NotifTemplatePerformance(
          name: t['name'] ?? '',
          type: t['type'] ?? '',
          sent: t['sent'] ?? 0,
          openRate: (t['openRate'] ?? 0).toDouble(),
          ctr: (t['ctr'] ?? 0).toDouble(),
        )).toList(),
        byChannel: byChannel,
        availableTenants: List<String>.from(data['availableTenants'] ?? ['ALL']),
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> exportCSV() async {
    try {
      await _service.exportNotificationAnalytics(
        tenantId: _currentTenantId == 'ALL' ? null : _currentTenantId,
        from: _currentDateRange?.start.toIso8601String(),
        to: _currentDateRange?.end.toIso8601String(),
      );
    } catch (e) {
      state = state.copyWith(error: 'Failed to export CSV: $e');
    }
  }
}

final adminNotifAnalyticsProvider = StateNotifierProvider<AdminNotifAnalyticsNotifier, AdminNotifAnalyticsState>((ref) {
  final service = ref.watch(adminAnalyticsServiceProvider);
  return AdminNotifAnalyticsNotifier(service);
});
