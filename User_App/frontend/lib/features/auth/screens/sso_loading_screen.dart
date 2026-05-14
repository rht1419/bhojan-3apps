import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';

/// Shown after the IdP URL is opened — user completes login in the browser.
class SsoLoadingScreen extends StatelessWidget {
  const SsoLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            children: [
              const Spacer(),
              const CircularProgressIndicator(
                color: AppColors.primary,
                strokeWidth: 4,
              ),
              const SizedBox(height: 24),
              Text('Completing sign in...', style: AppTextStyles.headlineSmall),
              const SizedBox(height: 8),
              Text(
                'Please complete the login in the browser window that just opened.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => context.go('/login-otp'),
                child: Text('Cancel', style: AppTextStyles.labelLarge.copyWith(color: AppColors.primary)),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
