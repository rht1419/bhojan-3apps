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

class _VisState extends ConsumerState<AdminVendorVisibilityScreen> {
  late final AdminDiscoveryServiceInterface _svc;
  List<TenantVendorMapping> _vendors = [];
  bool _loading = true;



  @override
  void initState() {
    super.initState();
    _svc = ref.read(adminDiscoveryServiceProvider);
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try { _vendors = await _svc.getAssignments(widget.tenantId); } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: Colors.red)); }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _toggleAll(bool visible) async {
    bool hasError = false;
    for (final v in _vendors) { try { await _svc.toggleVisibility(v.id, visible); } catch (_) { hasError = true; } }
    if (hasError && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed to update some vendors'), backgroundColor: Colors.red));
    _load();
  }

  @override
  Widget build(BuildContext context) {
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
    child: Column(children: [
      Row(children: [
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
        if (m.isSuspended)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: Colors.red.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)),
            child: const Text('SUSPENDED', style: TextStyle(color: Colors.red, fontSize: 10, fontWeight: FontWeight.bold)),
          ),
        PopupMenuButton<String>(
          onSelected: (val) => _handleAction(val, m),
          itemBuilder: (context) => [
            if (!m.isSuspended)
              const PopupMenuItem(value: 'SUSPEND', child: Row(children: [Icon(Icons.block, size: 18, color: Colors.red), SizedBox(width: 8), Text('Suspend Vendor')])),
            if (m.isSuspended)
              const PopupMenuItem(value: 'REACTIVATE', child: Row(children: [Icon(Icons.check_circle_outline, size: 18, color: Colors.green), SizedBox(width: 8), Text('Reactivate Vendor')])),
            if (m.isActivePlatform)
              const PopupMenuItem(value: 'PLATFORM_HIDE', child: Row(children: [Icon(Icons.public_off, size: 18, color: Colors.orange), SizedBox(width: 8), Text('Hide Platform-wide')])),
            if (!m.isActivePlatform)
              const PopupMenuItem(value: 'PLATFORM_SHOW', child: Row(children: [Icon(Icons.public, size: 18, color: Colors.blue), SizedBox(width: 8), Text('Show Platform-wide')])),
          ],
        ),
      ]),
      const Divider(height: 20),
      Row(children: [
        Text('Visible in ${widget.tenantName}', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        const Spacer(),
        Switch(value: m.isVisible, activeColor: AppColors.success, onChanged: (v) async { try { await _svc.toggleVisibility(m.id, v); await _load(); } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: Colors.red)); } }),
      ]),
    ]),
  );

  Future<void> _handleAction(String action, TenantVendorMapping m) async {
    switch (action) {
      case 'SUSPEND':
        final reason = await _promptReason('Suspend Vendor', hint: 'Reason (min 3 chars)');
        if (reason == null) return;
        
        final trimmedReason = reason.trim();
        if (trimmedReason.length < 3) {
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Reason must be at least 3 characters'), backgroundColor: Colors.orange));
          return;
        }

        try {
          await _svc.suspendVendor(m.vendorProfileId, trimmedReason);
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vendor suspended successfully'), backgroundColor: AppColors.success));
        } catch (e) { 
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Suspension failed: $e'), backgroundColor: Colors.red)); 
        }
        break;

      case 'REACTIVATE':
        try {
          await _svc.reactivateVendor(m.vendorProfileId);
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vendor reactivated successfully'), backgroundColor: AppColors.success));
        } catch (e) { 
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Reactivation failed: $e'), backgroundColor: Colors.red)); 
        }
        break;

      case 'PLATFORM_HIDE':
        try {
          await _svc.updateVendorProfile(m.vendorProfileId, {'is_active': false});
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vendor hidden platform-wide'), backgroundColor: Colors.orange));
        } catch (e) { 
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Update failed: $e'), backgroundColor: Colors.red)); 
        }
        break;

      case 'PLATFORM_SHOW':
        try {
          await _svc.updateVendorProfile(m.vendorProfileId, {'is_active': true});
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Vendor now visible platform-wide'), backgroundColor: AppColors.success));
        } catch (e) { 
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Update failed: $e'), backgroundColor: Colors.red)); 
        }
        break;
    }
    await _load();
  }

  Future<String?> _promptReason(String title, {String hint = 'Reason'}) async {
    final controller = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('This action will be logged for audit purposes.', style: TextStyle(fontSize: 13, color: Colors.grey)),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              autofocus: true,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Reason',
                hintText: hint,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
            child: const Text('PROCEED'),
          ),
        ],
      ),
    );
  }
}




