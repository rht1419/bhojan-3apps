import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../shared/widgets/vendor_button.dart';
import '../providers/vendor_auth_provider.dart';
import '../providers/vendor_pending_uploads_provider.dart';

class VendorRegistrationStatusScreen extends ConsumerStatefulWidget {
  const VendorRegistrationStatusScreen({super.key});

  @override
  ConsumerState<VendorRegistrationStatusScreen> createState() => _VendorRegistrationStatusScreenState();
}

class _VendorRegistrationStatusScreenState extends ConsumerState<VendorRegistrationStatusScreen> {
  bool _uploading = false;
  int _uploadedCount = 0;
  int _totalDocs = 0;
  String? _uploadError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _uploadPendingDocs());
  }

  Future<void> _uploadPendingDocs() async {
    final pending = ref.read(vendorPendingUploadsProvider);
    if (pending.isEmpty) return;

    setState(() {
      _uploading = true;
      _totalDocs = pending.length;
      _uploadedCount = 0;
    });

    for (final doc in pending) {
      final ok = await ref.read(vendorAuthNotifierProvider.notifier).uploadDocument(
        doc.docType,
        doc.bytes,
        doc.fileName,
      );
      if (ok) {
        ref.read(vendorPendingUploadsProvider.notifier).removeUpload(doc.docType);
        setState(() => _uploadedCount++);
      } else {
        setState(() => _uploadError = 'Some documents could not be uploaded. You can re-upload them from your profile.');
        break;
      }
    }

    setState(() => _uploading = false);
    if (_uploadError == null) {
      ref.read(vendorPendingUploadsProvider.notifier).clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.textPrimary,
        elevation: 0,
        title: Text('Registration Submitted', style: AppTextStyles.headlineSmall.copyWith(color: Colors.white)),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.go('/vendor/welcome'),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),

              // Icon
              Center(
                child: Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade100,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.access_time_filled, size: 48, color: Colors.orange.shade400),
                ),
              ),
              const SizedBox(height: 32),

              // Title
              Text('Verification Pending', style: AppTextStyles.headlineMedium, textAlign: TextAlign.center),
              const SizedBox(height: 12),

              // Subtitle
              Text(
                'Your registration has been submitted successfully. Our team is reviewing your details to ensure community standards.',
                style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade700, height: 1.5),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),

              // Status Checklist Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildStatusItem(Icons.check_circle, 'Phone number verified', AppColors.secondary),
                    const Divider(height: 24),
                    _buildStatusItem(Icons.access_time_filled, 'Email verification pending', Colors.orange.shade400),
                    const Divider(height: 24),
                    _buildStatusItem(Icons.access_time_filled, 'Business review in progress', Colors.orange.shade400),
                    if (_totalDocs > 0) ...[
                      const Divider(height: 24),
                      _buildDocUploadStatusItem(),
                    ],
                  ],
                ),
              ),

              if (_uploadError != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.warning_amber_rounded, color: Colors.orange.shade700, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(_uploadError!, style: TextStyle(fontSize: 12, color: Colors.orange.shade800)),
                      ),
                    ],
                  ),
                ),
              ],

              const Spacer(),

              VendorButton(
                text: 'CHECK VERIFICATION STATUS',
                isOutlined: true,
                onPressed: () {},
              ),
              const SizedBox(height: 16),

              TextButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.support_agent, color: AppColors.primary),
                label: Text('CONTACT SUPPORT', style: AppTextStyles.labelLarge.copyWith(color: AppColors.primary)),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusItem(IconData icon, String text, Color color) {
    return Row(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(width: 16),
        Text(text, style: AppTextStyles.bodyLarge),
      ],
    );
  }

  Widget _buildDocUploadStatusItem() {
    if (_uploading) {
      return Row(
        children: [
          const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: AppColors.primary),
          ),
          const SizedBox(width: 16),
          Text(
            'Uploading documents ($_uploadedCount/$_totalDocs)...',
            style: AppTextStyles.bodyLarge,
          ),
        ],
      );
    }

    if (_uploadError != null) {
      return _buildStatusItem(Icons.warning_amber_rounded, 'Some documents failed to upload', Colors.orange.shade400);
    }

    return _buildStatusItem(Icons.check_circle, 'Documents uploaded ($_totalDocs)', AppColors.secondary);
  }
}
