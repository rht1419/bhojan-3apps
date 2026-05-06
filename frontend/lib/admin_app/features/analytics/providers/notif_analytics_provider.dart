import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:bhojan_frontend/admin_app/features/analytics/models/notif_analytics_model.dart';

class AdminNotifAnalyticsState {
  final NotifAnalyticsKPIs kpis;
  final List<NotifTrendPoint> trend;
  final List<NotifTemplatePerformance> templates;
  final bool isLoading;
  final List<String> availableTenants;

  AdminNotifAnalyticsState({
    required this.kpis,
    required this.trend,
    required this.templates,
    this.isLoading = false,
    this.availableTenants = const ['ALL'],
  });

  AdminNotifAnalyticsState copyWith({
    NotifAnalyticsKPIs? kpis,
    List<NotifTrendPoint>? trend,
    List<NotifTemplatePerformance>? templates,
    bool? isLoading,
    List<String>? availableTenants,
  }) {
    return AdminNotifAnalyticsState(
      kpis: kpis ?? this.kpis,
      trend: trend ?? this.trend,
      templates: templates ?? this.templates,
      isLoading: isLoading ?? this.isLoading,
      availableTenants: availableTenants ?? this.availableTenants,
    );
  }
}

class AdminNotifAnalyticsNotifier extends StateNotifier<AdminNotifAnalyticsState> {
  AdminNotifAnalyticsNotifier() : super(AdminNotifAnalyticsState(
    kpis: NotifAnalyticsKPIs(totalSent: 0, deliveryRate: 0, openRate: 0, ctr: 0),
    trend: [],
    templates: [],
  )) {
    loadAnalytics();
  }

  Future<void> loadAnalytics({String? tenantId, DateTimeRange? dateRange}) async {
    state = state.copyWith(isLoading: true);
    // Simulated EP-155, EP-156
    await Future.delayed(const Duration(seconds: 1));

    final mockTrend = List.generate(7, (i) => NotifTrendPoint(
      date: DateTime.now().subtract(Duration(days: 6 - i)),
      volume: 1500 + (i * 200),
      openRate: 20.0 + (i * 1.5),
      clickRate: 5.0 + (i * 0.8),
    ));

    final mockTemplates = [
      NotifTemplatePerformance(name: 'Order Confirmation', type: 'Transactional', sent: 8500, openRate: 88.5, ctr: 12.4),
      NotifTemplatePerformance(name: 'Lunch Reminder', type: 'Marketing', sent: 4200, openRate: 32.1, ctr: 15.2),
      NotifTemplatePerformance(name: 'Refund Success', type: 'Transactional', sent: 350, openRate: 95.0, ctr: 5.0),
      NotifTemplatePerformance(name: 'Weekend Offer', type: 'Promotion', sent: 12000, openRate: 18.4, ctr: 6.2),
    ];

    state = state.copyWith(
      kpis: NotifAnalyticsKPIs.mock(),
      trend: mockTrend,
      templates: mockTemplates,
      availableTenants: ['ALL', 'Acme Corp', 'Globex Inc', 'Soylent Corp'],
      isLoading: false,
    );
  }

  Future<void> exportCSV() async {
    // Simulated EP-157 (not specified but logical)
    await Future.delayed(const Duration(milliseconds: 500));
  }
}

final adminNotifAnalyticsProvider = StateNotifierProvider<AdminNotifAnalyticsNotifier, AdminNotifAnalyticsState>((ref) {
  return AdminNotifAnalyticsNotifier();
});
