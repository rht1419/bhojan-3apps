import 'dart:async';

import 'package:flutter/material.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/interceptors/auth_interceptor.dart';
import '../../../../core/api/interceptors/error_interceptor.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../../core/utils/web_file_tools.dart';
import '../services/admin_audit_service.dart';

const _auditActions = [
  'USER_REGISTER', 'GUEST_REGISTER', 'VENDOR_REGISTER', 'PROFILE_UPGRADED',
  'USER_LOGIN', 'GUEST_LOGIN', 'VENDOR_LOGIN', 'VENDOR_ACTIVATED', 'ADMIN_LOGIN',
  'USER_LOGOUT', 'VENDOR_LOGOUT', 'ADMIN_LOGOUT', 'SSO_LOGIN',
  'OTP_REQUESTED', 'OTP_VERIFIED', 'OTP_FAILED', 'EMAIL_VERIFIED',
  'TOKEN_REFRESH', 'SESSION_REVOKED', 'ALL_SESSIONS_REVOKED', 'AUTH_LOGIN_FAILED',
  'PASSWORD_RESET_REQUESTED', 'PASSWORD_RESET', 'PROFILE_UPDATED',
  'EMAIL_CHANGED', 'PHONE_CHANGED', 'CONTACT_CHANGED',
  'ACCOUNT_DELETED', 'ACCOUNT_ANONYMIZED', 'OFFBOARDING_DEACTIVATION',
  'EMPLOYEE_OFFBOARDED', 'VENDOR_SUSPENDED', 'VENDOR_REACTIVATED',
  'BULK_EMPLOYEE_UPLOAD', 'DELEGATE_GRANTED', 'DELEGATE_REVOKED',
];

const _auditModules = ['AUTH', 'VENDOR', 'DELEGATION', 'EMPLOYEE', 'SESSION', 'PROFILE', 'ACCOUNT'];

class AdminAuditLogsScreen extends StatefulWidget {
  const AdminAuditLogsScreen({super.key});

  @override
  State<AdminAuditLogsScreen> createState() => _AdminAuditLogsScreenState();
}

class _AdminAuditLogsScreenState extends State<AdminAuditLogsScreen> {
  late final AdminAuditService _service;
  List<AuditLog> _logs = [];
  bool _loading = true;
  String? _message;
  Timer? _exportPoller;

  // Filters
  String? _filterAction;
  String? _filterModule;
  DateTime? _filterFromDate;
  DateTime? _filterToDate;
  bool _showFilters = false;

  @override
  void initState() {
    super.initState();
    final storage = StorageService.instance;
    final api = ApiClient();
    api.dio.interceptors.add(AuthInterceptor(storage, api.dio));
    api.dio.interceptors.add(ErrorInterceptor());
    _service = AdminAuditService(api);
    _loadLogs();
  }

  @override
  void dispose() {
    _exportPoller?.cancel();
    super.dispose();
  }

