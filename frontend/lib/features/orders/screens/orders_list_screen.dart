import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'dart:async';

import '../../../core/realtime/order_socket_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../cart/providers/cart_provider.dart';
import '../../cart/services/cart_service.dart';
import '../models/order_model.dart';
import '../providers/orders_provider.dart';
import '../services/order_service.dart';
import '../utils/order_display_utils.dart';

class OrdersListScreen extends ConsumerStatefulWidget {
  const OrdersListScreen({super.key});

  @override
  ConsumerState<OrdersListScreen> createState() => _OrdersListScreenState();
}

class _OrdersListScreenState extends ConsumerState<OrdersListScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late TabController _tabController;
  int _rating = 5;
  final TextEditingController _reviewController = TextEditingController();
  Timer? _autoRefreshTimer;
  Timer? _safetyRefreshTimer;
  StreamSubscription<OrderSocketMessage>? _ordersSocketSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(_onTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _connectOrdersSocket();
      _restartAutoRefresh();
      _startSafetyRefresh();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ordersSocketSub?.cancel();
    _autoRefreshTimer?.cancel();
    _safetyRefreshTimer?.cancel();
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _reviewController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _restartAutoRefresh();
      ref.read(ordersProvider.notifier).refresh(silent: true);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _autoRefreshTimer?.cancel();
    }
  }

  void _onTabChanged() {
    if (!_tabController.indexIsChanging) {
      _restartAutoRefresh();
    }
  }

  void _connectOrdersSocket() {
    final sock = ref.read(orderSocketServiceProvider);
    // Register intent before connect so the first onConnect replay includes join_my_orders.
    sock.joinMyOrders();
    unawaited(sock.connect());
    _ordersSocketSub?.cancel();
    _ordersSocketSub = sock.events.listen((msg) {
      switch (msg.event) {
        case OrderSocketEvent.orderAccepted:
        case OrderSocketEvent.orderRejected:
        case OrderSocketEvent.orderStatusUpdate:
        case OrderSocketEvent.orderCancelledByAdmin:
          _handleRealtimeOrderEvent(msg);
          break;
        case OrderSocketEvent.myOrdersRefresh:
          // Keep list sync for out-of-band updates not covered by status events.
          ref.read(ordersProvider.notifier).refresh(silent: true);
          break;
        default:
          break;
      }
    });
  }

  void _handleRealtimeOrderEvent(OrderSocketMessage msg) {
    final data = msg.data;
    final orderId = (data['order_id'] ?? data['id']) as String?;
    if (orderId == null || orderId.isEmpty) return;
    final rawStatus = (data['status'] as String?)?.toUpperCase();
    if (rawStatus == null || rawStatus.isEmpty) return;
    final status = orderStatusFromString(rawStatus);
    final rejectReason = data['reject_reason'] as String?;
    ref.read(ordersProvider.notifier).applyRealtimeUpdate(
      orderId: orderId,
      status: status,
      rejectionReason: rejectReason,
    );
  }

  void _restartAutoRefresh() {
    _autoRefreshTimer?.cancel();
    // Active tab: websocket pushes updates; poll only when offline (fallback).
    if (_tabController.index != 0) return;
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 45), (_) {
      if (!mounted) return;
      if (ref.read(orderSocketServiceProvider).isConnected) return;
      ref.read(ordersProvider.notifier).refresh(silent: true);
    });
  }

  void _startSafetyRefresh() {
    _safetyRefreshTimer?.cancel();
    // 30-second safety-net: catches status changes missed when socket is
    // connected but the my_orders_refresh event was not received.
    _safetyRefreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      ref.read(ordersProvider.notifier).refresh(silent: true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ordersState = ref.watch(ordersProvider);

    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.primary),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'My Orders',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_today_outlined, color: AppColors.textPrimary),
            onPressed: () => context.push('/recurring-orders'),
          ),
          IconButton(
            icon: const Icon(Icons.shopping_cart_outlined, color: AppColors.textPrimary),
            onPressed: () => context.push('/cart'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Segmented Tabs
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              labelColor: Colors.white,
              unselectedLabelColor: Colors.grey.shade600,
              labelStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w700, fontSize: 14),
              unselectedLabelStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w500, fontSize: 14),
              tabs: const [
                Tab(text: 'Active'),
                Tab(text: 'Past'),
              ],
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              onTap: (index) {
                setState(() {});
              },
            ),
          ),
          
          Expanded(
            child: RefreshIndicator(
              onRefresh: () =>
                  ref.read(ordersProvider.notifier).refresh(silent: true),
              color: AppColors.primary,
              child: ordersState.when(
                data: (orders) {
                  final filteredOrders = orders.where((o) {
                    if (_tabController.index == 0) return o.category == OrderCategory.active;
                    return o.category == OrderCategory.past;
                  }).toList();

                  if (filteredOrders.isEmpty) {
                    return _buildEmptyState();
                  }

                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: filteredOrders.length + 1, // +1 for the banner at the bottom
                    itemBuilder: (context, index) {
                      if (index == filteredOrders.length) {
                        return _buildPromoBanner();
                      }
                      return _buildOrderCard(filteredOrders[index]);
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
                error: (e, __) => Center(child: Text('Error: $e')),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: BottomNavigationBar(
        currentIndex: 1,
        onTap: (index) {
          if (index == 0) context.go('/home');
          if (index == 2) context.push('/favourites');
          if (index == 3) context.push('/profile');
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        elevation: 0,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: Colors.grey.shade400,
        selectedLabelStyle: GoogleFonts.manrope(fontSize: 11, fontWeight: FontWeight.w700),
        unselectedLabelStyle: GoogleFonts.manrope(fontSize: 11, fontWeight: FontWeight.w500),
        items: const [
          BottomNavigationBarItem(
            icon: Padding(padding: EdgeInsets.only(bottom: 2), child: Icon(Icons.home_rounded)),
            label: 'EXPLORE',
          ),
          BottomNavigationBarItem(
            icon: Padding(padding: EdgeInsets.only(bottom: 2), child: Icon(Icons.receipt_long_rounded)),
            label: 'ORDERS',
          ),
          BottomNavigationBarItem(
            icon: Padding(padding: EdgeInsets.only(bottom: 2), child: Icon(Icons.favorite_rounded)),
            label: 'SAVED',
          ),
          BottomNavigationBarItem(
            icon: Padding(padding: EdgeInsets.only(bottom: 2), child: Icon(Icons.person_outline_rounded)),
            label: 'PROFILE',
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.receipt_long_outlined, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text(
            'No orders yet',
            style: AppTextStyles.labelLarge.copyWith(color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderCard(OrderSummary order) {
    return GestureDetector(
      onTap: () => context.push('/orders/${order.orderId}'),
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Order ${shortOrderDisplay(order.orderNumber, orderId: order.orderId)}',
                  style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500, fontSize: 12),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _getStatusColor(order.status).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (order.category == OrderCategory.active)
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: BoxDecoration(
                            color: _getStatusColor(order.status),
                            shape: BoxShape.circle,
                          ),
                        ),
                      Text(
                        _getStatusText(order.status),
                        style: AppTextStyles.labelMedium.copyWith(
                          color: _getStatusColor(order.status),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              order.vendorName,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              DateFormat('EEE, MMM d, yyyy • h:mm a').format(order.orderTime),
              style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500, fontSize: 13),
            ),
            if (order.category == OrderCategory.past &&
                order.status == OrderStatus.rejected &&
                order.rejectionReason != null &&
                order.rejectionReason!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                order.rejectionReason!.trim(),
                style: AppTextStyles.bodyMedium.copyWith(
                  color: Colors.red.shade700,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12.0),
              child: Divider(height: 1),
            ),
            Row(
              children: [
                const Icon(Icons.restaurant, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    order.itemsPreviewLine ??
                        (order.primaryItemName.isNotEmpty
                            ? '${order.itemCount}× ${order.primaryItemName}'
                            : '${order.itemCount} items'),
                    style: AppTextStyles.bodyLarge.copyWith(color: Colors.grey.shade700),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '₹${order.totalAmount.toStringAsFixed(2)}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            if (order.category == OrderCategory.active) ...[
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: order.progress,
                  backgroundColor: Colors.grey.shade100,
                  valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                  minHeight: 6,
                ),
              ),
              const SizedBox(height: 8),
              _buildTripLabels(order),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: SizedBox(
                  height: 36,
                  child: ElevatedButton(
                    onPressed: () => context.push('/orders/${order.orderId}/track'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: Text(
                      'Track Order',
                      style: AppTextStyles.labelMedium.copyWith(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ],
            if (order.category == OrderCategory.past) ...[
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (order.status == OrderStatus.completed && !order.hasRating)
                    SizedBox(
                      height: 36,
                      child: OutlinedButton(
                        onPressed: () => _showReviewSheet(order),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.orange.shade700,
                          side: BorderSide(color: Colors.orange.shade700),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                        ),
                        child: Text('Rate', style: AppTextStyles.labelMedium.copyWith(color: Colors.orange.shade700)),
                      ),
                    ),
                  if (order.status == OrderStatus.completed && order.hasRating)
                    Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.green.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.green.withValues(alpha: 0.35)),
                      ),
                      child: Text(
                        'Reviewed',
                        style: AppTextStyles.labelMedium.copyWith(color: Colors.green.shade700),
                      ),
                    ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 36,
                    child: OutlinedButton(
                      onPressed: () => _reorder(context, ref, order),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: const BorderSide(color: AppColors.primary),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                      ),
                      child: Text('Repeat order', style: AppTextStyles.labelMedium.copyWith(color: AppColors.primary)),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showReviewSheet(OrderSummary order) async {
    _rating = 5;
    _reviewController.clear();
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Rate ${order.vendorName}', style: AppTextStyles.headlineSmall.copyWith(fontSize: 18)),
                  const SizedBox(height: 8),
                  Row(
                    children: List.generate(5, (idx) {
                      final star = idx + 1;
                      return IconButton(
                        onPressed: () => setModalState(() => _rating = star),
                        icon: Icon(
                          _rating >= star ? Icons.star : Icons.star_border,
                          color: _rating >= star ? Colors.amber : Colors.grey,
                        ),
                      );
                    }),
                  ),
                  TextField(
                    controller: _reviewController,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: 500,
                    decoration: const InputDecoration(
                      labelText: 'Write review (optional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Back'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {
                            try {
                              await ref.read(ordersProvider.notifier).rateOrder(
                                    order.orderId,
                                    rating: _rating,
                                    review: _reviewController.text.trim().isEmpty
                                        ? null
                                        : _reviewController.text.trim(),
                                  );
                              if (!mounted || !ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Review submitted')),
                              );
                            } catch (e) {
                              if (!mounted || !ctx.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Could not submit: $e')),
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                          child: const Text('Submit'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildPromoBanner() {
    return Container(
      height: 160,
      margin: const EdgeInsets.only(bottom: 32),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.grey.shade400, Colors.grey.shade700],
        ),
      ),
      alignment: Alignment.bottomLeft,
      padding: const EdgeInsets.all(20),
      child: Text(
        'Fresh deals for you',
        style: GoogleFonts.plusJakartaSans(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );
  }

  int _tripLabelIndex(OrderStatus s) {
    switch (s) {
      case OrderStatus.placed:
        return 0;
      case OrderStatus.accepted:
      case OrderStatus.preparing:
        return 1;
      case OrderStatus.ready:
      case OrderStatus.completed:
        return 2;
      case OrderStatus.cancelled:
      case OrderStatus.rejected:
        return 0;
    }
  }

  Widget _buildTripLabels(OrderSummary order) {
    const labels = ['Placed', 'Preparing', 'Ready'];
    final idx = _tripLabelIndex(order.status);
    return Row(
      children: List.generate(3, (i) {
        final active = i <= idx;
        return Expanded(
          child: Text(
            labels[i],
            textAlign: i == 0
                ? TextAlign.left
                : i == 2
                    ? TextAlign.right
                    : TextAlign.center,
            style: AppTextStyles.labelMedium.copyWith(
              color: active ? AppColors.primary : Colors.grey.shade500,
              fontSize: 10,
              fontWeight: i == idx ? FontWeight.w800 : FontWeight.w500,
            ),
          ),
        );
      }),
    );
  }

  Future<void> _reorder(BuildContext context, WidgetRef ref, OrderSummary order) async {
    try {
      final detail = await ref.read(orderServiceProvider).getOrder(order.orderId);
      final vendorId = detail.vendorProfileId ?? '';
      final tenantId = detail.tenantId ?? '';
      if (vendorId.isEmpty || tenantId.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cannot repeat order: missing vendor information for this order.')),
          );
        }
        return;
      }
      try {
        await ref.read(cartServiceProvider).clearCart(vendorId);
      } catch (_) {}

      ref.read(cartVendorContextProvider.notifier).state =
          (vendorId: vendorId, tenantId: tenantId);

      final lines = <({
        String menuItemId,
        String? variantId,
        int quantity,
        String? notes,
      })>[];
      for (final line in detail.items) {
        final menuId = line.menuItemId;
        if (menuId == null || menuId.isEmpty) continue;
        lines.add((
          menuItemId: menuId,
          variantId: line.variantId,
          quantity: line.quantity,
          notes: line.notes,
        ));
      }
      if (lines.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not rebuild cart: menu items unavailable.')),
          );
        }
        return;
      }

      try {
        await ref.read(cartServiceProvider).addManyItemsThenFetch(
              vendorId: vendorId,
              tenantId: tenantId,
              lines: lines,
            );
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Repeat order failed: $e')),
          );
        }
        return;
      }

      ref.invalidate(cartProvider);
      await ref.read(cartProvider.future);
      if (context.mounted) context.push('/cart');
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Repeat order failed: $e')),
        );
      }
    }
  }

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.preparing: return AppColors.primary;
      case OrderStatus.completed: return Colors.grey.shade600;
      case OrderStatus.ready: return AppColors.primary;
      case OrderStatus.accepted: return Colors.blue;
      case OrderStatus.placed: return Colors.orange;
      case OrderStatus.cancelled: return Colors.red;
      case OrderStatus.rejected: return Colors.red;
    }
  }

  String _getStatusText(OrderStatus status) {
    switch (status) {
      case OrderStatus.preparing: return 'In Progress';
      case OrderStatus.completed: return 'Completed';
      case OrderStatus.ready: return 'Ready';
      case OrderStatus.accepted: return 'Accepted';
      case OrderStatus.placed: return 'Placed';
      case OrderStatus.cancelled: return 'Cancelled';
      case OrderStatus.rejected: return 'Rejected';
    }
  }
}
