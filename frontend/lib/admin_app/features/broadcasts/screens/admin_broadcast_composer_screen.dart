import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:bhojan_frontend/core/theme/app_colors.dart';
import 'package:bhojan_frontend/core/theme/app_text_styles.dart';
import 'package:bhojan_frontend/admin_app/features/broadcasts/providers/admin_broadcast_provider.dart';
import 'package:bhojan_frontend/admin_app/features/broadcasts/services/admin_broadcast_service.dart';
import 'package:bhojan_frontend/admin_app/features/orders/providers/admin_orders_provider.dart' hide DateTimeRange;

class AdminBroadcastComposerScreen extends StatefulWidget {
  const AdminBroadcastComposerScreen({super.key});

  @override
  State<AdminBroadcastComposerScreen> createState() => _AdminBroadcastComposerScreenState();
}

class _AdminBroadcastComposerScreenState extends State<AdminBroadcastComposerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  final _deepLinkController = TextEditingController();
  
  final List<String> _selectedChannels = ['PUSH'];
  String _selectedSegment = 'ALL';
  String? _selectedTenantId;
  String? _selectedVendorId;
  String _selectedRole = 'USER';
  bool _isScheduled = false;
  DateTime? _scheduledDate;
  TimeOfDay? _scheduledTime;

  int? _totalTargets;
  double? _estimatedReach;
  bool _isCalculating = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _calculateTargets());
  }

  Future<void> _calculateTargets() async {
    if (!mounted) return;
    setState(() => _isCalculating = true);
    
    try {
      final container = ProviderScope.containerOf(context, listen: false);
      final service = container.read(adminBroadcastServiceProvider);
      
      final data = await service.getTargetCount(
        type: _selectedSegment,
        tenantId: _selectedTenantId,
        vendorId: _selectedVendorId,
        role: _selectedSegment != 'ALL' ? _selectedRole : null,
        channels: _selectedChannels,
      );

      if (mounted) {
        setState(() {
          _totalTargets = data['total_targets'];
          _estimatedReach = (data['estimated_reach_percent'] as num).toDouble();
          _isCalculating = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isCalculating = false);
        debugPrint('Error calculating targets: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 900;

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: const Text('Compose Broadcast', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: isMobile 
        ? SingleChildScrollView(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: _buildComposerForm(),
                ),
                Container(
                  padding: const EdgeInsets.all(24),
                  color: Colors.white,
                  child: _buildPreview(),
                ),
              ],
            ),
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: _buildComposerForm(),
                ),
              ),
              VerticalDivider(width: 1, color: Colors.grey.shade200),
              Expanded(
                flex: 4,
                child: Container(
                  padding: const EdgeInsets.all(24),
                  color: Colors.white,
                  child: _buildPreview(),
                ),
              ),
            ],
          ),
    );
  }

  Widget _buildComposerForm() {
    return Consumer(
      builder: (context, ref, _) {
        final ordersState = ref.watch(adminOrdersProvider);
        
        return Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionTitle('1. Message Content'),
              const SizedBox(height: 16),
              _buildCard(
                child: Column(
                  children: [
                    TextFormField(
                      controller: _titleController,
                      decoration: const InputDecoration(labelText: 'Campaign Title', helperText: 'Max 50 chars'),
                      maxLength: 50,
                      validator: (v) => v!.isEmpty ? 'Title required' : (v.length < 5 ? 'Too short' : null),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _bodyController,
                      decoration: const InputDecoration(labelText: 'Message Body', helperText: 'Max 250 chars'),
                      maxLines: 3,
                      maxLength: 250,
                      validator: (v) => v!.isEmpty ? 'Body required' : (v.length < 10 ? 'Too short' : null),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _deepLinkController,
                      decoration: const InputDecoration(labelText: 'Deep Link / Action URL', hintText: '/promotions/xyz'),
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 32),
              _buildSectionTitle('2. Delivery Channels'),
              const SizedBox(height: 16),
              _buildCard(
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _buildChannelChip('PUSH', Icons.notifications_active),
                    _buildChannelChip('EMAIL', Icons.email),
                    _buildChannelChip('SMS', Icons.sms),
                  ],
                ),
              ),
              
              const SizedBox(height: 32),
              _buildSectionTitle('3. Target Audience'),
              const SizedBox(height: 16),
              _buildCard(
                child: Column(
                  children: [
                    DropdownButtonFormField<String>(
                      value: _selectedSegment,
                      decoration: const InputDecoration(labelText: 'Segment Type'),
                      items: ['ALL', 'SPECIFIC_TENANT', 'SPECIFIC_VENDOR']
                          .map((s) => DropdownMenuItem(value: s, child: Text(s.replaceAll('_', ' '))))
                          .toList(),
                      onChanged: (val) => setState(() {
                        _selectedSegment = val!;
                        _selectedTenantId = null;
                        _selectedVendorId = null;
                        _calculateTargets();
                      }),
                    ),
                    if (_selectedSegment == 'SPECIFIC_TENANT') ...[
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        value: (ordersState.availableTenants.any((t) => t.id == _selectedTenantId)) 
                            ? _selectedTenantId 
                            : null,
                        decoration: const InputDecoration(labelText: 'Select Tenant'),
                        items: ordersState.availableTenants
                            .where((t) => t.id != 'ALL' && t.id.isNotEmpty)
                            .map((t) => DropdownMenuItem(value: t.id, child: Text(t.name)))
                            .toList(),
                        onChanged: (val) => setState(() {
                          _selectedTenantId = val;
                          _calculateTargets();
                        }),
                        validator: (v) => _selectedSegment == 'SPECIFIC_TENANT' && v == null ? 'Selection required' : null,
                      ),
                    ],
                    if (_selectedSegment == 'SPECIFIC_VENDOR') ...[
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        value: (ordersState.availableVendors.any((v) => v.id == _selectedVendorId)) 
                            ? _selectedVendorId 
                            : null,
                        decoration: const InputDecoration(labelText: 'Select Vendor'),
                        items: ordersState.availableVendors
                            .where((v) => v.id != 'ALL' && v.id.isNotEmpty)
                            .map((v) => DropdownMenuItem(value: v.id, child: Text(v.name)))
                            .toList(),
                        onChanged: (val) => setState(() {
                          _selectedVendorId = val;
                          _calculateTargets();
                        }),
                        validator: (v) => _selectedSegment == 'SPECIFIC_VENDOR' && v == null ? 'Selection required' : null,
                      ),
                    ],
                    if (_selectedSegment != 'ALL') ...[
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        value: _selectedRole,
                        decoration: const InputDecoration(labelText: 'Filter by Role'),
                        items: ['USER', 'VENDOR', 'ADMIN']
                            .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                            .toList(),
                        onChanged: (val) => setState(() {
                          _selectedRole = val!;
                          _calculateTargets();
                        }),
                      ),
                    ],
                  ],
                ),
              ),
              
              const SizedBox(height: 32),
              _buildSectionTitle('4. Scheduling'),
              const SizedBox(height: 16),
              _buildCard(
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('Schedule for later', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                      value: _isScheduled,
                      onChanged: (val) => setState(() => _isScheduled = val),
                    ),
                    if (_isScheduled) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          SizedBox(
                            width: 150,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final d = await showDatePicker(
                                  context: context, 
                                  initialDate: DateTime.now(),
                                  firstDate: DateTime.now(), 
                                  lastDate: DateTime.now().add(const Duration(days: 30)),
                                );
                                if (d != null) setState(() => _scheduledDate = d);
                              },
                              icon: const Icon(Icons.calendar_today, size: 16),
                              label: Text(_scheduledDate == null ? 'Select Date' : DateFormat('MMM dd').format(_scheduledDate!)),
                            ),
                          ),
                          SizedBox(
                            width: 150,
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final t = await showTimePicker(context: context, initialTime: TimeOfDay.now());
                                if (t != null) setState(() => _scheduledTime = t);
                              },
                              icon: const Icon(Icons.access_time, size: 16),
                              label: Text(_scheduledTime == null ? 'Select Time' : _scheduledTime!.format(context)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              
              const SizedBox(height: 48),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: () => _submit(ref),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Queue Broadcast', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                ),
              ),
            ],
          ),
        );
      }
    );
  }

  Widget _buildPreview() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('LIVE PREVIEW', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.blueGrey, letterSpacing: 1.5)),
        const SizedBox(height: 24),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.notifications_active, size: 16, color: Colors.orange),
                  const SizedBox(width: 8),
                  Text('App Notification', style: TextStyle(fontSize: 10, color: Colors.grey.shade600, fontWeight: FontWeight.bold)),
                  const Spacer(),
                  const Text('now', style: TextStyle(fontSize: 10, color: Colors.grey)),
                ],
              ),
              const SizedBox(height: 12),
              Text(_titleController.text.isEmpty ? 'Campaign Title' : _titleController.text, 
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 4),
              Text(_bodyController.text.isEmpty ? 'Your message will appear here when you start typing...' : _bodyController.text, 
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
            ],
          ),
        ),
        const SizedBox(height: 24),
        _buildPreviewStat('Total Targets', _isCalculating ? 'Calculating...' : (_totalTargets?.toString() ?? '0')),
        _buildPreviewStat('Estimated Reach', _isCalculating ? '...' : '${_estimatedReach ?? 0}%'),
        _buildPreviewStat('Schedule', _isScheduled ? 'Future' : 'Immediate'),
      ],
    );
  }

  Widget _buildPreviewStat(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
          Text(value, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  void _submit(WidgetRef ref) {
    if (_formKey.currentState!.validate()) {
      if (_selectedChannels.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Select at least one channel')));
        return;
      }

      DateTime? scheduleAt;
      if (_isScheduled && _scheduledDate != null && _scheduledTime != null) {
        scheduleAt = DateTime(
          _scheduledDate!.year,
          _scheduledDate!.month,
          _scheduledDate!.day,
          _scheduledTime!.hour,
          _scheduledTime!.minute,
        );
      }
      
      ref.read(adminBroadcastProvider.notifier).createBroadcast({
        'title': _titleController.text,
        'body': _bodyController.text,
        'channels': _selectedChannels,
        'segmentType': _selectedSegment,
        'tenantId': _selectedTenantId,
        'vendorId': _selectedVendorId,
        'role': _selectedSegment != 'ALL' ? _selectedRole : null,
        'deepLink': _deepLinkController.text,
        'scheduleAt': scheduleAt,
      }).then((_) {
        if (mounted) {
          context.pop();
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Broadcast successfully queued'), backgroundColor: Colors.green));
        }
      }).catchError((e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
        }
      });
    }
  }

  Widget _buildChannelChip(String label, IconData icon) {
    final isSelected = _selectedChannels.contains(label);
    return FilterChip(
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: isSelected ? Colors.white : Colors.black54),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 11)),
        ],
      ),
      selected: isSelected,
      onSelected: (val) {
        setState(() {
          if (val) _selectedChannels.add(label);
          else _selectedChannels.remove(label);
        });
      },
      selectedColor: AppColors.primary,
      checkmarkColor: Colors.white,
      labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.black87),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.blueGrey));
  }

  Widget _buildCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)],
      ),
      child: child,
    );
  }
}
