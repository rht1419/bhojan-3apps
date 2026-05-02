import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../auth/providers/vendor_auth_provider.dart';

/// DISC-V01 — Vendor editable fields:
///   • Cuisine type (dropdown)
///   • Description (free text)
///   • Logo & banner upload (simulated until image-bucket EP is live)
///
/// All other fields (business name, outlet, tenant, FSSAI) are read-only
/// because they are fixed by admin approval.
class VendorEditProfileScreen extends ConsumerStatefulWidget {
  const VendorEditProfileScreen({super.key});

  @override
  ConsumerState<VendorEditProfileScreen> createState() =>
      _VendorEditProfileScreenState();
}

class _VendorEditProfileScreenState
    extends ConsumerState<VendorEditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;
  bool _isInitialized = false;

  late TextEditingController _descCtrl;
  late TextEditingController _logoCtrl;
  late TextEditingController _bannerCtrl;
  String? _selectedCuisine;

  static const _cuisineOptions = [
    'North Indian',
    'South Indian',
    'Chinese',
    'Continental',
    'Fast Food',
    'Desserts & Beverages',
    'Street Food',
    'Healthy / Salads',
    'Multi-Cuisine',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController();
    _logoCtrl = TextEditingController();
    _bannerCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _logoCtrl.dispose();
    _bannerCtrl.dispose();
    super.dispose();
  }

  void _initFromProfile() {
    if (_isInitialized) return;
    final profile = ref.read(vendorAuthNotifierProvider).profile;
    if (profile != null) {
      _descCtrl.text = profile.description ?? '';
      _logoCtrl.text = profile.logoUrl ?? '';
      _bannerCtrl.text = profile.bannerUrl ?? '';
      final cuisineFromProfile = profile.cuisine;
      if (cuisineFromProfile != null &&
          _cuisineOptions.contains(cuisineFromProfile)) {
        _selectedCuisine = cuisineFromProfile;
      }
      _isInitialized = true;
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final fields = <String, dynamic>{
      'description': _descCtrl.text.trim(),
      if (_selectedCuisine != null) 'cuisine': _selectedCuisine,
      'logo_url': _logoCtrl.text.trim().isEmpty ? null : _logoCtrl.text.trim(),
      'banner_url': _bannerCtrl.text.trim().isEmpty ? null : _bannerCtrl.text.trim(),
    };

    final success =
        await ref.read(vendorAuthNotifierProvider.notifier).updateProfile(fields);

    setState(() => _isSaving = false);

    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully!'),
          backgroundColor: AppColors.primary,
        ),
      );
      context.go('/vendor/profile');
    } else {
      final error = ref.read(vendorAuthNotifierProvider).errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error ?? 'Failed to update profile.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Initialise controllers once the profile is loaded
    _initFromProfile();

    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.textPrimary,
        elevation: 0,
        centerTitle: true,
        title: Text('Edit Profile',
            style: AppTextStyles.headlineSmall.copyWith(color: Colors.white)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.go('/vendor/profile'),
        ),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _save,
            child: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : Text('Save',
                    style: AppTextStyles.labelMedium
                        .copyWith(color: Colors.white)),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Info banner
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade100),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline,
                        size: 18, color: Colors.blue.shade600),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Business name, outlet info, and FSSAI number are set by Admin and cannot be changed here.',
                        style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.blue.shade700,
                            height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // ── Brand Assets ─────────────────────────────────
              _buildCard(
                title: 'Brand Assets',
                children: [
                  _buildTextField(
                    controller: _logoCtrl,
                    label: 'Logo URL',
                    hint: 'https://example.com/logo.png',
                    icon: Icons.link,
                  ),
                  const SizedBox(height: 16),
                  _buildTextField(
                    controller: _bannerCtrl,
                    label: 'Banner URL',
                    hint: 'https://example.com/banner.png',
                    icon: Icons.image_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── Cuisine type dropdown ───────────────────────────
              _buildCard(
                title: 'Cuisine Type',
                children: [
                  DropdownButtonFormField<String>(
                    value: _selectedCuisine,
                    hint: Text('Select cuisine type',
                        style: AppTextStyles.bodyMedium
                            .copyWith(color: Colors.grey.shade500)),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            BorderSide(color: Colors.grey.shade200),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            BorderSide(color: Colors.grey.shade200),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                            color: AppColors.primary, width: 1.5),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 14),
                    ),
                    isExpanded: true,
                    items: _cuisineOptions
                        .map((c) => DropdownMenuItem(
                            value: c,
                            child: Text(c,
                                style: AppTextStyles.bodyLarge)))
                        .toList(),
                    onChanged: (v) =>
                        setState(() => _selectedCuisine = v),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // ── Description ────────────────────────────────────
              _buildCard(
                title: 'Description',
                subtitle: 'Tell customers what makes you special',
                children: [
                  TextFormField(
                    controller: _descCtrl,
                    maxLines: 5,
                    maxLength: 300,
                    decoration: InputDecoration(
                      hintText:
                          'e.g. We serve authentic South Indian breakfast with fresh ingredients...',
                      hintStyle: AppTextStyles.bodyMedium
                          .copyWith(color: Colors.grey.shade400),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            BorderSide(color: Colors.grey.shade200),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            BorderSide(color: Colors.grey.shade200),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                            color: AppColors.primary, width: 1.5),
                      ),
                      contentPadding: const EdgeInsets.all(16),
                    ),
                    style: AppTextStyles.bodyLarge
                        .copyWith(height: 1.5),
                    validator: (v) {
                      if (v != null && v.trim().length > 300) {
                        return 'Description must be 300 characters or fewer.';
                      }
                      return null;
                    },
                  ),
                ],
              ),
              const SizedBox(height: 32),

              // ── Save button ────────────────────────────────────
              SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    disabledBackgroundColor:
                        AppColors.primary.withValues(alpha: 0.5),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                    elevation: 0,
                  ),
                  child: _isSaving
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                          'Save Changes',
                          style: GoogleFonts.plusJakartaSans(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16),
                        ),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCard(
      {required String title,
      String? subtitle,
      required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.headlineSmall),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(subtitle,
                style: AppTextStyles.bodyMedium
                    .copyWith(color: Colors.grey.shade500)),
          ],
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.labelLarge),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: AppColors.primary, size: 20),
            filled: true,
            fillColor: Colors.grey.shade50,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey.shade200),
            ),
          ),
        ),
      ],
    );
  }
}
