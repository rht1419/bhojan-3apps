import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/ops_app_bar.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/realtime_connection_banner.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/order_card_compact.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/status_chip.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/models/vendor_order_model.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/providers/vendor_orders_provider.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/widgets/reject_order_modal.dart';
import 'package:bhojan_frontend/features/orders/utils/order_display_utils.dart';
import 'package:bhojan_frontend/vendor_app/features/orders/widgets/vendor_capacity_widget.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

class VendorOrdersScreen extends ConsumerStatefulWidget {
  const VendorOrdersScreen({super.key});

  @override
  ConsumerState<VendorOrdersScreen> createState() => _VendorOrdersScreenState();
}

class _VendorOrdersScreenState extends ConsumerState<VendorOrdersScreen> {
  String _selectedStatusFilter = 'All';
  String _selectedTypeFilter = 'All';
  
  final List<String> _statusFilters = ['All', 'Placed', 'Accepted', 'Preparing', 'Ready', 'Completed'];
  final List<String> _typeFilters = ['All', 'Instant', 'Pre-order', 'Bulk'];

  bool _isSearching = false;
  String _searchQuery = '';
  bool _showFilters = true;

  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _audioReady = false;

  @override
  void initState() {
    super.initState();
    _initAudio();
  }

  Future<void> _initAudio() async {
    try {
      await _audioPlayer.setSource(AssetSource('sounds/new_order.mp3'));
      await _audioPlayer.setVolume(1.0);
      await _audioPlayer.setReleaseMode(ReleaseMode.stop);
      _audioReady = true;
    } catch (_) {
      _audioReady = false;
    }
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  void _playNewOrderSound() async {
    try {
      HapticFeedback.heavyImpact();
      if (_audioReady) {
        await _audioPlayer.stop();
        await _audioPlayer.resume();
      }
    } catch (_) {
      // Silently ignore — audio may be blocked by browser/OS policy
    }
  }

  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(vendorOrdersProvider);

    ref.listen(vendorOrdersProvider, (prev, next) {
      if (next is AsyncData && next.value?.hasNewOrder == true) {
        _playNewOrderSound();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('New order received!'),
            backgroundColor: Colors.blue.shade600,
            duration: const Duration(seconds: 2),
          )
        );
        ref.read(vendorOrdersProvider.notifier).clearNewOrderFlag();
      }
    });

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: OpsAppBar(
        title: _isSearching ? null : 'Orders',
        titleWidget: _isSearching 
          ? TextField(
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Search order ID...',
                border: InputBorder.none,
                hintStyle: TextStyle(color: Colors.black38),
              ),
              onChanged: (val) => setState(() => _searchQuery = val),
            )
          : null,
        actions: [
          IconButton(
            icon: Icon(_isSearching ? Icons.close : Icons.search),
            onPressed: () {
              setState(() {
                if (_isSearching) _searchQuery = '';
                _isSearching = !_isSearching;
              });
            },
          ),
          IconButton(
            icon: Icon(_showFilters ? Icons.filter_list_off : Icons.filter_list),
            onPressed: () => setState(() => _showFilters = !_showFilters),
          ),
        ],
      ),
      body: stateAsync.when(
        data: (state) => _buildContent(context, state),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
      ),
    );
  }

  Widget _buildContent(BuildContext context, VendorOrdersState state) {
    final filteredOrders = _getFilteredOrders(state.orders);

    return Column(
      children: [
        RealtimeConnectionBanner(status: state.connectionStatus),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: VendorCapacityWidget(),
        ),
        _buildKPIStrip(state.orders),
        if (_showFilters) _buildFilterRow(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => ref.read(vendorOrdersProvider.notifier).refresh(),
            child: filteredOrders.isEmpty
              ? _buildEmptyState()
              : ListView.builder(
                  key: const PageStorageKey('orders_list'),
                  padding: const EdgeInsets.only(top: 8, bottom: 80),
                  itemCount: filteredOrders.length,
                  itemBuilder: (context, index) {
                    final order = filteredOrders[index];
                    return OrderCardCompact(
                      key: ValueKey(order.id),
                      orderId: order.id,
                      orderNumber: order.orderNumber.isNotEmpty ? order.orderNumber : null,
                      timeElapsed: order.timeElapsed,
                      itemsCount: order.itemsCount,
                      amount: order.amount,
                      status: order.status,
                      orderType: order.orderType,
                      onOpen: () => context.push('/vendor/orders/${order.id}'),
                      customerName: order.customerName,
                      itemSummary: order.items.map((i) => '${i.name} x${i.quantity}').toList(),
                      specialNotes: order.specialNotes,
                      onAccept: order.status == OpsOrderStatus.placed
                          ? () => ref.read(vendorOrdersProvider.notifier).acceptOrder(order.id)
                          : null,
                      onReject: order.status == OpsOrderStatus.placed
                          ? () => _showRejectModal(context, ref, order.id)
                          : null,
                    );
                  },
                ),
          ),
        ),
      ],
    );
  }

  List<VendorOrderModel> _getFilteredOrders(List<VendorOrderModel> allOrders) {
    return allOrders.where((order) {
      bool statusMatch = _selectedStatusFilter == 'All' || 
                         order.status.name.toLowerCase() == _selectedStatusFilter.toLowerCase();
      bool typeMatch = _selectedTypeFilter == 'All' || 
                       order.orderType.toLowerCase() == _selectedTypeFilter.toLowerCase();
      final q = _searchQuery.toLowerCase();
      final shortRef = shortOrderDisplay(
        order.orderNumber.isNotEmpty ? order.orderNumber : null,
        orderId: order.id,
      ).toLowerCase();
      bool searchMatch = _searchQuery.isEmpty ||
          order.id.toLowerCase().contains(q) ||
          order.orderNumber.toLowerCase().contains(q) ||
          shortRef.contains(q);
      return statusMatch && typeMatch && searchMatch;
    }).toList();
  }

  Widget _buildKPIStrip(List<VendorOrderModel> orders) {
    int active = orders.where((o) => o.status != OpsOrderStatus.completed && o.status != OpsOrderStatus.cancelled && o.status != OpsOrderStatus.rejected).length;
    int accepted = orders.where((o) => o.status == OpsOrderStatus.accepted).length;
    int preparing = orders.where((o) => o.status == OpsOrderStatus.preparing).length;

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildKPI('Active', active, Colors.blue),
          _buildKPI('Accepted', accepted, Colors.indigo),
          _buildKPI('Preparing', preparing, Colors.orange),
        ],
      ),
    );
  }

  Widget _buildKPI(String label, int count, MaterialColor color) {
    return Column(
      children: [
        Text(count.toString(), style: GoogleFonts.plusJakartaSans(fontSize: 20, fontWeight: FontWeight.w800, color: color.shade700)),
        Text(label, style: GoogleFonts.manrope(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey.shade600)),
      ],
    );
  }

  Widget _buildFilterRow() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: _statusFilters.map((f) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(f),
                  selected: _selectedStatusFilter == f,
                  selectedColor: Colors.blue.shade100,
                  onSelected: (val) {
                    if (val) setState(() => _selectedStatusFilter = f);
                  },
                ),
              )).toList(),
            ),
          ),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: _typeFilters.map((f) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(f),
                  selected: _selectedTypeFilter == f,
                  selectedColor: Colors.orange.shade100,
                  onSelected: (val) {
                    if (val) setState(() => _selectedTypeFilter = f);
                  },
                ),
              )).toList(),
            ),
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
          Icon(Icons.inbox_outlined, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text('No orders found', style: GoogleFonts.manrope(color: Colors.grey.shade600)),
        ],
      ),
    );
  }

  void _showRejectModal(BuildContext context, WidgetRef ref, String orderId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RejectOrderModal(
        onConfirm: (reason) async {
          final ok = await ref
              .read(vendorOrdersProvider.notifier)
              .rejectOrderWithFeedback(orderId, reason: reason);
          if (!ok && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Failed to reject order. Please try again.'),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
      ),
    );
  }
}
