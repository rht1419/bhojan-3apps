import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/bhojan_error_state.dart';
import '../../../core/widgets/bhojan_skeleton_block.dart';
import '../models/order_tracker_model.dart';
import '../providers/order_tracker_provider.dart';

class OrderTrackerScreen extends ConsumerStatefulWidget {
  final String orderId;

  const OrderTrackerScreen({super.key, required this.orderId});

  @override
  ConsumerState<OrderTrackerScreen> createState() => _OrderTrackerScreenState();
}

class _OrderTrackerScreenState extends ConsumerState<OrderTrackerScreen> {
  double? _lastKnownTotal;

  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(orderTrackerProvider(widget.orderId));

    ref.listen(orderTrackerProvider(widget.orderId), (prev, next) {
      if (!next.hasValue) return;
      final newTotal = next.value!.totalAmount;
      if (_lastKnownTotal != null &&
          (_lastKnownTotal! - newTotal).abs() > 0.01) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Your order was updated by the vendor. New total: ₹${newTotal.toStringAsFixed(2)}',
            ),
            backgroundColor: Colors.amber.shade700,
            duration: const Duration(seconds: 6),
          ),
        );
      }
      _lastKnownTotal = newTotal;
    });

    return Scaffold(
      backgroundColor: const Color(0xFFFAF9F6), // Bone white from screenshot
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF004D2C)),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'Track Order',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: const Color(0xFF004D2C),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline, color: Color(0xFF004D2C)),
            onPressed: () {},
          ),
        ],
      ),
      body: stateAsync.when(
        data: (state) => _buildContent(context, state),
        loading: () => _buildSkeleton(),
        error: (err, _) => BhojanErrorState(
          title: 'Tracking Unavailable',
          message: 'Could not load the status of this order. Please try again.',
          onRetry: () => ref.invalidate(orderTrackerProvider(widget.orderId)),
        ),
      ),
      bottomNavigationBar: _buildBottomNav(context),
    );
  }

  Widget _buildContent(BuildContext context, OrderTrackerState state) {
    // Show terminal-failure banner for rejected/cancelled orders
    if (state.currentStatus == OrderStatus.rejected ||
        state.currentStatus == OrderStatus.cancelled) {
      final isRejected = state.currentStatus == OrderStatus.rejected;
      return Column(
        children: [
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isRejected ? Icons.cancel_outlined : Icons.block_outlined,
                        size: 64,
                        color: Colors.red.shade400,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      isRejected ? 'Order Rejected' : 'Order Cancelled',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: Colors.red.shade700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      isRejected
                          ? 'The vendor was unable to accept your order. A refund will be processed if payment was made.'
                          : 'This order has been cancelled. A refund will be processed if payment was made.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.manrope(
                        fontSize: 15,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    if (isRejected && state.rejectionReason != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, size: 18, color: Colors.red.shade400),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Reason: ${state.rejectionReason}',
                                style: GoogleFonts.manrope(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.red.shade700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 32),
                    ElevatedButton(
                      onPressed: () => context.go('/home'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF004D2C),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(40)),
                      ),
                      child: Text('Browse Menu', style: GoogleFonts.manrope(fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    // Normal tracking UI for active orders
    return Column(
      children: [
        if (state.hasBeenEdited)
          Container(
            width: double.infinity,
            color: Colors.amber.shade600,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                const Icon(Icons.edit_note, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Your order was updated by the vendor. New total: ₹${state.grandTotal.toStringAsFixed(2)}',
                    style: GoogleFonts.manrope(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // --- Estimated Delivery Card ---
              _buildETACard(state),
              const SizedBox(height: 24),
              
              // --- Order Status Section ---
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Order Status',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _buildTimeline(state),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // --- Order Summary ---
              _buildOrderSummaryCard(context, state),
              const SizedBox(height: 32),
            ],
          ),
        ),
        // --- Bottom Buttons ---
        _buildBottomButtons(context),
      ],
    );
  }

  Widget _buildETACard(OrderTrackerState state) {
    final etaLabel = switch (state.deliveryType) {
      DeliveryType.deskDelivery => 'ESTIMATED DELIVERY',
      _ => 'ESTIMATED READY',
    };
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F4EE), // Very light mint/grey
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Text(
            etaLabel,
            style: GoogleFonts.manrope(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.grey.shade600,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            DateFormat('h:mm a').format(state.estimatedReadyTime),
            style: GoogleFonts.plusJakartaSans(
              fontSize: 48,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF004D2C),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            DateFormat('EEE, MMM d, yyyy').format(state.estimatedReadyTime),
            style: GoogleFonts.manrope(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade600,
            ),
          ),
          if (state.placedAt != null) ...[
            const SizedBox(height: 8),
            Text(
              'Ordered ${DateFormat('EEE, MMM d • h:mm a').format(state.placedAt!)}',
              style: GoogleFonts.manrope(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade700,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.access_time, size: 16, color: Color(0xFF004D2C)),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  state.etaMins != null
                      ? 'Ready in ~${state.etaMins} mins'
                      : 'Arriving soon',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.manrope(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF004D2C),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: _getProgressValue(state.currentStatus),
              backgroundColor: Colors.grey.shade300,
              valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF6DE8AF)),
              minHeight: 8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderSummaryCard(BuildContext context, OrderTrackerState state) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F4EE).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Order Summary',
                style: GoogleFonts.manrope(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              GestureDetector(
                onTap: () => context.push('/orders/${state.orderId}'),
                child: Text(
                  'View Receipt',
                  style: GoogleFonts.manrope(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF004D2C),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: state.items.map((item) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Text(
                        '${item.quantity}x',
                        style: GoogleFonts.manrope(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          item.name,
                          style: GoogleFonts.manrope(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ),
                      Text(
                        '₹${item.totalPrice.toStringAsFixed(2)}',
                        style: GoogleFonts.manrope(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomButtons(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 20, right: 20, top: 20, bottom: MediaQuery.of(context).padding.bottom + 20
      ),
      child: SizedBox(
        width: double.infinity,
        height: 56,
        child: ElevatedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.chat_bubble_outline, size: 20),
          label: const Text('Contact Support'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF90F7C2), // Light mint
            foregroundColor: const Color(0xFF004D2C),
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(40)),
            textStyle: GoogleFonts.manrope(fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    return BottomNavigationBar(
      currentIndex: 1,
      onTap: (index) {
        if (index == 0) context.go('/home');
        if (index == 2) context.push('/favourites');
        if (index == 3) context.push('/profile');
      },
      type: BottomNavigationBarType.fixed,
      selectedItemColor: AppColors.primary,
      unselectedItemColor: Colors.grey.shade400,
      items: const [
        BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: 'EXPLORE'),
        BottomNavigationBarItem(icon: Icon(Icons.receipt_long_rounded), label: 'ORDERS'),
        BottomNavigationBarItem(icon: Icon(Icons.favorite_rounded), label: 'SAVED'),
        BottomNavigationBarItem(icon: Icon(Icons.person_outline_rounded), label: 'PROFILE'),
      ],
    );
  }

  Widget _buildTimeline(OrderTrackerState state) {
    final readySubtitle = state.currentStatus == OrderStatus.preparing
        ? 'Target ready around ${DateFormat('h:mm a').format(state.estimatedReadyTime)}'
        : null;
    final steps = [
      _StatusStep(
        status: OrderStatus.placed,
        title: 'Order Placed',
        time: state.timeline[OrderStatus.placed] ?? state.placedAt,
        icon: Icons.check_circle_outline,
      ),
      _StatusStep(
        status: OrderStatus.accepted,
        title: 'Order Accepted',
        time: state.timeline[OrderStatus.accepted],
        icon: Icons.receipt_long_outlined,
      ),
      _StatusStep(
        status: OrderStatus.preparing,
        title: 'Preparing your food',
        time: state.timeline[OrderStatus.preparing],
        subtitle: readySubtitle,
        icon: Icons.restaurant_outlined,
      ),
      _StatusStep(
        status: OrderStatus.ready,
        title: 'Ready for Pickup/Delivery',
        time: state.timeline[OrderStatus.ready],
        icon: Icons.inventory_2_outlined,
      ),
      _StatusStep(
        status: OrderStatus.completed,
        title: 'Completed',
        time: state.timeline[OrderStatus.completed],
        icon: Icons.home_outlined,
      ),
    ];

    return Column(
      children: List.generate(steps.length, (index) {
        final step = steps[index];
        final isCompleted = _isStatusCompleted(state.currentStatus, step.status);
        final isCurrent = state.currentStatus == step.status;
        final isLast = index == steps.length - 1;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isCurrent 
                        ? Colors.white 
                        : (isCompleted ? const Color(0xFF90F7C2) : const Color(0xFFF2F4EE)),
                    shape: BoxShape.circle,
                    border: isCurrent ? Border.all(color: Colors.grey.shade300, width: 6) : null,
                  ),
                  child: Icon(
                    step.icon,
                    size: 20,
                    color: isCompleted || isCurrent ? const Color(0xFF004D2C) : Colors.grey.shade400,
                  ),
                ),
                if (!isLast)
                  Container(
                    width: 2,
                    height: 40,
                    color: isCompleted ? const Color(0xFF90F7C2).withValues(alpha: 0.5) : Colors.grey.shade200,
                  ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      step.title,
                      style: GoogleFonts.manrope(
                        fontSize: 16,
                        fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w700,
                        color: isCompleted || isCurrent ? const Color(0xFF004D2C) : Colors.grey.shade400,
                      ),
                    ),
                    if (step.time != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        DateFormat('EEE, MMM d • h:mm a').format(step.time!),
                        style: GoogleFonts.manrope(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                    if (step.subtitle != null && isCurrent) ...[
                      const SizedBox(height: 4),
                      Text(
                        step.subtitle!,
                        style: GoogleFonts.manrope(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  bool _isStatusCompleted(OrderStatus current, OrderStatus target) {
    const order = [
      OrderStatus.placed,
      OrderStatus.accepted,
      OrderStatus.preparing,
      OrderStatus.ready,
      OrderStatus.completed,
    ];
    final currentIndex = order.indexOf(current);
    final targetIndex = order.indexOf(target);
    return currentIndex > targetIndex;
  }

  double _getProgressValue(OrderStatus status) {
    switch (status) {
      case OrderStatus.placed: return 0.2;
      case OrderStatus.accepted: return 0.4;
      case OrderStatus.preparing: return 0.6;
      case OrderStatus.ready: return 0.8;
      case OrderStatus.completed: return 1.0;
      case OrderStatus.cancelled: return 0.0;
      case OrderStatus.rejected: return 0.0;
    }
  }

  Widget _buildSkeleton() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: const [
        BhojanSkeletonBlock(height: 180, width: double.infinity, borderRadius: 20),
        SizedBox(height: 24),
        BhojanSkeletonBlock(height: 350, width: double.infinity, borderRadius: 20),
        SizedBox(height: 24),
        BhojanSkeletonBlock(height: 150, width: double.infinity, borderRadius: 20),
      ],
    );
  }
}

class _StatusStep {
  final OrderStatus status;
  final String title;
  final String? subtitle;
  final DateTime? time;
  final IconData icon;

  _StatusStep({
    required this.status,
    required this.title,
    this.subtitle,
    this.time,
    required this.icon,
  });
}
