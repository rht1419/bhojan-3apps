import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

enum RealtimeStatus { connected, reconnecting, offline }

class RealtimeConnectionBanner extends StatefulWidget {
  final RealtimeStatus status;

  const RealtimeConnectionBanner({super.key, required this.status});

  @override
  State<RealtimeConnectionBanner> createState() => _RealtimeConnectionBannerState();
}

class _RealtimeConnectionBannerState extends State<RealtimeConnectionBanner> {
  bool _isVisible = true;

  @override
  void didUpdateWidget(covariant RealtimeConnectionBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.status != oldWidget.status) {
      setState(() => _isVisible = true);
      if (widget.status == RealtimeStatus.connected) {
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted && widget.status == RealtimeStatus.connected) {
            setState(() => _isVisible = false);
          }
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.status == RealtimeStatus.connected) {
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted && widget.status == RealtimeStatus.connected) {
          setState(() => _isVisible = false);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isVisible) return const SizedBox.shrink();

    Color bgColor;
    String text;
    IconData icon;

    switch (widget.status) {
      case RealtimeStatus.connected:
        bgColor = Colors.green.shade600;
        text = 'Connected to Live Feed';
        icon = Icons.wifi;
        break;
      case RealtimeStatus.reconnecting:
        bgColor = Colors.orange.shade600;
        text = 'Reconnecting...';
        icon = Icons.wifi_protected_setup;
        break;
      case RealtimeStatus.offline:
        bgColor = Colors.red.shade600;
        text = 'Offline - Attempting to reconnect';
        icon = Icons.wifi_off;
        break;
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: double.infinity,
      color: bgColor,
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: Colors.white, size: 14),
          const SizedBox(width: 8),
          Text(
            text,
            style: GoogleFonts.manrope(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

