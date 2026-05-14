import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/admin_discovery_provider.dart';
import '../services/admin_discovery_service_interface.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../models/admin_discovery_models.dart';

class AdminDiscoveryConfigScreen extends ConsumerStatefulWidget {
  final String tenantId;
  final String tenantName;
  const AdminDiscoveryConfigScreen({super.key, required this.tenantId, required this.tenantName});
  
  @override
  ConsumerState<AdminDiscoveryConfigScreen> createState() => _CfgState();
}

class _CfgState extends ConsumerState<AdminDiscoveryConfigScreen> {
  late final AdminDiscoveryServiceInterface _svc;
  bool _loading = true, _saving = false, _enabled = true;
  String _subsidyType = 'FLAT';
  final _amountController = TextEditingController();
  List<OrderingWindow> _windows = [];
  final Set<String> _meals = {};
  static const _allMeals = ['BREAKFAST', 'LUNCH', 'DINNER'];

  @override
  void initState() {
    super.initState();
    _svc = ref.read(adminDiscoveryServiceProvider);
    _load();
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final cfg = await _svc.getDiscoveryConfig(widget.tenantId);
      _enabled = cfg.discoveryEnabled;
      _subsidyType = cfg.subsidyType;
      _amountController.text = cfg.subsidyPerMeal.toString();
      _windows = List.from(cfg.orderingWindows);
      _meals.clear();
      _meals.addAll(cfg.allowedMealTypes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load: $e'), backgroundColor: AppColors.error),
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    final amountText = _amountController.text.trim();
    if (amountText.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter subsidy amount')));
      return;
    }

    final amount = int.tryParse(amountText) ?? 0;
    if (_subsidyType == 'PERCENTAGE' && (amount < 0 || amount > 100)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Percentage must be 0-100')));
      return;
    }

    setState(() => _saving = true);
    try {
      await _svc.updateDiscoveryConfig(
        widget.tenantId,
        DiscoveryConfig(
          discoveryEnabled: _enabled,
          subsidyPerMeal: amount,
          subsidyType: _subsidyType,
          orderingWindows: _windows,
          allowedMealTypes: _meals.toList(),
        ),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Settings saved successfully'), backgroundColor: AppColors.success),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e'), backgroundColor: AppColors.error),
        );
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    
    return Scaffold(
      backgroundColor: AppColors.neutral,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionHeader('System Access', Icons.settings_power),
            _card([
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tenant Discovery Enabled', style: TextStyle(fontWeight: FontWeight.bold)),
                subtitle: const Text('Kill switch for the entire discovery module for this company'),
                value: _enabled,
                activeColor: AppColors.primary,
                onChanged: (v) => setState(() => _enabled = v),
              ),
            ]),
            const SizedBox(height: 24),

            _sectionHeader('Subsidy Settings', Icons.account_balance_wallet),
            _card([
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _amountController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Amount',
                        prefixText: _subsidyType == 'FLAT' ? '₹ ' : null,
                        suffixText: _subsidyType == 'PERCENTAGE' ? '%' : null,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              const Text('Calculation Type', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(
                children: [
                  _radio('FLAT', 'Flat Amount (₹)'),
                  const SizedBox(width: 20),
                  _radio('PERCENTAGE', 'Percentage (%)'),
                ],
              ),
            ]),
            const SizedBox(height: 24),

            _sectionHeader('Ordering Time Windows', Icons.access_time_filled),
            _card([
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Active Slots', style: TextStyle(fontWeight: FontWeight.bold)),
                  TextButton.icon(
                    onPressed: _showAddWindow,
                    icon: const Icon(Icons.add),
                    label: const Text('Add Slot'),
                  ),
                ],
              ),
              const Divider(),
              if (_windows.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Text('No windows defined. Users won\'t be able to order.', 
                      style: TextStyle(color: Colors.grey.shade500, fontSize: 13, fontStyle: FontStyle.italic)),
                  ),
                )
              else
                ..._windows.asMap().entries.map((e) => _windowRow(e.key, e.value)),
            ]),
            const SizedBox(height: 24),

            _sectionHeader('Allowed Meal Types', Icons.restaurant),
            _card([
              const Text('Toggle meals allowed for discovery:', style: TextStyle(fontSize: 13, color: Colors.grey)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 12,
                children: _allMeals.map((m) => FilterChip(
                  label: Text(m),
                  selected: _meals.contains(m),
                  onSelected: (v) => setState(() => v ? _meals.add(m) : _meals.remove(m)),
                  selectedColor: AppColors.primary.withValues(alpha: 0.15),
                  checkmarkColor: AppColors.primary,
                  labelStyle: TextStyle(
                    color: _meals.contains(m) ? AppColors.primary : Colors.black87,
                    fontWeight: _meals.contains(m) ? FontWeight.bold : FontWeight.normal,
                  ),
                )).toList(),
              ),
            ]),
            const SizedBox(height: 32),

            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: _saving
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Update Configuration', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, IconData icon) => Padding(
    padding: const EdgeInsets.only(left: 4, bottom: 12),
    child: Row(
      children: [
        Icon(icon, size: 18, color: AppColors.tertiary),
        const SizedBox(width: 8),
        Text(title.toUpperCase(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1, color: AppColors.tertiary)),
      ],
    ),
  );

  Widget _windowRow(int idx, OrderingWindow w) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: ListTile(
        visualDensity: VisualDensity.compact,
        leading: CircleAvatar(
          radius: 14,
          backgroundColor: AppColors.primary.withValues(alpha: 0.1),
          child: Text(w.mealType[0], style: const TextStyle(fontSize: 10, color: AppColors.primary, fontWeight: FontWeight.bold)),
        ),
        title: Text(w.mealType, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        subtitle: Text('${w.fromTime} — ${w.toTime}', style: const TextStyle(fontSize: 13)),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline, size: 20, color: Colors.redAccent),
          onPressed: () => setState(() => _windows.removeAt(idx)),
        ),
      ),
    ),
  );

  Future<void> _showAddWindow() async {
    String meal = 'LUNCH';
    TimeOfDay from = const TimeOfDay(hour: 11, minute: 0);
    TimeOfDay to = const TimeOfDay(hour: 14, minute: 0);

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocalState) => AlertDialog(
          title: const Text('Define Window'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: meal,
                items: _allMeals.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                onChanged: (v) => setLocalState(() => meal = v!),
                decoration: const InputDecoration(labelText: 'Meal Slot'),
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Start Time'),
                subtitle: Text(from.format(context)),
                trailing: const Icon(Icons.access_time),
                onTap: () async {
                  final t = await showTimePicker(context: context, initialTime: from);
                  if (t != null) setLocalState(() => from = t);
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('End Time'),
                subtitle: Text(to.format(context)),
                trailing: const Icon(Icons.access_time),
                onTap: () async {
                  final t = await showTimePicker(context: context, initialTime: to);
                  if (t != null) setLocalState(() => to = t);
                },
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ElevatedButton(
              onPressed: () {
                final startStr = '${from.hour.toString().padLeft(2, '0')}:${from.minute.toString().padLeft(2, '0')}';
                final endStr = '${to.hour.toString().padLeft(2, '0')}:${to.minute.toString().padLeft(2, '0')}';
                setState(() => _windows.add(OrderingWindow(
                      mealType: meal,
                      fromTime: startStr,
                      toTime: endStr,
                    )));
                Navigator.pop(ctx);
              },
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _radio(String val, String label) => InkWell(
    onTap: () => setState(() => _subsidyType = val),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Radio<String>(
          value: val,
          groupValue: _subsidyType,
          activeColor: AppColors.primary,
          onChanged: (v) => setState(() => _subsidyType = v!),
        ),
        Text(label, style: const TextStyle(fontSize: 13)),
      ],
    ),
  );

  Widget _card(List<Widget> children) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: [
        BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10, offset: const Offset(0, 4)),
      ],
    ),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
  );
}





