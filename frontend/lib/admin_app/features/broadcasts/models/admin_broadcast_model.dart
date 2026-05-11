import 'package:bhojan_frontend/core/utils/api_datetime.dart';

enum BroadcastStatus { queued, sent, failed, scheduled }

class AdminBroadcastModel {
  final String id;
  final String title;
  final String body;
  final List<String> channels;
  final String segmentType;
  final String sentBy;
  final DateTime sentAt;
  final int totalSent;
  final int deliveredCount;
  final int openedCount;
  final double ctrPct;
  final BroadcastStatus status;

  AdminBroadcastModel({
    required this.id,
    required this.title,
    required this.body,
    required this.channels,
    required this.segmentType,
    required this.sentBy,
    required this.sentAt,
    required this.totalSent,
    required this.deliveredCount,
    required this.openedCount,
    required this.ctrPct,
    required this.status,
  });

  factory AdminBroadcastModel.fromJson(Map<String, dynamic> json) {
    return AdminBroadcastModel(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      body: json['body'] ?? '',
      channels: ['PUSH'], // Default to PUSH for now as per backend
      segmentType: json['segment_type'] ?? 'ALL',
      sentBy: json['sent_by'] ?? 'System',
      sentAt: json['sent_at'] != null
          ? parseApiDateTimeToLocal(json['sent_at'].toString())
          : DateTime.now(),
      totalSent: json['total_sent'] ?? 0,
      deliveredCount: json['delivered_count'] ?? 0,
      openedCount: json['opened_count'] ?? 0,
      ctrPct: (json['ctr_pct'] as num?)?.toDouble() ?? 0.0,
      status: json['sent_at'] != null ? BroadcastStatus.sent : BroadcastStatus.queued,
    );
  }

  factory AdminBroadcastModel.mock() => AdminBroadcastModel(
    id: 'BR-001',
    title: 'Lunch Offer Alert!',
    body: 'Get 20% off on all orders today at Green Bites.',
    channels: ['PUSH', 'EMAIL'],
    segmentType: 'SPECIFIC_VENDOR',
    sentBy: 'Nandan S',
    sentAt: DateTime.now().subtract(const Duration(days: 1)),
    totalSent: 248,
    deliveredCount: 241,
    openedCount: 87,
    ctrPct: 36.1,
    status: BroadcastStatus.sent,
  );
}
