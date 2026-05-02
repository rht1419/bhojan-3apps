import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/admin_discovery_provider.dart';
import '../services/admin_discovery_service_interface.dart';
import '../../../../core/theme/app_colors.dart';
import '../models/admin_discovery_models.dart';


class AdminMenuCurationScreen extends ConsumerStatefulWidget {
  final String tenantId;
  final String tenantName;
  const AdminMenuCurationScreen({super.key, required this.tenantId, required this.tenantName});
  @override
  ConsumerState<AdminMenuCurationScreen> createState() => _CurationState();
}

class _CurationState extends ConsumerState<AdminMenuCurationScreen> with AutomaticKeepAliveClientMixin {
  late final AdminDiscoveryServiceInterface _svc;
  List<MenuCurationItem> _items = [];
  bool _loading = true;
  String _vendorFilter = 'All vendors';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _svc = ref.read(adminDiscoveryServiceProvider);
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try { _items = await _svc.getMenuCuration(widget.tenantId); } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  List<String> get _vendors => ['All vendors', ..._items.map((i) => i.vendorName).toSet()];
  List<MenuCurationItem> get _filtered => _vendorFilter == 'All vendors' ? _items : _items.where((i) => i.vendorName == _vendorFilter).toList();

  Color _foodDot(String? ft) {
    if (ft == 'VEG') return Colors.green;
    if (ft == 'NON_VEG') return Colors.red;
    if (ft == 'VEGAN') return Colors.teal;
    return Colors.grey;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Column(children: [
      Padding(padding: const EdgeInsets.all(16), child: DropdownButtonFormField<String>(
        value: _vendorFilter, decoration: InputDecoration(labelText: 'Filter by vendor', border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), filled: true, fillColor: Colors.white),
        items: _vendors.map((v) => DropdownMenuItem(value: v, child: Text(v, overflow: TextOverflow.ellipsis))).toList(),
        onChanged: (v) => setState(() => _vendorFilter = v ?? 'All vendors'),
      )),
      Expanded(child: _filtered.isEmpty
        ? Center(child: Text('No menu items', style: TextStyle(color: Colors.grey.shade500)))
        : RefreshIndicator(onRefresh: _load, child: ListView.builder(padding: const EdgeInsets.symmetric(horizontal: 16), itemCount: _filtered.length, itemBuilder: (_, i) => _row(_filtered[i])))),
    ]);
  }

  Widget _row(MenuCurationItem item) => Container(
    margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8)]),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: _foodDot(item.foodType), shape: BoxShape.circle)),
        const SizedBox(width: 10),
        Expanded(child: Text(item.itemName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14))),
        Text('₹${item.price.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: AppColors.primary)),
      ]),
      const SizedBox(height: 4),
      Text(item.vendorName, style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
      const SizedBox(height: 10),
      Row(children: [
        _toggle('Hide', !item.isVisible, Colors.orange, (v) async { try { await _svc.updateMenuConstraint(item.id, {'is_visible': !v}); _load(); } catch (_) {} }),
        const SizedBox(width: 12),
        _toggle('Force OOS', item.forceOos, Colors.red, (v) async { try { await _svc.updateMenuConstraint(item.id, {'force_oos': v}); _load(); } catch (_) {} }),
        const Spacer(),
        SizedBox(width: 70, height: 36, child: TextFormField(
          initialValue: item.maxQty?.toString() ?? '', keyboardType: TextInputType.number, style: const TextStyle(fontSize: 13),
          decoration: InputDecoration(hintText: 'Max', isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: Colors.grey.shade300)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: Colors.grey.shade300))),
          onFieldSubmitted: (v) async { try { await _svc.updateMenuConstraint(item.id, {'max_qty': int.tryParse(v)}); _load(); } catch (_) {} },
        )),
      ]),
    ]),
  );

  Widget _toggle(String label, bool val, Color color, ValueChanged<bool> onChanged) => Row(mainAxisSize: MainAxisSize.min, children: [
    Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)), const SizedBox(width: 4),
    SizedBox(height: 28, child: Switch(value: val, activeColor: color, onChanged: onChanged, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap)),
  ]);
}
