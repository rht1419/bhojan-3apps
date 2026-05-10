import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/interceptors/auth_interceptor.dart';
import '../../../../core/api/interceptors/error_interceptor.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/utils/web_file_tools.dart';
import '../models/admin_vendor_models.dart';
import '../services/admin_vendor_service.dart';

final _vendorServiceProvider = Provider<AdminVendorService>((ref) {
  final storage = StorageService.instance;
  final api = ApiClient();
  api.dio.interceptors.add(AuthInterceptor(storage, api.dio));
  api.dio.interceptors.add(ErrorInterceptor());
  return AdminVendorService(api);
});

final _vendorSlotsServiceProvider = Provider<AdminVendorSlotsService>((ref) {
  final storage = StorageService.instance;
  final api = ApiClient();
  api.dio.interceptors.add(AuthInterceptor(storage, api.dio));
  api.dio.interceptors.add(ErrorInterceptor());
  return AdminVendorSlotsService(api);
});

class _AdminCategorySlot {
  String? id;
  List<int> daysOfWeek;
  TimeOfDay startTime;
  TimeOfDay endTime;
  String? label;
  List<Map<String, dynamic>> categories;

  _AdminCategorySlot({
    this.id,
    required this.daysOfWeek,
    required this.startTime,
    required this.endTime,
    this.label,
    required this.categories,
  });
}

class AdminVendorDetailScreen extends ConsumerStatefulWidget {
  final String vendorId;
  final String? vendorName;

  const AdminVendorDetailScreen({super.key, required this.vendorId, this.vendorName});

  @override
  ConsumerState<AdminVendorDetailScreen> createState() => _AdminVendorDetailScreenState();
}

class _AdminVendorDetailScreenState extends ConsumerState<AdminVendorDetailScreen> {
  AdminVendor? _vendor;
  bool _loading = true;
  String? _error;
  bool _actionLoading = false;

  List<Map<String, dynamic>> _documents = [];
  bool _docsLoading = true;
  final Map<String, bool> _docActionLoading = {};
  bool _slotsLoading = true;
  List<_AdminCategorySlot> _slots = [];
  List<Map<String, dynamic>> _allCategories = [];
  bool _canEditSlots = true;
  bool _acceptsOrders = true;
  int? _maxParallel;
  bool _capacityLoading = true;

  @override
  void initState() {
    super.initState();
    _loadVendor();
    _loadDocuments();
    _loadSlotData();
    _loadCapacity();
  }

  static TimeOfDay _parseHm(String? s) {
    if (s == null || s.length < 4) return const TimeOfDay(hour: 9, minute: 0);
    final parts = s.split(':');
    if (parts.length < 2) return const TimeOfDay(hour: 9, minute: 0);
    return TimeOfDay(
      hour: (int.tryParse(parts[0]) ?? 9).clamp(0, 23),
      minute: (int.tryParse(parts[1]) ?? 0).clamp(0, 59),
    );
  }

  static String _fmtHm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  static const _dayNamesShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static String _dayChipLabel(int d) {
    if (d == -1) return 'Every Day';
    if (d >= 0 && d <= 6) return _dayNamesShort[d];
    return '?';
  }

  Future<void> _loadVendor() async {
    try {
      final service = ref.read(_vendorServiceProvider);
      final vendor = await service.getVendor(widget.vendorId);
      if (mounted) setState(() { _vendor = vendor; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = 'Failed to load vendor details.'; _loading = false; });
    }
  }

  Future<void> _loadDocuments() async {
    try {
      final service = ref.read(_vendorServiceProvider);
      final docs = await service.getVendorDocuments(widget.vendorId);
      if (mounted) setState(() { _documents = docs; _docsLoading = false; });
    } catch (_) {
      if (mounted) setState(() { _docsLoading = false; });
    }
  }

