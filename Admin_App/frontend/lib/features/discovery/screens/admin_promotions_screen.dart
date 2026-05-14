import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/admin_discovery_provider.dart';
import '../services/admin_discovery_service_interface.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../models/admin_discovery_models.dart';


class AdminPromotionsScreen extends ConsumerStatefulWidget {
  final String tenantId;
  final String tenantName;
  const AdminPromotionsScreen({super.key, required this.tenantId, required this.tenantName});
  @override
  ConsumerState<AdminPromotionsScreen> createState() => _PromoState();
}

class _PromoState extends ConsumerState<AdminPromotionsScreen> {
  late final AdminDiscoveryServiceInterface _svc;
  List<AdminPromotion> _promos = [];
  bool _loading = true;



  @override
  void initState() {
    super.initState();
    _svc = ref.read(adminDiscoveryServiceProvider);
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _promos = await _svc.getPromotions(widget.tenantId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: AppColors.error),
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Color _statusColor(String s) {
    switch (s) { case 'Live': return Colors.green; case 'Scheduled': return Colors.blue; case 'Expired': return Colors.red; default: return Colors.grey; }
  }

  void _showForm({AdminPromotion? promo}) {
    final titleC = TextEditingController(text: promo?.title ?? '');
    final ctaC = TextEditingController(text: promo?.ctaText ?? '');
    final orderC = TextEditingController(text: '${promo?.displayOrder ?? 0}');
    final imageC = TextEditingController(text: promo?.bannerImageUrl ?? 'https://via.placeholder.com/800x200');
    final targetIdC = TextEditingController(text: promo?.targetId ?? '');
    final vendorIdC = TextEditingController(); // Auxiliary field for Category flow
    
    DateTime start = promo?.startAt ?? DateTime.now();
    DateTime end = promo?.endAt ?? DateTime.now().add(const Duration(days: 14));
    String targetType = promo?.targetType ?? 'VENDOR';
    final editing = promo != null;

    showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        bool busy = false;
        bool fetchingCats = false;
        List<Map<String, dynamic>> categories = [];
        String? selectedCatId = (targetType == 'CATEGORY' && editing) ? promo?.targetId : null;

        return StatefulBuilder(builder: (ctx, ss) => Padding(
          padding: EdgeInsets.only(left: 24, right: 24, top: 24, bottom: MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 20),
            Text(editing ? 'Edit Promotion' : 'Create Promotion', style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            _tf('Title *', titleC, 'Promotion title'),
            _tf('CTA Text', ctaC, 'e.g. Order Now'),
            if (!editing) _tf('Image URL *', imageC, 'https://...'),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: ListTile(title: const Text('Start Date', style: TextStyle(fontSize: 12)), subtitle: Text('${start.day}/${start.month}/${start.year}'),
                onTap: () async {
                  final d = await showDatePicker(context: context, initialDate: start, firstDate: DateTime.now().subtract(const Duration(days: 365)), lastDate: DateTime.now().add(const Duration(days: 365)));
                  if (d != null) ss(() => start = d);
                })),
              Expanded(child: ListTile(title: const Text('End Date', style: TextStyle(fontSize: 12)), subtitle: Text('${end.day}/${end.month}/${end.year}'),
                onTap: () async {
                  final d = await showDatePicker(context: context, initialDate: end, firstDate: start, lastDate: DateTime.now().add(const Duration(days: 365)));
                  if (d != null) ss(() => end = d);
                })),
            ]),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(value: targetType,
              decoration: InputDecoration(labelText: 'Target Type', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
              items: ['VENDOR', 'CATEGORY'].map((v) => DropdownMenuItem(value: v, child: Text(v == 'CATEGORY' ? 'MENU_CATEGORY' : v))).toList(),
              onChanged: (v) {
                ss(() { 
                  targetType = v ?? 'VENDOR'; 
                  if (targetType == 'VENDOR') selectedCatId = null;
                });
              }),
            const SizedBox(height: 16),
            
            if (targetType == 'VENDOR')
              _tf('Vendor UUID *', targetIdC, 'Enter Vendor Profile ID')
            else ...[
              // CATEGORY FLOW
              _tf('Vendor UUID (to find categories) *', vendorIdC, 'Paste Vendor ID here'),
              Align(alignment: Alignment.centerRight, child: TextButton.icon(
                onPressed: fetchingCats ? null : () async {
                  if (vendorIdC.text.trim().isEmpty) return;
                  ss(() => fetchingCats = true);
                  try {
                    final list = await _svc.getVendorCategories(vendorIdC.text.trim());
                    ss(() { categories = list; fetchingCats = false; });
                  } catch (e) {
                    ss(() => fetchingCats = false);
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error fetching categories: $e'), backgroundColor: Colors.red));
                  }
                },
                icon: fetchingCats ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.refresh, size: 16),
                label: const Text('Load Categories'),
              )),
              if (categories.isNotEmpty) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: selectedCatId,
                  decoration: InputDecoration(labelText: 'Select Category *', border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                  items: categories.map((c) => DropdownMenuItem(value: c['id'].toString(), child: Text(c['name'].toString()))).toList(),
                  onChanged: (v) => ss(() => selectedCatId = v),
                ),
              ] else if (!fetchingCats && vendorIdC.text.isNotEmpty)
                const Padding(padding: EdgeInsets.only(top: 8), child: Text('No categories found or invalid Vendor ID', style: TextStyle(color: Colors.orange, fontSize: 12))),
            ],

            const SizedBox(height: 8), _tf('Display Order', orderC, '0', num: true),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, height: 50, child: ElevatedButton(
              onPressed: busy ? null : () async {
                final finalTargetId = targetType == 'VENDOR' ? targetIdC.text.trim() : selectedCatId;
                if (titleC.text.trim().isEmpty || finalTargetId == null || finalTargetId.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please fill all required fields'), backgroundColor: Colors.orange));
                  return;
                }
                ss(() => busy = true);
                try {
                  if (!editing && imageC.text.trim().isEmpty) return;
                  final data = <String, dynamic>{
                    'title': titleC.text.trim(), 'cta_text': ctaC.text.trim(), 'target_type': targetType, 'target_id': finalTargetId,
                    'tenant_id': widget.tenantId, 'display_order': int.tryParse(orderC.text) ?? 0,
                  };
                  if (editing && promo != null) { data['is_active'] = true; await _svc.updatePromotion(promo.id, data); }
                  else { data['image_url'] = imageC.text.trim(); data['start_at'] = start.toUtc().toIso8601String(); data['end_at'] = end.toUtc().toIso8601String(); await _svc.createPromotion(data); }
                  if (!mounted) return; Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(editing ? 'Updated' : 'Created'), backgroundColor: AppColors.success)); _load();
                } catch (e) { 
                  ss(() => busy = false); 
                  if (mounted) {
                    final msg = e.toString().replaceAll('Exception: ', '');
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: Colors.red));
                  }
                }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : Text(editing ? 'Save' : 'Create', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            )),
          ])),
        ));
      },
    );
  }

  Widget _tf(String label, TextEditingController c, String hint, {bool num = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey.shade600)), const SizedBox(height: 6),
      TextFormField(controller: c, keyboardType: num ? TextInputType.number : null,
        decoration: InputDecoration(hintText: hint, filled: true, fillColor: Colors.grey.shade50,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: Colors.grey.shade300)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: Colors.grey.shade300)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12))),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_promos.isEmpty) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Icon(Icons.campaign_outlined, size: 64, color: Colors.grey.shade300), const SizedBox(height: 16),
      Text('No promotions', style: TextStyle(color: Colors.grey.shade500, fontSize: 18)), const SizedBox(height: 12),
      ElevatedButton.icon(onPressed: () => _showForm(), icon: const Icon(Icons.add), label: const Text('Create')),
    ]));
    return Stack(children: [
      RefreshIndicator(onRefresh: _load, child: ListView.builder(padding: const EdgeInsets.fromLTRB(16, 16, 16, 80), itemCount: _promos.length, itemBuilder: (_, i) => _card(_promos[i]))),
      Positioned(right: 16, bottom: 16, child: FloatingActionButton.extended(onPressed: () => _showForm(), backgroundColor: AppColors.primary, foregroundColor: Colors.white, icon: const Icon(Icons.add), label: const Text('Create', style: TextStyle(fontWeight: FontWeight.bold)))),
    ]);
  }

  Widget _card(AdminPromotion p) {
    final status = p.statusLabel; final sc = _statusColor(status);
    return Container(
      margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 4))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (p.bannerImageUrl != null) ClipRRect(borderRadius: BorderRadius.circular(10),
          child: Image.network(p.bannerImageUrl!, height: 120, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(height: 120, color: Colors.grey.shade200, child: const Icon(Icons.image, size: 40)))),
        if (p.bannerImageUrl != null) const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text(p.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), decoration: BoxDecoration(color: sc.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
            child: Text(status, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: sc))),
        ]),
        const SizedBox(height: 8),
        if (p.startAt != null || p.endAt != null) Text('${p.startAt != null ? "${p.startAt!.day}/${p.startAt!.month}/${p.startAt!.year}" : "?"} — ${p.endAt != null ? "${p.endAt!.day}/${p.endAt!.month}/${p.endAt!.year}" : "?"}',
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        const SizedBox(height: 10),
        Row(children: [
          Text('Active', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          Switch(value: p.isActive, activeColor: AppColors.success, onChanged: (v) async { try { await _svc.togglePromotion(p.id, v); _load(); } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: Colors.red)); } }, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
          const Spacer(),
          IconButton(icon: const Icon(Icons.edit_outlined, size: 20, color: AppColors.primary), onPressed: () => _showForm(promo: p), padding: EdgeInsets.zero, constraints: const BoxConstraints()),
          const SizedBox(width: 12),
          IconButton(icon: Icon(Icons.delete_outline, size: 20, color: Colors.red.shade400), onPressed: () async { try { await _svc.deletePromotion(p.id); _load(); } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: Colors.red)); } }, padding: EdgeInsets.zero, constraints: const BoxConstraints()),
        ]),
      ]),
    );
  }
}




