class NotifAnalyticsKPIs {
  final int totalSent;
  final double deliveryRate;
  final double openRate;
  final double ctr;

  NotifAnalyticsKPIs({
    required this.totalSent,
    required this.deliveryRate,
    required this.openRate,
    required this.ctr,
  });

  factory NotifAnalyticsKPIs.mock() => NotifAnalyticsKPIs(
    totalSent: 12500,
    deliveryRate: 98.4,
    openRate: 24.5,
    ctr: 8.2,
  );
}

class NotifTrendPoint {
  final DateTime date;
  final int volume;
  final double openRate;
  final double clickRate;

  NotifTrendPoint({
    required this.date,
    required this.volume,
    required this.openRate,
    required this.clickRate,
  });
}

class NotifTemplatePerformance {
  final String name;
  final String type;
  final int sent;
  final double openRate;
  final double ctr;

  NotifTemplatePerformance({
    required this.name,
    required this.type,
    required this.sent,
    required this.openRate,
    required this.ctr,
  });
}

class ChannelStats {
  final int sent;
  final int delivered;
  final int opened;

  ChannelStats({
    required this.sent,
    required this.delivered,
    required this.opened,
  });
}

class NotifAnalyticsData {
  final NotifAnalyticsKPIs kpis;
  final List<NotifTrendPoint> trend;
  final List<NotifTemplatePerformance> templates;
  final Map<String, ChannelStats> byChannel;
  final List<String> availableTenants;

  NotifAnalyticsData({
    required this.kpis,
    required this.trend,
    required this.templates,
    required this.byChannel,
    required this.availableTenants,
  });
}




