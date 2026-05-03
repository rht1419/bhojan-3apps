import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/admin_discovery_provider.dart';
import '../services/admin_discovery_service_interface.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../models/admin_discovery_models.dart';
import '../../../../features/auth/models/tenant_model.dart';
import '../../auth/providers/admin_auth_provider.dart';
import '../../vendors/screens/admin_vendor_detail_screen.dart';


class AdminVendorAssignmentScreen extends ConsumerStatefulWidget {
  final String tenantId;
  final String tenantName;
  const AdminVendorAssignmentScreen({super.key, required this.tenantId, required this.tenantName});
  @override
  ConsumerState<AdminVendorAssignmentScreen> createState() => _AssignState();
}

class _AssignState extends ConsumerState<AdminVendorAssignmentScreen> {
  late final AdminDiscoveryServiceInterface _svc;
  List<TenantVendorMapping> _assigned = [];
  List<Map<String, dynamic>> _unassigned = [];
  List<TenantSite> _sites = [];
  List<TenantModel> _tenants = [];
  String? _currentTenantId;
  String? _currentTenantName;

  String _filter = 'All';
  bool _loading = true;
  bool _initializing = true;



  @override
  void initState() {
    super.initState();
    _svc = ref.read(adminDiscoveryServiceProvider);
    _currentTenantId = widget.tenantId;
    _currentTenantName = widget.tenantName;
    _init();
  }

  Future<void> _init() async {
    final role = ref.read(adminAuthNotifierProvider).profile?.role;
    if (role == 'SUPER_ADMIN') {
      try {
        _tenants = await _svc.getTenants();
      } catch (_) {}
    }
    _initializing = false;
    _load();
  }

