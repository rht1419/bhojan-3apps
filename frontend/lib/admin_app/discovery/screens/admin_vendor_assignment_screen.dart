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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: AppColors.error),
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  List<TenantVendorMapping> get _filtered => _filter == 'All' ? _all : _all.where((m) => m.siteName == _filter).toList();

  Future<void> _showAssignSheet() async {
    List<Map<String, dynamic>> unassigned;
    try {
      unassigned = await _svc.getUnassignedVendors(widget.tenantId);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: AppColors.error),
        );
      }
      return;
    }
    if (!mounted) return;
    if (unassigned.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No unassigned vendors for this tenant.')),
      );
      return;
    }

    String? selectedVendorId = unassigned.first['vendor_id']?.toString();
    String? selectedSite = _sites.isNotEmpty ? _sites.first.id : null;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        bool busy = false;
        return StatefulBuilder(
          builder: (ctx, ss) => Padding(
            padding: EdgeInsets.only(
              left: 24,
              right: 24,
              top: 24,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Assign vendor',
                  style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  value: selectedVendorId,
                  decoration: InputDecoration(
                    labelText: 'Vendor',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  items: unassigned
                      .map(
                        (v) => DropdownMenuItem<String>(
                          value: v['vendor_id']?.toString(),
                          child: Text(v['business_name']?.toString() ?? ''),
                        ),
                      )
                      .toList(),
                  onChanged: busy
                      ? null
                      : (v) => ss(() => selectedVendorId = v),
                ),
                if (_sites.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: selectedSite,
                    decoration: InputDecoration(
                      labelText: 'Site (optional)',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    items: _sites
                        .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                        .toList(),
                    onChanged: busy ? null : (v) => ss(() => selectedSite = v),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: busy || selectedVendorId == null
                        ? null
                        : () async {
                            ss(() => busy = true);
                            try {
                              final body = <String, dynamic>{
                                'tenant_id': widget.tenantId,
                                'vendor_profile_id': selectedVendorId,
                              };
                              if (selectedSite != null) {
                                body['site_id'] = selectedSite;
                              }
                              await _svc.assignVendor(body);
                              if (!context.mounted) return;
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Assigned'),
                                  backgroundColor: AppColors.success,
                                ),
                              );
                              _load();
                            } catch (e) {
                              ss(() => busy = false);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('$e'),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
                              }
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: busy
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            'Assign',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _remove(TenantVendorMapping m) => showDialog(context: context, builder: (ctx) => AlertDialog(
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    title: const Text('Remove Vendor?'), content: Text('Remove ${m.businessName}?'),
    actions: [
      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
      ElevatedButton(onPressed: () async {
        Navigator.pop(ctx);
        try {
          await _svc.removeAssignment(m.id);
          _load();
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('$e'), backgroundColor: AppColors.error),
            );
          }
        }
      },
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
          Switch(value: m.isFeatured, activeColor: AppColors.primary, onChanged: (v) async {
            try {
              await _svc.updateAssignment(m.id, {'is_featured': v});
              _load();
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$e'), backgroundColor: AppColors.error),
                );
              }
            }
          }, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
        ]),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Text('Visible', style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
          Switch(value: m.isVisible, activeColor: AppColors.success, onChanged: (v) async {
            try {
              await _svc.updateAssignment(m.id, {'is_visible': v});
              _load();
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('$e'), backgroundColor: AppColors.error),
                );
              }
            }
          }, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
        ]),
      ]),
      IconButton(icon: Icon(Icons.close, color: Colors.red.shade400, size: 20), onPressed: () => _remove(m)),
    ]),
  );
}
