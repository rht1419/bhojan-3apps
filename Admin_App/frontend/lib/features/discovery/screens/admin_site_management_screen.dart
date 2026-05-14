import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/admin_discovery_provider.dart';
import '../services/admin_discovery_service_interface.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../models/admin_discovery_models.dart';


class AdminSiteManagementScreen extends ConsumerStatefulWidget {
  final String tenantId;
  final String tenantName;
  const AdminSiteManagementScreen({super.key, required this.tenantId, required this.tenantName});
  @override
  ConsumerState<AdminSiteManagementScreen> createState() => _SiteState();
}

class _SiteState extends ConsumerState<AdminSiteManagementScreen> with AutomaticKeepAliveClientMixin {
  late final AdminDiscoveryServiceInterface _svc;
  List<TenantSite> _sites = [];
  bool _loading = true;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _svc = ref.read(adminDiscoveryServiceProvider);
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try { _sites = await _svc.getSites(widget.tenantId); }
    catch (e) { _error = e.toString(); }
    if (mounted) setState(() => _loading = false);
  }

  void _showSheet({TenantSite? s}) {
    final n = TextEditingController(text: s?.name ?? '');
    final c = TextEditingController(text: s?.city ?? '');
    final b = TextEditingController(text: s?.building ?? '');
    final f = TextEditingController(text: s?.floor ?? '');
    final a = TextEditingController(text: s?.address ?? '');
    final o = TextEditingController(text: '${s?.displayOrder ?? 0}');
    final editing = s != null;
    showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        bool busy = false;
        return StatefulBuilder(builder: (ctx, ss) => Padding(
          padding: EdgeInsets.only(left: 24, right: 24, top: 24, bottom: MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 20),
            Text(editing ? 'Edit Site' : 'Add Site', style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            _tf('Site Name *', n, 'e.g. B6 - 1st Floor'), _tf('City', c, 'Mumbai'),
            _tf('Building', b, 'B6'), _tf('Floor', f, '1st Floor'),
            _tf('Address', a, 'Optional', ml: 2), _tf('Display Order', o, '0', num: true),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, height: 50, child: ElevatedButton(
              onPressed: busy ? null : () async {
                if (n.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Name required'), backgroundColor: Colors.orange)); return; }
                ss(() => busy = true);
                try {
                  if (editing) { await _svc.updateSite(widget.tenantId, s.id, {'name': n.text.trim(), 'city': c.text.trim(), 'building': b.text.trim(), 'floor': f.text.trim(), 'address': a.text.trim(), 'display_order': int.tryParse(o.text) ?? 0}); }
                  else { await _svc.createSite(widget.tenantId, CreateSiteDto(name: n.text.trim(), city: c.text.trim().isEmpty ? null : c.text.trim(), building: b.text.trim().isEmpty ? null : b.text.trim(), floor: f.text.trim().isEmpty ? null : f.text.trim(), address: a.text.trim().isEmpty ? null : a.text.trim(), displayOrder: int.tryParse(o.text) ?? 0)); }
                  if (!mounted) return; Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(editing ? 'Updated' : 'Added'), backgroundColor: AppColors.success));
                  _load();
                } catch (e) { ss(() => busy = false); if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: AppColors.error)); }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : Text(editing ? 'Save' : 'Add Site', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            )),
          ])),
        ));
      },
    );
  }

  Widget _tf(String label, TextEditingController c, String hint, {int ml = 1, bool num = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey.shade600)),
      const SizedBox(height: 6),
      TextFormField(controller: c, maxLines: ml, keyboardType: num ? TextInputType.number : null,
        decoration: InputDecoration(hintText: hint, filled: true, fillColor: Colors.grey.shade50,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: Colors.grey.shade300)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: Colors.grey.shade300)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12))),
    ]),
  );

  void _deactivate(TenantSite site) => showDialog(context: context, builder: (ctx) => AlertDialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    title: const Text('Deactivate Site?'),
    content: Text("Deactivate '${site.name}'? Vendors at this site will no longer appear until reactivated."),
    actions: [
      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
      ElevatedButton(onPressed: () async {
        Navigator.pop(ctx);
        try { await _svc.deactivateSite(widget.tenantId, site.id); if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Deactivated'), backgroundColor: AppColors.success)); _load(); } }
        catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: AppColors.error)); }
      }, style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white), child: const Text('Deactivate')),
    ],
  ));

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.error_outline, size: 48, color: Colors.red.shade300), const SizedBox(height: 12), const Text('Failed to load'), const SizedBox(height: 8), ElevatedButton(onPressed: _load, child: const Text('Retry'))]));
    if (_sites.isEmpty) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.location_off, size: 64, color: Colors.grey.shade300), const SizedBox(height: 16), Text('No sites yet', style: TextStyle(color: Colors.grey.shade500, fontSize: 18)), const SizedBox(height: 8), ElevatedButton.icon(onPressed: () => _showSheet(), icon: const Icon(Icons.add), label: const Text('Add Site'))]));

    return Stack(children: [
      RefreshIndicator(onRefresh: _load, child: ListView.builder(padding: const EdgeInsets.fromLTRB(16, 16, 16, 80), itemCount: _sites.length, itemBuilder: (_, i) => _card(_sites[i]))),
      Positioned(right: 16, bottom: 16, child: FloatingActionButton.extended(onPressed: () => _showSheet(), backgroundColor: AppColors.primary, foregroundColor: Colors.white, icon: const Icon(Icons.add), label: const Text('Add Site', style: TextStyle(fontWeight: FontWeight.bold)))),
    ]);
  }

  Widget _card(TenantSite s) => Container(
    margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 4))]),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)), child: const Icon(Icons.location_on, color: AppColors.primary, size: 22)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          if (s.city != null && s.city!.isNotEmpty) Text(s.city!, style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
        ])),
        Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: s.isActive ? Colors.green.shade50 : Colors.red.shade50, borderRadius: BorderRadius.circular(20)),
          child: Text(s.isActive ? 'Active' : 'Inactive', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: s.isActive ? Colors.green.shade700 : Colors.red.shade700))),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        _chip(Icons.store, '${s.vendorCount} vendors'),
        if (s.building != null && s.building!.isNotEmpty) ...[const SizedBox(width: 8), _chip(Icons.business, s.building!)],
        if (s.floor != null && s.floor!.isNotEmpty) ...[const SizedBox(width: 8), _chip(Icons.layers, s.floor!)],
        const Spacer(),
        IconButton(icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.primary), onPressed: () => _showSheet(s: s), padding: EdgeInsets.zero, constraints: const BoxConstraints()),
        const SizedBox(width: 12),
        IconButton(icon: Icon(Icons.block, size: 20, color: Colors.red.shade400), onPressed: () => _deactivate(s), padding: EdgeInsets.zero, constraints: const BoxConstraints()),
      ]),
    ]),
  );

  Widget _chip(IconData ic, String l) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
    child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(ic, size: 14, color: Colors.grey.shade600), const SizedBox(width: 4), Text(l, style: TextStyle(fontSize: 11, color: Colors.grey.shade700, fontWeight: FontWeight.w500))]),
  );
}




