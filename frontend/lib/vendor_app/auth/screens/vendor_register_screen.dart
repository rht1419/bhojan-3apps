import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../shared/widgets/vendor_button.dart';
import '../../shared/widgets/vendor_text_field.dart';
import '../models/vendor_auth_models.dart';
import '../providers/vendor_auth_provider.dart';
import '../providers/vendor_pending_uploads_provider.dart';

const _maxDocSizeBytes = 5 * 1024 * 1024; // 5 MB

const _docTypes = [
  ('FSSAI_LICENSE',     'FSSAI License',                  Icons.verified_user_outlined),
  ('GST_CERTIFICATE',   'GST Certificate',                Icons.receipt_long),
  ('SHOP_ESTABLISHMENT','Shop & Establishment License',   Icons.store_outlined),
  ('PAN_CARD',          'PAN Card',                       Icons.credit_card_outlined),
  ('BANK_PROOF',        'Bank Account Proof',             Icons.account_balance_outlined),
  ('OWNER_ID_PROOF',    'Owner ID Proof',                 Icons.badge_outlined),
];

class VendorRegisterScreen extends ConsumerStatefulWidget {
  const VendorRegisterScreen({super.key});

  @override
  ConsumerState<VendorRegisterScreen> createState() => _VendorRegisterScreenState();
}

