import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import '../../../../core/api/api_client.dart';
import '../../../../core/api/interceptors/auth_interceptor.dart';
import '../../../../core/api/interceptors/error_interceptor.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/utils/storage_service.dart';
import '../../../../core/utils/web_file_tools.dart';
import '../services/admin_employee_service.dart';

class AdminBulkUploadScreen extends StatefulWidget {
  const AdminBulkUploadScreen({super.key});

  @override
  State<AdminBulkUploadScreen> createState() => _AdminBulkUploadScreenState();
}

class _AdminBulkUploadScreenState extends State<AdminBulkUploadScreen> {
  late final AdminEmployeeService _service;

  List<AdminTenant> _tenants = [];
  String? _selectedTenantId;
  PickedWebFile? _selectedFile;
  BulkUploadStatus? _status;
  String? _uploadId;
  String? _message;
  bool _loading = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    final storage = StorageService.instance;
    final api = ApiClient();
    api.dio.interceptors.add(AuthInterceptor(storage, api.dio));
    api.dio.interceptors.add(ErrorInterceptor());
    _service = AdminEmployeeService(api);
    unawaited(_loadTenants());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _downloadTemplate() async {
    const template = 'employee_id,email,full_name,department\n'
        'INF-EMP-100,emp100@infosys.com,Sample Employee,Engineering\n';
    downloadTextFile('employee_bulk_template.csv', template);
    if (mounted) {
      setState(() => _message = 'Template downloaded.');
    }
  }

  Future<void> _loadTenants() async {
    try {
      final tenants = await _service.getTenants();
      if (!mounted) return;
      setState(() {
        _tenants = tenants;
        if (_selectedTenantId == null && tenants.isNotEmpty) {
          _selectedTenantId = tenants.first.id;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _message = 'Failed to load tenants: $e');
    }
  }

  Future<void> _pickFile() async {
    final file = await pickCsvFile();
    if (!mounted) return;
    setState(() {
      _selectedFile = file;
      _message = file == null ? 'No file selected.' : 'Selected ${file.name}';
    });
  }

  Future<void> _upload() async {
    if (_selectedFile == null) {
      setState(() => _message = 'Pick a CSV file first.');
      return;
    }
    if (_selectedTenantId == null || _selectedTenantId!.isEmpty) {
      setState(() => _message = 'Please select a tenant before uploading.');
      return;
    }

    setState(() {
      _loading = true;
      _message = null;
      _status = null;
    });

    try {
      final accepted = await _service.bulkUpload(
        fileBytes: _selectedFile!.bytes,
        fileName: _selectedFile!.name,
        tenantId: _selectedTenantId,
      );

      _uploadId = accepted.uploadId;
      _status = accepted;
      _message = accepted.status == 'PENDING'
          ? 'Upload accepted. Polling job status...'
          : accepted.status;

      _startPolling();
    } catch (e) {
      _message = 'Upload failed: $e';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    if (_uploadId == null) return;

    _pollTimer = Timer.periodic(const Duration(seconds: 2), (timer) async {
      try {
        final latest = await _service.getBulkUploadStatus(_uploadId!);
        if (!mounted) return;
        setState(() => _status = latest);

        if (latest.status == 'COMPLETED' || latest.status == 'FAILED') {
          timer.cancel();
          setState(() {
            _message = 'Job ${latest.status}. Success: ${latest.successCount}, '
                'Failed: ${latest.failedCount}';
          });
        }
      } catch (e) {
        timer.cancel();
        if (mounted) {
          setState(() => _message = 'Polling failed: $e');
        }
      }
    });
  }

  void _downloadFailedRows() {
    final status = _status;
    if (status == null || status.errorDetails.isEmpty) {
      setState(() => _message = 'No failed rows available.');
      return;
    }

    final rows = <String>['row,employee_id,error'];
    for (final item in status.errorDetails) {
      final row = item['row']?.toString() ?? '';
      final employeeId = item['employee_id']?.toString() ?? '';
      final error = (item['error']?.toString() ?? '').replaceAll(',', ';');
      rows.add('$row,$employeeId,$error');
    }

    downloadTextFile('bulk_upload_failed_rows.csv', rows.join('\n'));
    setState(() => _message = 'Failed rows CSV downloaded.');
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final isDone = status?.status == 'COMPLETED' || status?.status == 'FAILED';
    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.tertiary,
        title: Text(
          'Bulk Upload',
          style: AppTextStyles.headlineSmall.copyWith(color: Colors.white),
        ),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.description, color: AppColors.primary),
              title: const Text('Need the format?'),
              subtitle: const Text('Download CSV template'),
              trailing: IconButton(
                icon: const Icon(Icons.download, color: AppColors.primary),
                onPressed: _downloadTemplate,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: _selectedTenantId,
                    decoration: const InputDecoration(
                      labelText: 'Tenant',
                      border: OutlineInputBorder(),
                    ),
                    items: _tenants
                        .map(
                          (t) => DropdownMenuItem<String>(
                            value: t.id,
                            child: Text(t.name),
                          ),
                        )
                        .toList(),
                    onChanged: _loading
                        ? null
                        : (value) {
                            setState(() {
                              _selectedTenantId = value;
                            });
                          },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _selectedFile == null
                        ? 'No CSV selected'
                        : 'Selected: ${_selectedFile!.name}',
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _loading ? null : _pickFile,
                          icon: const Icon(Icons.attach_file),
                          label: const Text('Pick CSV'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _loading ? null : _upload,
                          icon: const Icon(Icons.cloud_upload),
                          label: const Text('Upload'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (_loading) const LinearProgressIndicator(),
          if (_message != null) ...[
            const SizedBox(height: 10),
            Text(_message!, style: const TextStyle(fontSize: 12)),
          ],
          if (status != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Upload ID: ${status.uploadId}'),
                    Text('Status: ${status.status}'),
                    Text('Total: ${status.totalRecords}'),
                    Text('Success: ${status.successCount}'),
                    Text('Failed: ${status.failedCount}'),
                    const SizedBox(height: 12),
                    if (status.errorDetails.isNotEmpty)
                      Text(
                        const JsonEncoder.withIndent('  ')
                            .convert(status.errorDetails.take(5).toList()),
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12,
                        ),
                      ),
                    const SizedBox(height: 12),
                    if (isDone && status.failedCount > 0)
                      OutlinedButton.icon(
                        onPressed: _downloadFailedRows,
                        icon: const Icon(Icons.download, color: Colors.red),
                        label: const Text(
                          'Download Failed Rows',
                          style: TextStyle(color: Colors.red),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
