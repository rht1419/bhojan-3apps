import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/storage_service.dart';
import '../providers/auth_provider.dart';

/// Handles backend redirect: `/sso-callback?token=...&refresh=...`
class SsoCallbackScreen extends ConsumerStatefulWidget {
  const SsoCallbackScreen({super.key});

  @override
  ConsumerState<SsoCallbackScreen> createState() => _SsoCallbackScreenState();
}

class _SsoCallbackScreenState extends ConsumerState<SsoCallbackScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _completeSignIn());
  }

  Future<void> _completeSignIn() async {
    if (!mounted) return;

    final state = GoRouterState.of(context);
    final token = state.uri.queryParameters['token'];
    final refresh = state.uri.queryParameters['refresh'];
    final error = state.uri.queryParameters['error'];

    if (error != null && error.isNotEmpty) {
      if (mounted) {
        context.go('/sso-error?code=${Uri.encodeComponent(error)}');
      }
      return;
    }

    if (token == null || token.isEmpty || refresh == null || refresh.isEmpty) {
      if (mounted) context.go('/sso-error?code=SSO_NO_TOKEN');
      return;
    }

    try {
      await StorageService.instance.saveTokens(token, refresh);
      await ref.read(authNotifierProvider.notifier).loadCurrentUser();
      // Router's refreshListenable handles navigation when auth state changes
    } catch (_) {
      if (mounted) context.go('/sso-error?code=SSO_NO_TOKEN');
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.neutral,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(
                    color: AppColors.primary,
                    strokeWidth: 4,
                  ),
                  const SizedBox(height: 24),
                  Text('Signing you in...', style: AppTextStyles.headlineSmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