  Future<void> _loadSlotData() async {
    try {
      final service = ref.read(_vendorSlotsServiceProvider);
      final results = await Future.wait([
        service.getSlots(widget.vendorId),
        service.getCategories(widget.vendorId),
      ]);
      final slotResponse = results[0] as Map<String, dynamic>;
      final categories = results[1] as List<Map<String, dynamic>>;
      final slots = slotResponse['slots'] as List? ?? [];
      final canEditSlots = slotResponse['can_edit_slots'] as bool? ?? true;
      if (!mounted) return;
      setState(() {
        _canEditSlots = canEditSlots;
        _allCategories = categories;
        _slots = slots
            .map(
              (s) => _AdminCategorySlot(
                id: s['id'] as String?,
                daysOfWeek: (s['days_of_week'] as List?)
                        ?.map((d) => (d as num).toInt())
                        .toList() ??
                    [-1],
                startTime: _parseHm(s['start_time_ist']?.toString()),
                endTime: _parseHm(s['end_time_ist']?.toString()),
                label: s['label'] as String?,
                categories: (s['categories'] as List? ?? [])
                    .map((c) => Map<String, dynamic>.from(c as Map))
                    .toList(),
              ),
            )
            .toList();
        _slotsLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _slotsLoading = false);
    }
  }

  Future<void> _loadCapacity() async {
    try {
      final service = ref.read(_vendorServiceProvider);
      final data = await service.getVendorCapacity(widget.vendorId);
      if (!mounted) return;
      setState(() {
        _acceptsOrders = data['accepts_orders'] as bool? ?? true;
        _maxParallel = data['max_parallel'] as int?;
        _capacityLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _capacityLoading = false);
    }
  }

  Future<void> _verifyDoc(String docId, String action) async {
    setState(() => _docActionLoading[docId] = true);
    try {
      final service = ref.read(_vendorServiceProvider);
      await service.verifyDocument(widget.vendorId, docId, action);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(action == 'VERIFY' ? 'Document verified.' : 'Document rejected.'),
            backgroundColor: action == 'VERIFY' ? AppColors.success : AppColors.error,
          ),
        );
        _loadDocuments();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Action failed. Please try again.'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _docActionLoading.remove(docId));
    }
  }

  void _downloadDocument(String fileUrl) {
    final separator = fileUrl.contains('?') ? '&' : '?';
    openInBrowser('${fileUrl}${separator}download=1');
  }

