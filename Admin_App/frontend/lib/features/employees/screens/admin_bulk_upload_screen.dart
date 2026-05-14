import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/api/api_client.dart';
import '../../auth/providers/admin_auth_provider.dart';
import '../services/admin_employee_service.dart';

final _employeeServiceProvider = Provider<AdminEmployeeService>((ref) => AdminEmployeeService(ApiClient()));

class AdminBulkUploadScreen extends ConsumerStatefulWidget {
  const AdminBulkUploadScreen({super.key});

  @override
  ConsumerState<AdminBulkUploadScreen> createState() => _AdminBulkUploadScreenState();
}

class _AdminBulkUploadScreenState extends ConsumerState<AdminBulkUploadScreen> {
  int _currentStep = 1; // 1: Upload, 2: Processing, 3: Results
  PlatformFile? _selectedFile;
  
  List<AdminTenant> _tenants = [];
  String? _selectedTenantId;
  bool _isLoadingTenants = false;
  bool _isUploading = false;
  
  BulkUploadStatus? _uploadStatus;
  Timer? _pollingTimer;

  @override
  void initState() {
    super.initState();
    _loadTenantsIfNeeded();
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadTenantsIfNeeded() async {
    final profile = ref.read(adminAuthNotifierProvider).profile;
    if (profile?.role == 'SUPER_ADMIN') {
      setState(() => _isLoadingTenants = true);
      try {
        final service = ref.read(_employeeServiceProvider);
        final tenants = await service.getTenants();
        setState(() {
          _tenants = tenants;
          if (_tenants.isNotEmpty) _selectedTenantId = _tenants.first.id;
        });
      } catch (e) {
        // Handle error silently or show snackbar
      } finally {
        if (mounted) setState(() => _isLoadingTenants = false);
      }
    } else {
      // For OPS_ADMIN, they can only upload to their own tenant
      _selectedTenantId = profile?.tenantId;
    }
  }

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
        withData: true,
      );

      if (result != null && result.files.isNotEmpty) {
        setState(() {
          _selectedFile = result.files.first;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to pick file'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _startUpload() async {
    if (_selectedFile == null || _selectedFile!.bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a CSV file first'), backgroundColor: Colors.orange),
      );
      return;
    }

    final profile = ref.read(adminAuthNotifierProvider).profile;
    if (profile?.role == 'SUPER_ADMIN' && _selectedTenantId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a tenant'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() {
      _isUploading = true;
      _currentStep = 2;
    });

    try {
      final service = ref.read(_employeeServiceProvider);
      final initialStatus = await service.bulkUpload(
        fileBytes: _selectedFile!.bytes!.toList(),
        fileName: _selectedFile!.name,
        tenantId: _selectedTenantId,
      );
      
      setState(() {
        _uploadStatus = initialStatus;
      });

      _startPolling(initialStatus.uploadId);
    } on AdminEmployeeException catch (e) {
      _handleUploadError(e.userMessage);
    } catch (e) {
      _handleUploadError('An unexpected error occurred during upload.');
    }
  }

