import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/admin_discovery_provider.dart';
import '../services/admin_discovery_service_interface.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../models/admin_discovery_models.dart';


class AdminVendorAssignmentScreen extends ConsumerStatefulWidget {
  final String tenantId;
  final String tenantName;
  const AdminVendorAssignmentScreen({super.key, required this.tenantId, required this.tenantName});
  @override
  ConsumerState<AdminVendorAssignmentScreen> createState() => _AssignState();
}

class _AssignState extends ConsumerState<AdminVendorAssignmentScreen> with AutomaticKeepAliveClientMixin {
  late final AdminDiscoveryServiceInterface _svc;
  List<TenantVendorMapping> _all = [];
  List<TenantSite> _sites = [];
  String _filter = 'All';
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
    try {
      final r = await Future.wait([_svc.getAssignments(widget.tenantId), _svc.getSites(widget.tenantId)]);
      _all = r[0] as List<TenantVendorMapping>;
      _sites = r[1] as List<TenantSite>;
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  List<TenantVendorMapping> get _filtered => _filter == 'All' ? _all : _all.where((m) => m.siteName == _filter).toList();

  void _showAssignSheet() {
    final searchCtrl = TextEditingController();
    String? selectedSite = _sites.isNotEmpty ? _sites.first.id : null;
    showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        bool busy = false;
        return StatefulBuilder(builder: (ctx, ss) => Padding(
          padding: EdgeInsets.only(left: 24, right: 24, top: 24, bottom: MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 20),
            Text('Assign Vendor', style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            TextFormField(controller: searchCtrl, decoration: InputDecoration(hintText: 'Search vendor name...', prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)), enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: Colors.grey.shade300)))),
            const SizedBox(height: 12),
            if (_sites.isNotEmpty) DropdownButtonFormField<String>(value: selectedSite, decoration: InputDecoration(labelText: 'Site', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
              items: _sites.map((s) => DropdownMenuItem(value: s.id, child: Text(s.name))).toList(), onChanged: (v) => ss(() => selectedSite = v)),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, height: 50, child: ElevatedButton(
              onPressed: busy ? null : () async {
                if (searchCtrl.text.trim().isEmpty) return;
                ss(() => busy = true);
                try {
                  await _svc.assignVendor({'tenant_id': widget.tenantId, 'vendor_name': searchCtrl.text.trim(), 'site_id': selectedSite});
                  if (!mounted) return; Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Assigned'), backgroundColor: AppColors.success)); _load();
                } catch (e) { ss(() => busy = false); }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Assign', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            )),
          ]),
        ));
      },
    );
  }

  void _remove(TenantVendorMapping m) => showDialog(context: context, builder: (ctx) => AlertDialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    title: const Text('Remove Vendor?'), content: Text('Remove ${m.businessName}?'),
    actions: [
      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
      ElevatedButton(onPressed: () async { Navigator.pop(ctx); try { await _svc.removeAssignment(m.id); _load(); } catch (_) {} },
        style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white), child: const Text('Remove')),
    ],
  ));

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Column(children: [
      SizedBox(height: 48, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), children: [
        _tab('All'), ..._sites.map((s) => _tab(s.name)),
      ])),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Align(alignment: Alignment.centerRight,
        child: TextButton.icon(onPressed: _showAssignSheet, icon: const Icon(Icons.person_add_alt_1, size: 18), label: const Text('Assign Vendor')))),
      Expanded(child: _filtered.isEmpty
        ? Center(child: Text('No vendors assigned', style: TextStyle(color: Colors.grey.shade500)))
        : RefreshIndicator(onRefresh: _load, child: ListView.builder(padding: const EdgeInsets.symmetric(horizontal: 16), itemCount: _filtered.length, itemBuilder: (_, i) => _row(_filtered[i])))),
    ]);
  }

  Widget _tab(String label) => Padding(padding: const EdgeInsets.only(right: 8), child: ChoiceChip(
    label: Text(label), selected: _filter == label,
    selectedColor: AppColors.primary, labelStyle: TextStyle(color: _filter == label ? Colors.white : AppColors.textPrimary, fontWeight: FontWeight.w600, fontSize: 13),
    onSelected: (_) => setState(() => _filter = label),
  ));

  Widget _row(TenantVendorMapping m) => Container(
    margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8)]),
    child: Row(children: [
      CircleAvatar(radius: 20, backgroundColor: AppColors.primary.withValues(alpha: 0.15),
        backgroundImage: m.logoUrl != null ? NetworkImage(m.logoUrl!) : null,
        child: m.logoUrl == null ? Text(m.businessName.isNotEmpty ? m.businessName[0] : 'V', style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold)) : null),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(m.businessName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        const SizedBox(height: 4),
        if (m.siteName != null) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: AppColors.secondary.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(12)),
          child: Text(m.siteName!, style: const TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.w600))),
      ])),
      Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          Text('Featured', style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
          Switch(value: m.isFeatured, activeColor: AppColors.primary, onChanged: (v) async { try { await _svc.updateAssignment(m.id, {'is_featured': v}); _load(); } catch (_) {} }, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
        ]),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Text('Visible', style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
          Switch(value: m.isVisible, activeColor: AppColors.success, onChanged: (v) async { try { await _svc.updateAssignment(m.id, {'is_visible': v}); _load(); } catch (_) {} }, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
        ]),
      ]),
      IconButton(icon: Icon(Icons.close, color: Colors.red.shade400, size: 20), onPressed: () => _remove(m)),
    ]),
  );
}
