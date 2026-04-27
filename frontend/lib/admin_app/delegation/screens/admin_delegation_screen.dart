import 'package:flutter/material.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/interceptors/auth_interceptor.dart';
import '../../../../core/api/interceptors/error_interceptor.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../delegation/services/admin_delegation_service.dart';
import '../../employees/services/admin_employee_service.dart';

class AdminDelegationScreen extends StatefulWidget {
  const AdminDelegationScreen({super.key});

  @override
  State<AdminDelegationScreen> createState() => _AdminDelegationScreenState();
}

class _AdminDelegationScreenState extends State<AdminDelegationScreen> {
  final _searchController = TextEditingController();
  final _reasonController = TextEditingController();
  final _dateController = TextEditingController();

  late final AdminDelegationService _delegationService;
  late final AdminEmployeeService _employeeService;

  AdminEmployee? _selectedUser;
  List<AdminEmployee> _searchResults = const [];
  List<AdminDelegation> _delegations = const [];
  bool _loading = false;
  bool _searching = false;
  DateTime? _expiresAt;
  String _selectedModule = 'AUTH';

  final List<String> _modules = const ['AUTH', 'ORDER', 'LOGS', 'VENDOR', 'CONFIG'];

  @override
  void initState() {
    super.initState();
    final storage = StorageService.instance;
    final api = ApiClient();
    api.dio.interceptors.add(AuthInterceptor(storage, api.dio));
    api.dio.interceptors.add(ErrorInterceptor());
    _delegationService = AdminDelegationService(api);
    _employeeService = AdminEmployeeService(api);

    _expiresAt = DateTime.now().add(const Duration(days: 7));
    _dateController.text = _formatDateTime(_expiresAt!);
    _loadDelegations();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _reasonController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  String _formatDateTime(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d $h:$min';
  }

  Future<void> _loadDelegations() async {
    setState(() => _loading = true);
    try {
      final rows = await _delegationService.listDelegations(isActive: true);
      if (!mounted) return;
      setState(() {
        _delegations = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load delegations: $e')),
      );
    }
  }

  Future<void> _searchUsers(String q) async {
    final query = q.trim();
    if (query.isEmpty) {
      setState(() => _searchResults = const []);
      return;
    }
    setState(() => _searching = true);
    try {
      final users = await _employeeService.listEmployees(search: query);
      if (!mounted) return;
      setState(() {
        _searchResults = users;
        _searching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _searching = false);
    }
  }

  Future<void> _pickExpiryDateTime() async {
    final now = DateTime.now();
    final base = _expiresAt ?? now.add(const Duration(days: 1));
    final date = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (time == null || !mounted) return;
    final dt = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    setState(() {
      _expiresAt = dt;
      _dateController.text = _formatDateTime(dt);
    });
  }

  Future<void> _grantAccess() async {
    if (_selectedUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a user first.')),
      );
      return;
    }
    if (_expiresAt == null || _expiresAt!.isBefore(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please choose a future expiry date/time.')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      await _delegationService.createDelegation(
        delegateeId: _selectedUser!.id,
        module: _selectedModule,
        expiresAt: _expiresAt!,
        reason: _reasonController.text.trim().isEmpty ? null : _reasonController.text.trim(),
      );
      if (!mounted) return;
      _reasonController.clear();
      _searchController.clear();
      setState(() {
        _selectedUser = null;
        _searchResults = const [];
      });
      await _loadDelegations();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Delegation created successfully.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to create delegation: $e')),
      );
    }
  }

  Future<void> _revokeDelegation(String id) async {
    setState(() => _loading = true);
    try {
      await _delegationService.revokeDelegation(id);
      await _loadDelegations();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Delegation revoked.')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to revoke delegation: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.tertiary,
        title: Text('Delegate Access', style: AppTextStyles.headlineSmall.copyWith(color: Colors.white)),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Select Admin User
            Text('1. Select Admin User', style: AppTextStyles.headlineMedium),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextFormField(
                    controller: _searchController,
                    onChanged: _searchUsers,
                    decoration: InputDecoration(
                      hintText: 'Search users...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    ),
                  ),
                  if (_searching)
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: LinearProgressIndicator(),
                    ),
                  if (_searchResults.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 180),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: _searchResults.length,
                        itemBuilder: (_, idx) {
                          final user = _searchResults[idx];
                          return ListTile(
                            dense: true,
                            leading: const Icon(Icons.person_outline),
                            title: Text(user.fullName),
                            subtitle: Text('${user.email} • ${user.employeeId}'),
                            onTap: () {
                              setState(() {
                                _selectedUser = user;
                                _searchResults = const [];
                                _searchController.text = user.fullName;
                              });
                            },
                          );
                        },
                      ),
                    ),
                  ],
                  if (_selectedUser != null) ...[
                    const SizedBox(height: 16),
                    InputChip(
                      avatar: const CircleAvatar(child: Icon(Icons.person, size: 14)),
                      label: Text('${_selectedUser!.fullName} (${_selectedUser!.employeeId})'),
                      labelStyle: const TextStyle(color: AppColors.textPrimary),
                      backgroundColor: AppColors.primary,
                      deleteIconColor: AppColors.textPrimary,
                      onDeleted: () => setState(() {
                        _selectedUser = null;
                        _searchController.clear();
                      }),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 32),

            // 2. Select Modules
            Text('2. Select Modules', style: AppTextStyles.headlineMedium),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: DropdownButtonFormField<String>(
                initialValue: _selectedModule,
                items: _modules
                    .map(
                      (m) => DropdownMenuItem<String>(
                        value: m,
                        child: Text(m, style: AppTextStyles.bodyLarge),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _selectedModule = v);
                },
                decoration: const InputDecoration(
                  labelText: 'Module',
                  border: InputBorder.none,
                ),
              ),
            ),
            const SizedBox(height: 32),

