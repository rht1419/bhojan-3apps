import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../providers/auth_provider.dart';

/// Company SSO entry — collects work email and opens the IdP in the system browser.
class SsoEmailScreen extends ConsumerStatefulWidget {
  const SsoEmailScreen({super.key});

  @override
  ConsumerState<SsoEmailScreen> createState() => _SsoEmailScreenState();
}

class _SsoEmailScreenState extends ConsumerState<SsoEmailScreen> {
  final _emailController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final email = _emailController.text.trim();
    if (!email.contains('@') || !email.contains('.')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a valid work email address.')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final url = await ref.read(authNotifierProvider.notifier).initiateSso(email);
      if (!mounted) return;

      if (url != null) {
        final uri = Uri.parse(url);
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        if (!mounted) return;
        context.push('/sso-loading');
        return;
      }

      final code = ref.read(authNotifierProvider).errorCode;
      if (code == 'SSO_NOT_CONFIGURED' || code == 'TENANT_NOT_FOUND') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Your company doesn't use SSO. Please use phone login.")),
        );
        if (mounted) context.pop();
        return;
      }

      if (mounted) context.go('/sso-error?code=SSO_INIT_FAILED');
    } on DioException catch (e) {
      if (!mounted) return;
      var code = '';
      final data = e.response?.data;
      if (data is Map<String, dynamic>) {
        final err = data['error'];
        if (err is Map<String, dynamic>) {
          code = err['code']?.toString() ?? '';
        }
      }
      if (code == 'SSO_NOT_CONFIGURED' || code == 'TENANT_NOT_FOUND') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Your company doesn't use SSO. Please use phone login.")),
        );
        if (mounted) context.pop();
        return;
      }
      if (mounted) context.go('/sso-error?code=SSO_INIT_FAILED');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Company Sign In', style: AppTextStyles.headlineLarge),
              const SizedBox(height: 8),
              Text(
                'Enter your work email to continue',
                style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade700),
              ),
              const SizedBox(height: 48),
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: InputDecoration(
                  hintText: 'you@company.com',
                  labelText: 'Work email',
                  prefixIcon: const Icon(Icons.email_outlined),
                  filled: true,
                  fillColor: AppColors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isLoading ? null : _continue,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Continue', style: TextStyle(fontSize: 16)),
              ),
              const SizedBox(height: 24),
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Center(
                  child: Text('or', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey)),
                ),
              ),
              const Divider(),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => context.pop(),
                child: Text(
                  'Use phone number instead',
                  style: AppTextStyles.labelLarge.copyWith(color: AppColors.primary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
