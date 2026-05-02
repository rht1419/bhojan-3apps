import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/admin_discovery_provider.dart';
import '../services/admin_discovery_service_interface.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../models/admin_discovery_models.dart';
import '../../../../features/auth/models/tenant_model.dart';
import '../../auth/providers/admin_auth_provider.dart';


class AdminVendorAssignmentScreen extends ConsumerStatefulWidget {
  final String tenantId;
  final String tenantName;
  const AdminVendorAssignmentScreen({super.key, required this.tenantId, required this.tenantName});
  @override
  ConsumerState<AdminVendorAssignmentScreen> createState() => _AssignState();
}

class _AssignState extends ConsumerState<AdminVendorAssignmentScreen> with AutomaticKeepAliveClientMixin {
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
  bool get wantKeepAlive => true;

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
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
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
    }
    if (mounted) setState(() => _loading = false);
  }

  List<TenantVendorMapping> get _filteredAssigned => _filter == 'All'
      ? _assigned
      : _assigned.where((m) => m.siteName == _filter).toList();

  Future<void> _assign(String vendorId) async {
    try {
      await _svc.assignVendor({
        'tenant_id': _currentTenantId,
        'vendor_profile_id': vendorId,
        if (_filter != 'All')
          'site_id': _sites.firstWhere((s) => s.name == _filter).id,
      });
      _load();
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
      _load();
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
    super.build(context);
    if (_initializing) return const Center(child: CircularProgressIndicator());

    final profile = ref.watch(adminAuthNotifierProvider).profile;
    final isSuper = profile?.role == 'SUPER_ADMIN';

    return Column(
      children: [
        // Header / Tenant Selector
        if (isSuper && _tenants.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: DropdownButtonFormField<String>(
              value: _currentTenantId,
              decoration: InputDecoration(
                labelText: 'Switch Tenant',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              items: _tenants
                  .map((t) => DropdownMenuItem(value: t.id, child: Text(t.name)))
                  .toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _currentTenantId = val;
                    _currentTenantName =
                        _tenants.firstWhere((t) => t.id == val).name;
                  });
                  _load();
                }
              },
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
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : Row(
                  children: [
                    // LEFT: Available
                    Expanded(
                      flex: 4,
                      child: _buildColumn(
                        title: 'Available',
                        color: Colors.blueGrey.shade50,
                        child: _unassigned.isEmpty
                            ? Center(
                                child: Text('No available vendors',
                                    style: TextStyle(color: Colors.grey.shade500)))
                            : ListView.builder(
                                padding: const EdgeInsets.all(12),
                                itemCount: _unassigned.length,
                                itemBuilder: (context, index) {
                                  final v = _unassigned[index];
                                  return Draggable<String>(
                                    data: v['vendor_id']?.toString(),
                                    feedback: _buildVendorCard(v, isDragging: true),
                                    childWhenDragging: Opacity(
                                      opacity: 0.3,
                                      child: _buildVendorCard(v),
                                    ),
                                    child: _buildVendorCard(v),
                                  );
                                },
                              ),
                        onAccept: (mappingId) => _unassign(mappingId),
                      ),
                    ),

                    // RIGHT: Assigned
                    Expanded(
                      flex: 6,
                      child: _buildColumn(
                        title: 'Assigned to ${_currentTenantName ?? 'Tenant'}',
                        color: Colors.white,
                        child: _filteredAssigned.isEmpty
                            ? Center(
                                child: Text('Drag vendors here to assign',
                                    style: TextStyle(color: Colors.grey.shade500)))
                            : ReorderableListView.builder(
                                padding: const EdgeInsets.all(12),
                                itemCount: _filteredAssigned.length,
                                onReorder: _handleReorder,
                                itemBuilder: (context, index) {
                                  final m = _filteredAssigned[index];
                                  return Draggable<String>(
                                    key: ValueKey(m.id),
                                    data: m.id, // For unassignment
                                    feedback: SizedBox(
                                      width: MediaQuery.of(context).size.width * 0.4,
                                      child: _buildMappingCard(m, isDragging: true),
                                    ),
                                    childWhenDragging: Opacity(
                                      opacity: 0.3,
                                      child: _buildMappingCard(m),
                                    ),
                                    child: _buildMappingCard(m),
                                  );
                                },
                              ),
                        onAccept: (vendorId) => _assign(vendorId),
                      ),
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
    required Function(String) onAccept,
  }) {
    return DragTarget<String>(
      onWillAccept: (data) => data != null,
      onAccept: onAccept,
      builder: (context, candidateData, rejectedData) {
        final isOver = candidateData.isNotEmpty;
        return Container(
          decoration: BoxDecoration(
            color: isOver ? AppColors.primary.withValues(alpha: 0.05) : color,
            border: isOver
                ? Border.all(color: AppColors.primary, width: 2)
                : Border(left: BorderSide(color: Colors.grey.shade200)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Text(
                  title.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.2,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
              Expanded(child: child),
            ],
          ),
        );
      },
    );
  }

  Widget _buildVendorCard(Map<String, dynamic> v, {bool isDragging = false}) {
    return Card(
      elevation: isDragging ? 8 : 1,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: CircleAvatar(
          radius: 18,
          backgroundImage: v['logo_url'] != null ? NetworkImage(v['logo_url']) : null,
          child: v['logo_url'] == null ? const Icon(Icons.store, size: 18) : null,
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
        trailing: const Icon(Icons.drag_indicator, color: Colors.grey, size: 20),
      ),
    );
  }

  Widget _buildMappingCard(TenantVendorMapping m, {bool isDragging = false}) {
    return Card(
      elevation: isDragging ? 8 : 2,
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