            // 3. Set Expiry
            Text('3. Set Expiry', style: AppTextStyles.headlineMedium),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _dateController,
                      readOnly: true,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                      ),
                      style: AppTextStyles.bodyLarge,
                      onTap: _pickExpiryDateTime,
                    ),
                  ),
                  IconButton(
                    onPressed: _pickExpiryDateTime,
                    icon: const Icon(Icons.calendar_today, color: Colors.grey),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _reasonController,
              minLines: 2,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Reason (optional)',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 32),

            // Grant Access Button
            ElevatedButton(
              onPressed: _loading ? null : _grantAccess,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: const Text('Grant Access', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 48),

            // Active Delegations
            Text('ACTIVE DELEGATIONS', style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade600, letterSpacing: 1)),
            const SizedBox(height: 16),
            if (_loading) const Center(child: CircularProgressIndicator()),
            if (!_loading && _delegations.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: const Text('No active delegations found.'),
              ),
            if (!_loading)
              ..._delegations.map((d) {
                final name = (d.delegatee['name'] ?? 'Unknown').toString();
                final email = (d.delegatee['email'] ?? '').toString();
                final expiresText = d.expiresAt != null ? _formatDateTime(d.expiresAt!) : 'N/A';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _buildDelegationCard(
                    id: d.id,
                    name: name,
                    module: d.module,
                    email: email,
                    expiry: expiresText,
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildDelegationCard({
    required String id,
    required String name,
    required String module,
    required String email,
    required String expiry,
  }) {
    final initials = name
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p[0].toUpperCase())
        .join();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: Colors.teal.shade100,
            child: Text(initials, style: TextStyle(color: Colors.teal.shade900)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('$module • Expires: $expiry', style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade600)),
                if (email.isNotEmpty)
                  Text(email, style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade600)),
              ],
            ),
          ),
          TextButton(
            onPressed: _loading ? null : () => _revokeDelegation(id),
            child: const Text('Revoke', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}