  void _showActionSheet(bool isSuspending) {
    final reasonCtrl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        bool sheetLoading = false;
        return StatefulBuilder(
          builder: (ctx, setSheetState) => Padding(
            padding: EdgeInsets.only(
              left: 24, right: 24, top: 24,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  isSuspending ? 'Suspend ${_vendor?.name}?' : 'Reactivate ${_vendor?.name}?',
                  style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  isSuspending
                      ? 'This will immediately halt all vendor operations.'
                      : 'This vendor will be restored to the active listings.',
                  style: TextStyle(color: Colors.grey.shade600, height: 1.4),
                ),
                const SizedBox(height: 20),
                const Text('REASON', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2, color: Colors.grey)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: reasonCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: isSuspending ? 'e.g. Policy violation...' : 'e.g. Issue resolved...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary)),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: sheetLoading ? null : () async {
                      if (reasonCtrl.text.trim().isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Please provide a reason'), backgroundColor: Colors.orange),
                        );
                        return;
                      }
                      setSheetState(() { sheetLoading = true; });
                      try {
                        final service = ref.read(_vendorServiceProvider);
                        if (isSuspending) {
                          await service.suspendVendor(widget.vendorId, reasonCtrl.text.trim());
                        } else {
                          await service.reactivateVendor(widget.vendorId, reasonCtrl.text.trim());
                        }
                        if (!mounted) return;
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(isSuspending ? 'Vendor suspended.' : 'Vendor reactivated.'),
                            backgroundColor: isSuspending ? Colors.red.shade700 : AppColors.success,
                          ),
                        );
                        setState(() { _actionLoading = false; });
                        _loadVendor();
                      } on AdminVendorException catch (e) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(e.userMessage), backgroundColor: Colors.red),
                        );
                      } catch (_) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Something went wrong. Please try again.'), backgroundColor: Colors.red),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isSuspending ? Colors.red : AppColors.success,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: sheetLoading
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : Text(isSuspending ? 'Confirm Suspend' : 'Confirm Reactivate',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Cancel', style: TextStyle(color: AppColors.primary)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.tertiary,
        iconTheme: const IconThemeData(color: Colors.white),
        title: Text(widget.vendorName ?? 'Vendor Detail', style: AppTextStyles.headlineSmall.copyWith(color: Colors.white)),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(color: Colors.red)))
              : _vendor == null
                  ? const Center(child: Text('Vendor not found.'))
                  : _buildContent(),
    );
  }

  Widget _buildContent() {
    final v = _vendor!;
    final isSuspended = v.isSuspended;
    final isActive = v.isActive && !isSuspended;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(v.name, style: AppTextStyles.headlineMedium.copyWith(fontWeight: FontWeight.bold)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: isActive ? Colors.green.shade100 : Colors.red.shade100,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isActive ? 'Active' : 'Suspended',
                        style: TextStyle(
                          color: isActive ? Colors.green.shade800 : Colors.red.shade800,
                          fontWeight: FontWeight.bold, fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 12),
                _infoRow(Icons.person, 'Contact', v.contactName ?? 'N/A'),
                _infoRow(Icons.phone, 'Phone', v.phone),
                _infoRow(Icons.email, 'Email', v.email),
                _infoRow(Icons.location_on, 'Address', '${v.address}, ${v.city}, ${v.state} - ${v.pincode}'),
                if (v.gstin != null && v.gstin!.isNotEmpty)
                  _infoRow(Icons.receipt_long, 'GSTIN', v.gstin!),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Documents section
          _buildDocumentsSection(),
          const SizedBox(height: 24),

          _buildCategorySlotsSection(),
          const SizedBox(height: 24),

          _buildCapacitySection(),
          const SizedBox(height: 24),

          // Action buttons
          if (isActive)
            _actionButton(
              label: 'Suspend Vendor',
              icon: Icons.block,
              color: Colors.red,
              onTap: () => _showActionSheet(true),
            ),
          if (isSuspended)
            _actionButton(
              label: 'Reactivate Vendor',
              icon: Icons.check_circle_outline,
              color: AppColors.success,
              onTap: () => _showActionSheet(false),
            ),
        ],
      ),
    );
  }

  Widget _buildDocumentsSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Documents', style: AppTextStyles.headlineSmall),
              if (!_docsLoading)
                IconButton(
                  icon: const Icon(Icons.refresh, size: 20, color: AppColors.primary),
                  onPressed: _loadDocuments,
                  tooltip: 'Refresh',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_docsLoading)
            const Center(child: Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(strokeWidth: 2),
            ))
          else if (_documents.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.folder_open, color: Colors.grey.shade400),
                  const SizedBox(width: 12),
                  Text('No documents uploaded yet.', style: TextStyle(color: Colors.grey.shade500)),
                ],
              ),
            )
          else
            ...List.generate(_documents.length, (i) {
              final doc = _documents[i];
              return Padding(
                padding: EdgeInsets.only(bottom: i < _documents.length - 1 ? 10 : 0),
                child: _buildDocRow(doc),
              );
            }),
        ],
      ),
    );
  }

  Future<void> _showSlotSheet({_AdminCategorySlot? existing}) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AdminSlotSheet(
        existing: existing,
        allCategories: _allCategories,
        onSave: (slot) async {
          final service = ref.read(_vendorSlotsServiceProvider);
          final body = {
            'days_of_week': slot.daysOfWeek,
            'start_time_ist': _fmtHm(slot.startTime),
            'end_time_ist': _fmtHm(slot.endTime),
            if (slot.label != null && slot.label!.isNotEmpty) 'label': slot.label,
            'category_ids': slot.categories.map((c) => c['id'] as String).toList(),
          };
          if (existing?.id != null) {
            await service.updateSlot(widget.vendorId, existing!.id!, body);
          } else {
            await service.createSlot(widget.vendorId, body);
          }
          await _loadSlotData();
        },
      ),
    );
  }

  Future<void> _deleteSlot(_AdminCategorySlot slot) async {
    if (slot.id == null) return;
    try {
      final service = ref.read(_vendorSlotsServiceProvider);
      await service.deleteSlot(widget.vendorId, slot.id!);
      await _loadSlotData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Slot deleted.'),
          backgroundColor: AppColors.primary,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not delete slot.'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  Widget _buildCategorySlotsSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Category Slots', style: AppTextStyles.headlineSmall),
              IconButton(
                onPressed: _loadSlotData,
                icon: const Icon(Icons.refresh, color: AppColors.primary, size: 20),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Configure slot-wise categories (e.g. Breakfast, Lunch, Snacks).',
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                _canEditSlots ? Icons.lock_open_outlined : Icons.lock_outline,
                size: 18,
                color: _canEditSlots ? AppColors.success : AppColors.error,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Allow vendor to edit slots',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Switch.adaptive(
                value: _canEditSlots,
                onChanged: (v) async {
                  try {
                    await ref.read(_vendorSlotsServiceProvider).setSlotAccess(widget.vendorId, v);
                    if (!mounted) return;
                    setState(() => _canEditSlots = v);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(v ? 'Slot access granted' : 'Slot access revoked'),
                        backgroundColor: AppColors.primary,
                      ),
                    );
                  } catch (_) {
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Could not update slot access.'),
                        backgroundColor: AppColors.error,
                      ),
                    );
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (_slotsLoading)
            const Center(child: Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(strokeWidth: 2),
            ))
          else if (_slots.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Text('No category slots configured.', style: TextStyle(color: Colors.grey.shade600)),
            )
          else
            ..._slots.map(_buildSlotCard),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _allCategories.isEmpty ? null : () => _showSlotSheet(),
              icon: const Icon(Icons.add),
              label: const Text('Add Slot'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.primary),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCapacitySection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Order Capacity', style: AppTextStyles.headlineSmall),
              if (!_capacityLoading)
                IconButton(
                  icon: const Icon(Icons.edit_outlined, color: AppColors.primary, size: 20),
                  onPressed: _showCapacitySheet,
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Override',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (_capacityLoading)
            const Center(child: Padding(
              padding: EdgeInsets.all(12),
              child: CircularProgressIndicator(strokeWidth: 2),
            ))
          else ...[
            Row(
              children: [
                Icon(
                  _acceptsOrders ? Icons.check_circle_outline : Icons.block_outlined,
                  size: 18,
                  color: _acceptsOrders ? AppColors.success : AppColors.error,
                ),
                const SizedBox(width: 8),
                Text(
                  _acceptsOrders ? 'Accepting orders' : 'Orders paused (admin override)',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: _acceptsOrders ? AppColors.success : AppColors.error,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.layers_outlined, size: 18, color: Colors.grey.shade600),
                const SizedBox(width: 8),
                Text(
                  'Max parallel orders: ${_maxParallel != null ? _maxParallel.toString() : 'Default (50)'}',
                  style: TextStyle(color: Colors.grey.shade700),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _showCapacitySheet() {
    bool sheetAcceptsOrders = _acceptsOrders;
    final maxCtrl = TextEditingController(text: _maxParallel?.toString() ?? '');
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        bool sheetLoading = false;
        return StatefulBuilder(
          builder: (ctx, setSheetState) => Padding(
            padding: EdgeInsets.only(
              left: 24, right: 24, top: 24,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40, height: 4,
                    decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 20),
                Text('Override Order Capacity', style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(
                  'Admin overrides take effect immediately for this vendor.',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(child: Text('Accept new orders', style: TextStyle(fontWeight: FontWeight.w600))),
                    Switch.adaptive(
                      value: sheetAcceptsOrders,
                      onChanged: (v) => setSheetState(() => sheetAcceptsOrders = v),
                      activeColor: AppColors.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text('MAX PARALLEL ORDERS', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1.2, color: Colors.grey)),
                const SizedBox(height: 8),
                TextFormField(
                  controller: maxCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    hintText: 'Leave blank to use default (50)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary)),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: sheetLoading ? null : () async {
                      final maxVal = maxCtrl.text.trim().isNotEmpty ? int.tryParse(maxCtrl.text.trim()) : null;
                      if (maxCtrl.text.trim().isNotEmpty && maxVal == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Max parallel orders must be a number'), backgroundColor: Colors.orange),
                        );
                        return;
                      }
                      setSheetState(() => sheetLoading = true);
                      try {
                        final service = ref.read(_vendorServiceProvider);
                        final result = await service.overrideCapacity(
                          widget.vendorId,
                          acceptsOrders: sheetAcceptsOrders,
                          maxParallel: maxVal,
                        );
                        if (!mounted) return;
                        Navigator.of(ctx).pop();
                        setState(() {
                          _acceptsOrders = result['accepts_orders'] as bool? ?? sheetAcceptsOrders;
                          _maxParallel = result['max_parallel'] as int?;
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Capacity override applied.'), backgroundColor: AppColors.success),
                        );
                      } on AdminVendorException catch (e) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(e.userMessage), backgroundColor: Colors.red),
                        );
                      } catch (_) {
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Something went wrong.'), backgroundColor: Colors.red),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: sheetLoading
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Text('Apply Override', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Cancel', style: TextStyle(color: AppColors.primary)),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSlotCard(_AdminCategorySlot slot) {
    final sortedDays = [...slot.daysOfWeek]..sort();
    final dayChips = sortedDays.contains(-1)
        ? <Widget>[_slotDayChip('Every Day')]
        : sortedDays
            .where((d) => d >= 0 && d <= 6)
            .map((d) => Padding(
                  padding: const EdgeInsets.only(right: 6, bottom: 4),
                  child: _slotDayChip(_dayChipLabel(d)),
                ))
            .toList();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Wrap(children: dayChips)),
          const SizedBox(width: 6),
          Text(
            '${slot.startTime.format(context)}  →  ${slot.endTime.format(context)}',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined, color: AppColors.primary, size: 20),
            onPressed: () => _showSlotSheet(existing: slot),
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 20),
            onPressed: () => _deleteSlot(slot),
            visualDensity: VisualDensity.compact,
          ),
        ]),
        if (slot.label != null && slot.label!.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(slot.label!, style: TextStyle(color: Colors.grey.shade700, fontWeight: FontWeight.w600)),
        ],
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: slot.categories
              .map((cat) => Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(cat['name'] as String? ?? '', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  ))
              .toList(),
        ),
      ]),
    );
  }

  Widget _slotDayChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.primary,
        ),
      ),
    );
  }

  Widget _buildDocRow(Map<String, dynamic> doc) {
    final docId = doc['id']?.toString() ?? '';
    final docType = doc['doc_type']?.toString() ?? '';
    final status = doc['status']?.toString() ?? 'PENDING';
    final fileUrl = doc['file_url']?.toString();
    final isLoading = _docActionLoading[docId] == true;

    final label = _docTypeLabel(docType);
    final (statusColor, statusBg, statusIcon) = _statusStyle(status);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(statusIcon, size: 16, color: statusColor),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(10)),
                child: Text(status, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: statusColor)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (fileUrl != null && fileUrl.isNotEmpty)
                _smallButton(
                  label: 'View',
                  icon: Icons.open_in_new,
                  color: AppColors.primary,
                  onTap: () => openInBrowser(fileUrl),
                ),
              if (fileUrl != null && fileUrl.isNotEmpty) ...[
                const SizedBox(width: 8),
                _smallButton(
                  label: 'Download',
                  icon: Icons.download,
                  color: AppColors.primary,
                  onTap: () => _downloadDocument(fileUrl),
                ),
                const SizedBox(width: 8),
              ],
              if (status == 'PENDING') ...[
                if (isLoading)
                  const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                else ...[
                  _smallButton(
                    label: 'Verify',
                    icon: Icons.check,
                    color: AppColors.success,
                    onTap: () => _verifyDoc(docId, 'VERIFY'),
                  ),
                  const SizedBox(width: 8),
                  _smallButton(
                    label: 'Reject',
                    icon: Icons.close,
                    color: AppColors.error,
                    onTap: () => _verifyDoc(docId, 'REJECT'),
                  ),
                ],
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _smallButton({required String label, required IconData icon, required Color color, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          border: Border.all(color: color.withValues(alpha: 0.4)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }

  String _docTypeLabel(String type) {
    const labels = {
      'FSSAI_LICENSE': 'FSSAI License',
      'GST_CERTIFICATE': 'GST Certificate',
      'SHOP_ESTABLISHMENT': 'Shop & Establishment License',
      'PAN_CARD': 'PAN Card',
      'BANK_PROOF': 'Bank Account Proof',
      'OWNER_ID_PROOF': 'Owner ID Proof',
    };
    return labels[type] ?? type;
  }

  (Color, Color, IconData) _statusStyle(String status) {
    switch (status) {
      case 'VERIFIED':
        return (Colors.green.shade700, Colors.green.shade50, Icons.check_circle);
      case 'REJECTED':
        return (Colors.red.shade700, Colors.red.shade50, Icons.cancel);
      default:
        return (Colors.orange.shade700, Colors.orange.shade50, Icons.access_time);
    }
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade500, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
                const SizedBox(height: 2),
                Text(value, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionButton({required String label, required IconData icon, required Color color, required VoidCallback onTap}) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        onPressed: _actionLoading ? null : onTap,
        icon: Icon(icon, color: color),
        label: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 15)),
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: color, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}

class _AdminSlotSheet extends StatefulWidget {
  final _AdminCategorySlot? existing;
  final List<Map<String, dynamic>> allCategories;
  final Future<void> Function(_AdminCategorySlot) onSave;

  const _AdminSlotSheet({
    required this.existing,
    required this.allCategories,
    required this.onSave,
  });

  @override
  State<_AdminSlotSheet> createState() => _AdminSlotSheetState();
}

class _AdminSlotSheetState extends State<_AdminSlotSheet> {
  late Set<int> _selectedDays;
  late TimeOfDay _startTime;
  late TimeOfDay _endTime;
  late TextEditingController _labelCtrl;
  late Set<String> _selectedCatIds;
  bool _saving = false;

  static const _sheetDayChoices = <(int, String)>[
    (-1, 'Every Day'),
    (0, 'Mon'),
    (1, 'Tue'),
    (2, 'Wed'),
    (3, 'Thu'),
    (4, 'Fri'),
    (5, 'Sat'),
    (6, 'Sun'),
  ];

  bool _isDayChipSelected(int day) {
    if (day == -1) return _selectedDays.length == 1 && _selectedDays.contains(-1);
    return _selectedDays.contains(day) && !_selectedDays.contains(-1);
  }

  void _toggleDay(int day) {
    setState(() {
      if (day == -1) {
        _selectedDays = {-1};
      } else {
        _selectedDays.remove(-1);
        if (_selectedDays.contains(day)) {
          _selectedDays.remove(day);
        } else {
          _selectedDays.add(day);
        }
      }
    });
  }

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _selectedDays = e != null && e.daysOfWeek.isNotEmpty ? Set<int>.from(e.daysOfWeek) : {-1};
    _startTime = e?.startTime ?? const TimeOfDay(hour: 7, minute: 0);
    _endTime = e?.endTime ?? const TimeOfDay(hour: 10, minute: 0);
    _labelCtrl = TextEditingController(text: e?.label ?? '');
    _selectedCatIds = Set<String>.from(e?.categories.map((c) => c['id'] as String) ?? []);
  }

  @override
  void dispose() {
    _labelCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _startTime : _endTime,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startTime = picked;
      } else {
        _endTime = picked;
      }
    });
  }

  Future<void> _save() async {
    if (_selectedDays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one day.'), backgroundColor: AppColors.error),
      );
      return;
    }
    if (_selectedCatIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select at least one category.'), backgroundColor: AppColors.error),
      );
      return;
    }
    setState(() => _saving = true);
    final selectedCats = widget.allCategories.where((c) => _selectedCatIds.contains(c['id'] as String)).toList();
    final daysOfWeek = List<int>.from(_selectedDays)..sort();
    try {
      await widget.onSave(_AdminCategorySlot(
        id: widget.existing?.id,
        daysOfWeek: daysOfWeek,
        startTime: _startTime,
        endTime: _endTime,
        label: _labelCtrl.text.trim().isEmpty ? null : _labelCtrl.text.trim(),
        categories: selectedCats,
      ));
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save slot.'), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 20),
          Text(widget.existing == null ? 'Add Category Slot' : 'Edit Slot', style: AppTextStyles.headlineSmall),
          const SizedBox(height: 16),
          const Text('Label (optional)', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          TextField(
            controller: _labelCtrl,
            decoration: InputDecoration(
              hintText: 'e.g. Breakfast, Lunch, Snacks',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Days', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _sheetDayChoices.map((choice) {
              final value = choice.$1;
              final selected = _isDayChipSelected(value);
              return GestureDetector(
                onTap: () => _toggleDay(value),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.primary : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: selected ? AppColors.primary : Colors.grey.shade200),
                  ),
                  child: Text(
                    choice.$2,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          const Text('Time Range', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: _timeBtn(_startTime, true)),
            const Padding(padding: EdgeInsets.symmetric(horizontal: 12), child: Text('to')),
            Expanded(child: _timeBtn(_endTime, false)),
          ]),
          const SizedBox(height: 16),
          const Text('Categories', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.allCategories.map((cat) {
              final id = cat['id'] as String;
              final selected = _selectedCatIds.contains(id);
              return GestureDetector(
                onTap: () => setState(() => selected ? _selectedCatIds.remove(id) : _selectedCatIds.add(id)),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected ? AppColors.primary : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: selected ? AppColors.primary : Colors.grey.shade200),
                  ),
                  child: Text(
                    cat['name'] as String? ?? '',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: _saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Save Slot', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _timeBtn(TimeOfDay time, bool isStart) {
    return InkWell(
      onTap: () => _pickTime(isStart),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          border: Border.all(color: Colors.grey.shade200),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.access_time, size: 16, color: Colors.grey.shade600),
            const SizedBox(width: 8),
            Text(time.format(context), style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}