class _VendorRegisterScreenState extends ConsumerState<VendorRegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _businessNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _categoryController = TextEditingController();

  final List<String> _categories = ['Cloud Kitchen', 'Restaurant', 'Cafe', 'Bakery'];
  bool _isLoading = false;

  @override
  void dispose() {
    _businessNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _categoryController.dispose();
    super.dispose();
  }

  bool _isValidEmail(String email) => RegExp(r'^[^@]+@[^@]+\.[^@]+').hasMatch(email);
  bool _isValidPhone(String phone) => phone.length == 10 && RegExp(r'^[0-9]+$').hasMatch(phone);

  void _showCategoryPicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return Container(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Select Category', style: AppTextStyles.headlineSmall),
              const SizedBox(height: 16),
              ..._categories.map((c) => ListTile(
                title: Text(c, style: AppTextStyles.bodyLarge),
                onTap: () {
                  setState(() => _categoryController.text = c);
                  Navigator.pop(ctx);
                },
              )),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickDocument(String docType) async {
    try {
      final picker = ImagePicker();
      final XFile? file = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 90,
      );
      if (file == null) return;

      final bytes = await file.readAsBytes();
      if (bytes.length > _maxDocSizeBytes) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('File too large. Maximum size is 5 MB.'),
              backgroundColor: AppColors.error,
            ),
          );
        }
        return;
      }

      ref.read(vendorPendingUploadsProvider.notifier).setUpload(
        docType,
        bytes.toList(),
        file.name,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not pick file. Please try again.')),
        );
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final pendingUploads = ref.read(vendorPendingUploadsProvider);
    final uploadedDocTypes = pendingUploads.map((d) => d.docType).toSet();
    if (uploadedDocTypes.length != _docTypes.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please upload all 6 required documents'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final phone = _phoneController.text.trim();
    final formattedPhone = phone.startsWith('+91') ? phone : '+91$phone';

    final request = VendorRegisterRequest(
      businessName: _businessNameController.text.trim(),
      email: _emailController.text.trim(),
      phone: formattedPhone,
      category: _categoryController.text.trim(),
    );

    setState(() => _isLoading = true);

    final success = await ref.read(vendorAuthNotifierProvider.notifier).register(request);

    if (!mounted) return;

    if (success) {
      context.push('/vendor/verify-phone', extra: {
        'phone': formattedPhone,
        'nextRoute': '/vendor/registration-status',
      });
    } else {
      final vendorState = ref.read(vendorAuthNotifierProvider);
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(vendorState.errorMessage ?? 'Registration failed')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pendingUploads = ref.watch(vendorPendingUploadsProvider);

    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Logo & Title
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                    child: const Icon(Icons.eco, size: 32, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 24),

                Text('Register Your Business', style: AppTextStyles.headlineMedium, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(
                  'Create your vendor account to get started',
                  style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 40),

                // Business Info Fields
                VendorTextField(
                  label: 'BUSINESS NAME',
                  controller: _businessNameController,
                  isValid: _businessNameController.text.length > 2,
                  onChanged: (_) => setState(() {}),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 16),

                VendorTextField(
                  label: 'EMAIL ADDRESS',
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  isValid: _isValidEmail(_emailController.text),
                  onChanged: (_) => setState(() {}),
                  validator: (v) => !_isValidEmail(v ?? '') ? 'Enter valid email' : null,
                ),
                const SizedBox(height: 16),

                VendorTextField(
                  label: 'PHONE NUMBER',
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  prefixText: '+91 ',
                  isValid: _isValidPhone(_phoneController.text),
                  onChanged: (_) => setState(() {}),
                  validator: (v) => !_isValidPhone(v ?? '') ? 'Enter 10 digit number' : null,
                ),
                const SizedBox(height: 16),

                VendorTextField(
                  label: 'VENDOR CATEGORY',
                  controller: _categoryController,
                  isDropdown: true,
                  isValid: _categoryController.text.isNotEmpty,
                  onTap: _showCategoryPicker,
                  validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
                ),

                const SizedBox(height: 36),

                // Shop Documents section
                Row(
                  children: [
                    Text('Shop Documents', style: AppTextStyles.headlineSmall),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Text('Required', style: TextStyle(fontSize: 11, color: Colors.red.shade700)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Upload all 6 required business documents (max 5 MB each)',
                  style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600),
                ),
                const SizedBox(height: 16),

                ...List.generate(_docTypes.length, (i) {
                  final (type, label, icon) = _docTypes[i];
                  final uploaded = pendingUploads.where((d) => d.docType == type).firstOrNull;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _buildDocTile(type, label, icon, uploaded?.fileName, isRequired: true),
                  );
                }),

                const SizedBox(height: 32),

                // Submit
                VendorButton(
                  text: 'Submit & Verify',
                  isLoading: _isLoading,
                  onPressed: _submit,
                ),
                const SizedBox(height: 24),

                // Login Link
                TextButton(
                  onPressed: () => context.pushReplacement('/vendor/login'),
                  child: Text(
                    'Already have an account? Login',
                    style: AppTextStyles.labelLarge.copyWith(color: AppColors.primary),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDocTile(
    String docType,
    String label,
    IconData icon,
    String? uploadedFileName, {
    bool isRequired = false,
  }) {
    final isUploaded = uploadedFileName != null;
    return InkWell(
      onTap: () => _pickDocument(docType),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isUploaded ? AppColors.primary.withValues(alpha: 0.05) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isUploaded
                ? AppColors.primary.withValues(alpha: 0.4)
                : (isRequired ? Colors.red.shade300 : Colors.grey.shade200),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isUploaded ? AppColors.primary.withValues(alpha: 0.1) : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                isUploaded ? Icons.check_circle : icon,
                size: 20,
                color: isUploaded ? AppColors.primary : Colors.grey.shade500,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          label,
                          style: AppTextStyles.labelMedium.copyWith(
                            color: isUploaded ? AppColors.textPrimary : Colors.grey.shade700,
                          ),
                        ),
                      ),
                      if (isRequired && !isUploaded)
                        Text(
                          '*',
                          style: TextStyle(
                            color: Colors.red.shade700,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                    ],
                  ),
                  if (isUploaded) ...[
                    const SizedBox(height: 2),
                    Text(
                      uploadedFileName,
                      style: TextStyle(fontSize: 11, color: AppColors.primary),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ] else ...[
                    const SizedBox(height: 2),
                    Text('Tap to upload', style: TextStyle(fontSize: 11, color: Colors.grey.shade400)),
                  ],
                ],
              ),
            ),
            Icon(
              isUploaded ? Icons.edit_outlined : Icons.upload_outlined,
              size: 18,
              color: isUploaded ? AppColors.primary : Colors.grey.shade400,
            ),
          ],
        ),
      ),
    );
  }
}
