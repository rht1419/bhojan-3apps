import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

enum OpsOrderStatus { placed, accepted, preparing, ready, completed, cancelled, rejected }

class StatusChip extends StatelessWidget {
  final OpsOrderStatus status;

  const StatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _getBgColor(status),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        _getLabel(status),
        style: GoogleFonts.manrope(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: _getTextColor(status),
        ),
      ),
    );
  }

  String _getLabel(OpsOrderStatus status) {
    return status.name.toUpperCase();
  }

  Color _getBgColor(OpsOrderStatus status) {
    switch (status) {
      case OpsOrderStatus.placed: return Colors.blue.shade50;
      case OpsOrderStatus.accepted: return Colors.indigo.shade50;
      case OpsOrderStatus.preparing: return Colors.orange.shade50;
      case OpsOrderStatus.ready: return Colors.green.shade50;
      case OpsOrderStatus.completed: return Colors.grey.shade200;
      case OpsOrderStatus.cancelled:
      case OpsOrderStatus.rejected: return Colors.red.shade50;
    }
  }

  Color _getTextColor(OpsOrderStatus status) {
    switch (status) {
      case OpsOrderStatus.placed: return Colors.blue.shade700;
      case OpsOrderStatus.accepted: return Colors.indigo.shade700;
      case OpsOrderStatus.preparing: return Colors.orange.shade800;
      case OpsOrderStatus.ready: return Colors.green.shade700;
      case OpsOrderStatus.completed: return Colors.grey.shade700;
      case OpsOrderStatus.cancelled:
      case OpsOrderStatus.rejected: return Colors.red.shade700;
    }
  }
}

