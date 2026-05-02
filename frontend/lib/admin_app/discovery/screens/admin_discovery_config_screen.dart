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

class _CfgState extends ConsumerState<AdminDiscoveryConfigScreen> with AutomaticKeepAliveClientMixin {
  late final AdminDiscoveryServiceInterface _svc;
  bool _loading = true, _saving = false, _enabled = true;
  String _subsidyType = 'FLAT';
  int _subsidyAmount = 0;
  List<OrderingWindow> _windows = [];
  final Set<String> _meals = {};
  static const _allMeals = ['BREAKFAST', 'LUNCH', 'DINNER'];
  final _amountController = TextEditingController();

  @override
  bool get wantKeepAlive => true;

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
    setState(() => _loading = true);
    try {
      final cfg = await _svc.getDiscoveryConfig(widget.tenantId);
      _enabled = cfg.discoveryEnabled;
      _subsidyType = cfg.subsidyType;
      _subsidyAmount = cfg.subsidyPerMeal;
      _amountController.text = _subsidyAmount.toString();
      _windows = List.from(cfg.orderingWindows);
      _meals.clear();
      _meals.addAll(cfg.allowedMealTypes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: AppColors.error),
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final amount = int.tryParse(_amountController.text) ?? 0;
      await _svc.updateDiscoveryConfig(
          widget.tenantId,
          DiscoveryConfig(
            discoveryEnabled: _enabled,
            subsidyPerMeal: amount,
            subsidyType: _subsidyType,
            orderingWindows: _windows,
            allowedMealTypes: _meals.toList(),
          ));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Saved'), backgroundColor: AppColors.success));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e'), backgroundColor: AppColors.error));
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    return SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _card([
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Discovery Enabled', style: AppTextStyles.labelLarge),
              Switch(
                  value: _enabled,
                  activeColor: AppColors.primary,
                  onChanged: (v) => setState(() => _enabled = v)),
            ]),
            Text('Master on/off for discovery',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
          ]),
          const SizedBox(height: 16),
          _card([
            Text('Subsidy Configuration', style: AppTextStyles.labelLarge),
            const SizedBox(height: 16),
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Subsidy Amount',
                prefixText: '₹ ',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 16),
            Text('Subsidy Type', style: AppTextStyles.labelMedium),
            const SizedBox(height: 8),
            Row(children: [
              _radio('FLAT', 'Flat (₹)'),
              const SizedBox(width: 16),
              _radio('PERCENTAGE', 'Percentage (%)')
            ]),
          ]),
          const SizedBox(height: 16),
          _card([
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Ordering Windows', style: AppTextStyles.labelLarge),
              TextButton.icon(
                  onPressed: _showAddWindow,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add')),
            ]),
            const SizedBox(height: 8),
            ..._windows.asMap().entries.map((e) => _windowRow(e.key, e.value)),
            if (_windows.isEmpty)
              Text('No windows configured',
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
          ]),
          const SizedBox(height: 16),
          _card([
            Text('Allowed Meal Types', style: AppTextStyles.labelLarge),
            const SizedBox(height: 12),
            Wrap(
                spacing: 8,
                children: _allMeals
                    .map((m) => FilterChip(
                        label: Text(m),
                        selected: _meals.contains(m),
                        selectedColor: AppColors.primary.withValues(alpha: 0.2),
                        checkmarkColor: AppColors.primary,
                        onSelected: (v) => setState(() {
                              if (v)
                                _meals.add(m);
                              else
                                _meals.remove(m);
                            })))
                    .toList()),
          ]),
          const SizedBox(height: 24),
          SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Save Settings',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              )),
        ]));
  }

  Future<void> _showAddWindow() async {
    String meal = 'LUNCH';
    TimeOfDay from = const TimeOfDay(hour: 11, minute: 0);
    TimeOfDay to = const TimeOfDay(hour: 14, minute: 0);

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocalState) => AlertDialog(
          title: const Text('Add Ordering Window'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: meal,
                items: _allMeals.map((m) => DropdownMenuItem(value: m, child: Text(m))).toList(),
                onChanged: (v) => setLocalState(() => meal = v!),
                decoration: const InputDecoration(labelText: 'Meal Type'),
              ),
              const SizedBox(height: 16),
              ListTile(
                title: const Text('From Time'),
                subtitle: Text(from.format(context)),
                trailing: const Icon(Icons.access_time),
                onTap: () async {
                  final t = await showTimePicker(context: context, initialTime: from);
                  if (t != null) setLocalState(() => from = t);
                },
              ),
              ListTile(
                title: const Text('To Time'),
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
                setState(() => _windows.add(OrderingWindow(
                      mealType: meal,
                      fromTime: from.format(context),
                      toTime: to.format(context),
                    )));
                Navigator.pop(ctx);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _radio(String val, String label) => InkWell(
      onTap: () => setState(() => _subsidyType = val),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Radio<String>(
            value: val,
            groupValue: _subsidyType,
            activeColor: AppColors.primary,
            onChanged: (v) => setState(() => _subsidyType = v!)),
        Text(label)
      ]));

  Widget _windowRow(int idx, OrderingWindow w) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.grey.shade200)),
        child: Row(children: [
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8)),
              child: Text(w.mealType,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary))),
          const SizedBox(width: 12),
          Text('${w.fromTime} — ${w.toTime}', style: const TextStyle(fontSize: 13)),
          const Spacer(),
          IconButton(
              icon: Icon(Icons.close, size: 18, color: Colors.red.shade400),
              onPressed: () => setState(() => _windows.removeAt(idx)),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints()),
        ]),
      );

  Widget _card(List<Widget> children) => Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 4))
          ]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children));
}