  Future<void> _loadLogs() async {
    setState(() { _loading = true; _message = null; });
    try {
      final res = await _service.getLogs(
        limit: 50,
        action: _filterAction,
        module: _filterModule,
        fromDate: _filterFromDate?.toIso8601String(),
        toDate: _filterToDate?.toIso8601String(),
      );
      setState(() => _logs = res.logs);
    } catch (e) {
      setState(() => _message = 'Failed to load logs: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _exportCsv() async {
    setState(() => _message = 'Requesting export...');
    try {
      final jobId = await _service.requestExport();
      setState(() => _message = 'Export requested. Job: $jobId');

      _exportPoller?.cancel();
      _exportPoller = Timer.periodic(const Duration(seconds: 2), (timer) async {
        try {
          final result = await _service.pollExport(jobId);
          final status = result['status']?.toString();
          if (status == 'COMPLETED') {
            timer.cancel();
            final url = result['download_url']?.toString();
            if (url != null && url.isNotEmpty) {
              openInBrowser(url);
              if (mounted) setState(() => _message = 'Export ready. Download opened.');
            }
          } else if (status == 'FAILED') {
            timer.cancel();
            if (mounted) setState(() => _message = result['message']?.toString() ?? 'Export failed.');
          } else {
            if (mounted) setState(() => _message = 'Export status: $status');
          }
        } catch (e) {
          timer.cancel();
          if (mounted) setState(() => _message = 'Export polling failed: $e');
        }
      });
    } catch (e) {
      setState(() => _message = 'Export failed to start: $e');
    }
  }

  Future<void> _pickDate(bool isFrom) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: (isFrom ? _filterFromDate : _filterToDate) ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        if (isFrom) _filterFromDate = picked;
        else _filterToDate = picked;
      });
    }
  }

  void _clearFilters() {
    setState(() {
      _filterAction = null;
      _filterModule = null;
      _filterFromDate = null;
      _filterToDate = null;
    });
    _loadLogs();
  }

  bool get _hasActiveFilters =>
      _filterAction != null || _filterModule != null || _filterFromDate != null || _filterToDate != null;

  String _formatDate(DateTime? d) => d == null ? 'Any' : '${d.day}/${d.month}/${d.year}';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.tertiary,
        title: Text('Audit Logs', style: AppTextStyles.headlineSmall.copyWith(color: Colors.white)),
        actions: [
          IconButton(
            icon: Icon(Icons.filter_list, color: _hasActiveFilters ? Colors.yellow : Colors.white),
            tooltip: 'Filters',
            onPressed: () => setState(() => _showFilters = !_showFilters),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Action row
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _loading ? null : _loadLogs,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _loading ? null : _exportCsv,
                    icon: const Icon(Icons.download, size: 16, color: AppColors.primary),
                    label: const Text('Export CSV', style: TextStyle(color: AppColors.primary)),
                  ),
                ),
              ],
            ),

            // Filter panel
            if (_showFilters) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Filters', style: AppTextStyles.labelLarge),
                        if (_hasActiveFilters)
                          TextButton(
                            onPressed: _clearFilters,
                            child: const Text('Clear all', style: TextStyle(color: AppColors.error)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Action dropdown
                    DropdownButtonFormField<String>(
                      value: _filterAction,
                      decoration: _dropDecoration('Action'),
                      isExpanded: true,
                      items: [
                        const DropdownMenuItem(value: null, child: Text('Any action')),
                        ..._auditActions.map((a) => DropdownMenuItem(value: a, child: Text(a, style: const TextStyle(fontSize: 13)))),
                      ],
                      onChanged: (v) => setState(() => _filterAction = v),
                    ),
                    const SizedBox(height: 10),
                    // Module dropdown
                    DropdownButtonFormField<String>(
                      value: _filterModule,
                      decoration: _dropDecoration('Module'),
                      items: [
                        const DropdownMenuItem(value: null, child: Text('Any module')),
                        ..._auditModules.map((m) => DropdownMenuItem(value: m, child: Text(m))),
                      ],
                      onChanged: (v) => setState(() => _filterModule = v),
                    ),
                    const SizedBox(height: 10),
                    // Date range
                    Row(
                      children: [
                        Expanded(
                          child: _dateTile('From', _filterFromDate, () => _pickDate(true)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _dateTile('To', _filterToDate, () => _pickDate(false)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _loadLogs,
                        style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
                        child: const Text('Apply Filters'),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (_message != null) ...[
              const SizedBox(height: 10),
              Text(_message!, style: const TextStyle(fontSize: 12)),
            ],
            const SizedBox(height: 10),
            if (_loading) const LinearProgressIndicator(),
            const SizedBox(height: 10),
            Expanded(
              child: _logs.isEmpty && !_loading
                  ? Center(child: Text(_hasActiveFilters ? 'No logs match your filters.' : 'No logs found.', style: const TextStyle(color: Colors.grey)))
                  : ListView.builder(
                      itemCount: _logs.length,
                      itemBuilder: (context, index) {
                        final log = _logs[index];
                        return Card(
                          child: ListTile(
                            title: Text('${log.action} • ${log.module}'),
                            subtitle: Text(
                              'user=${log.userId ?? '-'} ip=${log.ipAddress ?? '-'} '
                              'at ${log.createdAt.toLocal()}',
                            ),
                            trailing: Text(log.id.substring(0, 8)),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _dropDecoration(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.grey.shade50,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: Colors.grey.shade200)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: Colors.grey.shade200)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      );

  Widget _dateTile(String label, DateTime? date, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade200),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today, size: 14, color: AppColors.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                '$label: ${_formatDate(date)}',
                style: TextStyle(fontSize: 13, color: date == null ? Colors.grey : AppColors.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