  void _handleUploadError(String message) {
    if (!mounted) return;
    setState(() {
      _isUploading = false;
      _currentStep = 1;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  void _startPolling(String uploadId) {
    _pollingTimer = Timer.periodic(const Duration(seconds: 2), (timer) async {
      try {
        final service = ref.read(_employeeServiceProvider);
        final status = await service.getBulkUploadStatus(uploadId);
        
        if (!mounted) {
          timer.cancel();
          return;
        }

        setState(() {
          _uploadStatus = status;
        });

        if (status.status == 'COMPLETED' || status.status == 'FAILED') {
          timer.cancel();
          setState(() {
            _isUploading = false;
            _currentStep = 3;
          });
        }
      } catch (e) {
        // If polling fails, we just retry on the next tick
      }
    });
  }

  void _reset() {
    setState(() {
      _currentStep = 1;
      _selectedFile = null;
      _uploadStatus = null;
      _isUploading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.tertiary,
        title: Text('Bulk Upload', style: AppTextStyles.headlineSmall.copyWith(color: Colors.white)),
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Stepper
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildStep(1, 'Upload', isActive: _currentStep == 1, isCompleted: _currentStep > 1),
                _buildLine(isCompleted: _currentStep > 1),
                _buildStep(2, 'Processing', isActive: _currentStep == 2, isCompleted: _currentStep > 2),
                _buildLine(isCompleted: _currentStep > 2),
                _buildStep(3, 'Results', isActive: _currentStep == 3, isCompleted: _currentStep > 3),
              ],
            ),
            const SizedBox(height: 32),

            if (_currentStep == 1) _buildUploadStep(),
            if (_currentStep == 2) _buildProcessingStep(),
            if (_currentStep == 3) _buildResultsStep(),
          ],
        ),
      ),
    );
  }

  Widget _buildUploadStep() {
    final profile = ref.watch(adminAuthNotifierProvider).profile;
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Download Template Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4))],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
                child: const Icon(Icons.description, color: AppColors.primary),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Need the format?', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 4),
                    Text('Download CSV template', style: TextStyle(color: Colors.grey.shade600, fontSize: 14)),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.download, color: AppColors.primary),
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Template download coming soon.')),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        if (profile?.role == 'SUPER_ADMIN') ...[
          const Text('Select Company (Tenant)', style: TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          _isLoadingTenants
              ? const Center(child: CircularProgressIndicator())
              : DropdownButtonFormField<String>(
                  value: _selectedTenantId,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  items: _tenants.map((t) => DropdownMenuItem(value: t.id, child: Text(t.name))).toList(),
                  onChanged: (val) => setState(() => _selectedTenantId = val),
                ),
          const SizedBox(height: 24),
        ],

        // File Upload Area
        GestureDetector(
          onTap: _pickFile,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 32),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primary, width: 1.5, style: BorderStyle.solid), 
            ),
            child: Column(
              children: [
                Icon(
                  _selectedFile != null ? Icons.file_present : Icons.cloud_upload, 
                  color: AppColors.primary, 
                  size: 48
                ),
                const SizedBox(height: 12),
                Text(
                  _selectedFile != null ? _selectedFile!.name : 'Tap to select CSV file', 
                  style: AppTextStyles.headlineSmall.copyWith(
                    fontWeight: FontWeight.bold,
                    color: _selectedFile != null ? Colors.black87 : Colors.grey.shade600,
                  )
                ),
                if (_selectedFile != null) ...[
                  const SizedBox(height: 8),
                  Text('${(_selectedFile!.size / 1024).toStringAsFixed(1)} KB', style: TextStyle(color: Colors.grey.shade500)),
                ]
              ],
            ),
          ),
        ),
        const SizedBox(height: 32),

        ElevatedButton(
          onPressed: _selectedFile == null ? null : _startUpload,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: const Text('Start Upload', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _buildProcessingStep() {
    final status = _uploadStatus;
    final total = status?.totalRecords ?? 1;
    final processed = (status?.successCount ?? 0) + (status?.failedCount ?? 0);
    final progress = total > 0 ? processed / total : 0.0;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        children: [
          const Icon(Icons.sync, size: 48, color: AppColors.primary),
          const SizedBox(height: 16),
          Text('Processing Upload...', style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(
            status != null ? 'Processed $processed of $total records' : 'Initializing...',
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 24),
          LinearProgressIndicator(
            value: status != null ? progress : null,
            backgroundColor: Colors.grey.shade200,
            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
            minHeight: 12,
            borderRadius: BorderRadius.circular(6),
          ),
          const SizedBox(height: 12),
          Text('${(progress * 100).toInt()}%', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AppColors.primary)),
        ],
      ),
    );
  }

  Widget _buildResultsStep() {
    final status = _uploadStatus;
    if (status == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Upload Results', style: AppTextStyles.headlineMedium.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 20),
          
          // Success Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(8)),
            child: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.green),
                const SizedBox(width: 12),
                Text('${status.successCount} Successful', style: TextStyle(color: Colors.green.shade900, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          
          // Failed Pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8)),
            child: Row(
              children: [
                const Icon(Icons.error, color: Colors.red),
                const SizedBox(width: 12),
                Text('${status.failedCount} Failed', style: TextStyle(color: Colors.red.shade900, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Error Table
          if (status.errorDetails.isNotEmpty) ...[
            Table(
              columnWidths: const { 0: FlexColumnWidth(1), 1: FlexColumnWidth(3) },
              children: [
                TableRow(
                  decoration: BoxDecoration(color: Colors.grey.shade100),
                  children: [
                    Padding(padding: const EdgeInsets.all(12), child: Text('Row', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey.shade700))),
                    Padding(padding: const EdgeInsets.all(12), child: Text('Error', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey.shade700))),
                  ],
                ),
                ...status.errorDetails.map((error) => _buildTableRow(
                  '#${error['row'] ?? '?'}', 
                  error['error'] ?? 'Unknown error',
                )),
              ],
            ),
            const SizedBox(height: 24),

            OutlinedButton.icon(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Download failed rows feature coming soon.')),
                );
              },
              icon: const Icon(Icons.download, color: Colors.red),
              label: const Text('Download Failed Rows', style: TextStyle(color: Colors.red)),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                side: BorderSide(color: Colors.red.shade300),
              ),
            ),
            const SizedBox(height: 16),
          ],

          ElevatedButton(
            onPressed: _reset,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Upload Another File', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  TableRow _buildTableRow(String row, String error) {
    return TableRow(
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Colors.black12))),
      children: [
        Padding(padding: const EdgeInsets.all(12), child: Text(row, style: TextStyle(color: Colors.grey.shade600))),
        Padding(padding: const EdgeInsets.all(12), child: Text(error, style: const TextStyle(color: Colors.red))),
      ],
    );
  }

  Widget _buildStep(int step, String label, {required bool isActive, required bool isCompleted}) {
    Color color = isCompleted ? AppColors.primary : (isActive ? AppColors.primary : Colors.grey.shade300);
    Color textColor = isCompleted || isActive ? AppColors.primary : Colors.grey.shade500;

    return Column(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: isCompleted ? Colors.grey.shade200 : color,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              step.toString(),
              style: TextStyle(color: isCompleted ? Colors.black : Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(label, style: TextStyle(color: textColor, fontSize: 12, fontWeight: isActive ? FontWeight.bold : FontWeight.normal)),
      ],
    );
  }

  Widget _buildLine({required bool isCompleted}) {
    return Container(
      width: 40,
      height: 2,
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      color: isCompleted ? AppColors.primary : Colors.grey.shade300,
    );
  }
}




