import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/admin_discovery_provider.dart';
import '../services/admin_discovery_service_interface.dart';
import '../../../../core/theme/app_colors.dart';
import '../models/admin_discovery_models.dart';


class AdminVendorVisibilityScreen extends ConsumerStatefulWidget {
  final String tenantId;
  final String tenantName;
  const AdminVendorVisibilityScreen({super.key, required this.tenantId, required this.tenantName});
  @override
  ConsumerState<AdminVendorVisibilityScreen> createState() => _VisState();
}

class _VisState extends ConsumerState<AdminVendorVisibilityScreen> with AutomaticKeepAliveClientMixin {
  late final AdminDiscoveryServiceInterface _svc;
  List<TenantVendorMapping> _vendors = [];
  bool _loading = true;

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
    try { _vendors = await _svc.getAssignments(widget.tenantId); } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _toggleAll(bool visible) async {
    for (final v in _vendors) { try { await _svc.toggleVisibility(v.id, visible); } catch (_) {} }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Column(children: [
      Padding(padding: const EdgeInsets.all(16), child: Row(children: [
        Expanded(child: OutlinedButton.icon(onPressed: () => _toggleAll(true), icon: const Icon(Icons.visibility, size: 18), label: const Text('Show All'),
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.success, side: BorderSide(color: AppColors.success.withValues(alpha: 0.5))))),
        const SizedBox(width: 12),
        Expanded(child: OutlinedButton.icon(onPressed: () => _toggleAll(false), icon: const Icon(Icons.visibility_off, size: 18), label: const Text('Hide All'),
          style: OutlinedButton.styleFrom(foregroundColor: Colors.red, side: BorderSide(color: Colors.red.withValues(alpha: 0.5))))),
      ])),
      Expanded(child: _vendors.isEmpty
        ? Center(child: Text('No vendors assigned', style: TextStyle(color: Colors.grey.shade500)))
        : RefreshIndicator(onRefresh: _load, child: ListView.builder(padding: const EdgeInsets.symmetric(horizontal: 16), itemCount: _vendors.length, itemBuilder: (_, i) => _row(_vendors[i])))),
    ]);
  }

  Widget _row(TenantVendorMapping m) => Container(
    margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 8)]),
    child: Row(children: [
      CircleAvatar(radius: 20, backgroundColor: AppColors.primary.withValues(alpha: 0.15),
        backgroundImage: m.logoUrl != null ? NetworkImage(m.logoUrl!) : null,
        child: m.logoUrl == null ? Text(m.businessName.isNotEmpty ? m.businessName[0] : 'V', style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)) : null),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(m.businessName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        if (m.siteName != null) ...[const SizedBox(height: 4),
          Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: AppColors.secondary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
            child: Text(m.siteName!, style: const TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w600)))],
      ])),
      Row(mainAxisSize: MainAxisSize.min, children: [
        Text('Visible', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        Switch(value: m.isVisible, activeColor: AppColors.success, onChanged: (v) async { try { await _svc.toggleVisibility(m.id, v); _load(); } catch (_) {} }),
      ]),
    ]),
  );
}
