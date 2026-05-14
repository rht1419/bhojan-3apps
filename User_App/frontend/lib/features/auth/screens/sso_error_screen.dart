import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// SSO failure — query `?code=...` from backend or init flow.
class SsoErrorScreen extends StatelessWidget {
  const SsoErrorScreen({super.key});

  String _messageForCode(String code) {
    switch (code) {
      case 'SSO_USER_NOT_REGISTERED':
        return 'Your account is not set up in Bhojan yet. Contact your company admin.';
      case 'SSO_IDP_REJECTED':
        return "Your company couldn't verify your identity. Try again or contact IT.";
      case 'SSO_NOT_CONFIGURED':
      case 'TENANT_NOT_FOUND':
        return "Your company hasn't set up SSO. Please use phone login instead.";
      case 'ACCOUNT_INACTIVE':
        return 'Your account has been deactivated. Contact your admin.';
      default:
        return 'Something went wrong during sign in. Please try again.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = GoRouterState.of(context).uri.queryParameters['code'] ?? 'UNKNOWN';
    final message = _messageForCode(code);

    return Scaffold(
      backgroundColor: AppColors.neutral,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              const Spacer(),
              Icon(Icons.error_outline, size: 64, color: Colors.red.shade400),
              const SizedBox(height: 24),
              Text('Sign in failed', style: AppTextStyles.headlineMedium),
              const SizedBox(height: 12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade700),
              ),
              const Spacer(),
              ElevatedButton(
                onPressed: () => context.go('/sso'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text('Try Again'),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: () => context.go('/login-otp'),
                child: Text(
                  'Use phone instead',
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