  Future<void> _load() async {
    if (_currentTenantId == null || _currentTenantId!.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (mounted) setState(() => _loading = true);
    try {
      final r = await Future.wait([
        _svc.getAssignments(_currentTenantId!),
        _svc.getUnassignedVendors(_currentTenantId!),
        _svc.getSites(_currentTenantId!),
      ]);
      _assigned = r[0] as List<TenantVendorMapping>;
      _unassigned = r[1] as List<Map<String, dynamic>>;
      _sites = r[2] as List<TenantSite>;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _getSiteIdForFilter() {
    if (_filter == 'All') return null;
    try {
      return _sites.firstWhere((s) => s.name == _filter).id;
    } catch (_) {
      return null;
    }
  }

  List<TenantVendorMapping> get _filteredAssigned => _filter == 'All'
      ? _assigned
      : _assigned.where((m) => m.siteName == _filter).toList();

  Future<void> _assign(String vendorId) async {
    try {
      await _svc.assignVendor({
        'tenant_id': _currentTenantId,
        'vendor_profile_id': vendorId,
        'site_id': _getSiteIdForFilter(),
      });
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _unassign(String mappingId) async {
    try {
      await _svc.removeAssignment(mappingId);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Future<void> _handleReorder(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) newIndex -= 1;
    
    final items = _filteredAssigned;
    final movedItem = items.removeAt(oldIndex);
    items.insert(newIndex, movedItem);

    try {
      final futures = <Future>[];
      for (int i = 0; i < items.length; i++) {
        futures.add(_svc.updateAssignment(items[i].id, {'display_order': i}));
      }
      await Future.wait(futures);
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update order: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_initializing) return const Center(child: CircularProgressIndicator());

    final profile = ref.watch(adminAuthNotifierProvider).profile;
    final isSuper = profile?.role == 'SUPER_ADMIN';

    return Column(
      children: [
        // Header / Tenant Selector
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Row(
              children: [
                const Icon(Icons.info_outline, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Text(
                  'Managing: $_currentTenantName',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),

        // Site Filter
        if (_sites.isNotEmpty)
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                _tab('All'),
                ..._sites.map((s) => _tab(s.name)),
              ],
            ),
          ),

        const SizedBox(height: 8),

        // Dual Pane Layout
        Expanded(
          child: Stack(
            children: [
              Row(
                children: [
                  // LEFT: Available
                  Expanded(
                    flex: 4,
                    child: _buildColumn(
                      title: 'Available',
                      color: Colors.blueGrey.shade50,
                      child: _unassigned.isEmpty && !_loading
                          ? Center(
                              child: Text('No available vendors',
                                  style: TextStyle(color: Colors.grey.shade500)))
                          : ListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: _unassigned.length,
                              itemBuilder: (context, index) {
                                final v = _unassigned[index];
                                return _buildVendorCard(v, onAdd: () => _assign(v['vendor_id']?.toString() ?? ''));
                              },
                            ),
                    ),
                  ),

                  // RIGHT: Assigned
                  Expanded(
                    flex: 6,
                    child: _buildColumn(
                      title: 'Assigned to ${_currentTenantName ?? 'Tenant'}',
                      color: Colors.white,
                      child: _filteredAssigned.isEmpty && !_loading
                          ? Center(
                              child: Text('Add vendors from the left to assign',
                                  style: TextStyle(color: Colors.grey.shade500)))
                          : ReorderableListView.builder(
                              padding: const EdgeInsets.all(12),
                              itemCount: _filteredAssigned.length,
                              onReorder: _handleReorder,
                              itemBuilder: (context, index) {
                                final m = _filteredAssigned[index];
                                return _buildMappingCard(m, key: ValueKey(m.id));
                              },
                            ),
                    ),
                  ),
                ],
              ),
              if (_loading)
                Container(
                  color: Colors.black12,
                  child: const Center(child: CircularProgressIndicator()),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tab(String label) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: _filter == label,
          selectedColor: AppColors.primary,
          labelStyle: TextStyle(
              color: _filter == label ? Colors.white : AppColors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 12),
          onSelected: (_) => setState(() => _filter = label),
        ),
      );

  Widget _buildColumn({
    required String title,
    required Color color,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        border: Border(left: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Text(
              title == 'Available' ? 'PLATFORM VENDORS' : title.toUpperCase(),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
                color: title == 'Available' ? AppColors.primary : Colors.grey.shade600,
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }

  Widget _buildVendorCard(Map<String, dynamic> v, {VoidCallback? onAdd}) {
    return Card(
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: CircleAvatar(
          radius: 18,
          backgroundColor: AppColors.primary.withValues(alpha: 0.1),
          backgroundImage: v['logo_url'] != null ? NetworkImage(v['logo_url']) : null,
          child: v['logo_url'] == null ? const Icon(Icons.store, size: 18, color: AppColors.primary) : null,
        ),
        title: Text(
          v['business_name'] ?? 'Vendor',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          v['cuisine'] ?? '',
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          overflow: TextOverflow.ellipsis,
        ),
        trailing: IconButton(
          icon: const Icon(Icons.add_circle_outline, color: AppColors.primary, size: 24),
          onPressed: onAdd,
        ),
      ),
    );
  }

  Widget _buildMappingCard(TenantVendorMapping m, {Key? key}) {
    return Card(
      key: key,
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundImage: m.logoUrl != null ? NetworkImage(m.logoUrl!) : null,
                  child: m.logoUrl == null ? const Icon(Icons.store) : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.businessName,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      if (m.siteName != null)
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.secondary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(m.siteName!,
                              style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.w600)),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.remove_circle_outline, color: Colors.red, size: 20),
                  onPressed: () => _unassign(m.id),
                ),
                const SizedBox(width: 4),
                IconButton(
                  icon: const Icon(Icons.menu, color: Colors.grey, size: 20),
                  tooltip: 'View vendor details',
                  onPressed: m.userId != null
                      ? () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AdminVendorDetailScreen(
                                vendorId: m.userId!,
                                vendorName: m.businessName,
                              ),
                            ),
                          )
                      : null,
                ),
              ],
            ),
            const Divider(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildToggle('Featured', m.isFeatured, (v) async {
                  await _svc.updateAssignment(m.id, {'is_featured': v});
                  _load();
                }),
                _buildToggle('Visible', m.isVisible, (v) async {
                  await _svc.updateAssignment(m.id, {'is_visible': v});
                  _load();
                }),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToggle(String label, bool value, Function(bool) onChanged) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        const SizedBox(width: 4),
        SizedBox(
          height: 24,
          child: Switch(
            value: value,
            onChanged: onChanged,
            activeColor: label == 'Visible' ? AppColors.success : AppColors.primary,
          ),
        ),
      ],
    );
  }
}
