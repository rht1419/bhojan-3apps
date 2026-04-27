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
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final res = await _service.getLogs(limit: 50);
      setState(() {
        _logs = res.logs;
      });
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
              if (mounted) {
                setState(() => _message = 'Export ready. Download opened.');
              }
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.tertiary,
        title: Text('Audit Logs', style: AppTextStyles.headlineSmall.copyWith(color: Colors.white)),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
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
            if (_message != null) ...[
              const SizedBox(height: 10),
              Text(_message!, style: const TextStyle(fontSize: 12)),
            ],
            const SizedBox(height: 10),
            if (_loading) const LinearProgressIndicator(),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.builder(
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
}
