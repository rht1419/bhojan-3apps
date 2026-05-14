import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/constants/error_codes.dart';
import '../../../core/utils/phone_utils.dart';
import '../models/auth_response_models.dart';
import '../providers/auth_provider.dart';

/// Screen 6 — Password Login (EP-03).
/// Phone-only login with lockout handling.
class LoginPasswordScreen extends ConsumerStatefulWidget {
  const LoginPasswordScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<LoginPasswordScreen> createState() => _LoginPasswordScreenState();
}

class _LoginPasswordScreenState extends ConsumerState<LoginPasswordScreen> {
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;
  bool _isLocked = false;

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final phoneInput = _phoneController.text.trim();
    final password = _passwordController.text;

    if (!PhoneUtils.isValidIndianPhone(phoneInput) || password.isEmpty) {
      setState(() => _errorMessage = 'Please enter your phone number and password.');
      return;
    }
    final phone = PhoneUtils.normalizeIndianPhone(phoneInput);

    setState(() { _isLoading = true; _errorMessage = null; _isLocked = false; });

    final request = PasswordLoginRequest(phone: phone, password: password);
    final success = await ref.read(authNotifierProvider.notifier).loginWithPassword(request);

    if (!mounted) return;

    if (success) {
      context.go('/home');
    } else {
      final authState = ref.read(authNotifierProvider);
      setState(() {
        _isLoading = false;
        _errorMessage = authState.errorMessage;
        _isLocked = authState.errorCode == ErrorCodes.accountLocked;
      });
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Login to Bhojan', style: AppTextStyles.headlineMedium),
              const SizedBox(height: 8),
              Text('Enter your credentials to continue', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade700)),
              const SizedBox(height: 32),

              // Phone Input
              Text('Mobile Number', style: AppTextStyles.labelLarge),
              const SizedBox(height: 8),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  hintText: 'Enter 10-digit mobile number',
                  prefixText: '+91 ',
                  prefixIcon: const Icon(Icons.phone_android, color: AppColors.primary),
                  filled: true,
                  fillColor: AppColors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 24),

              // Password Input
              Text('Password', style: AppTextStyles.labelLarge),
              const SizedBox(height: 8),
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  hintText: 'Enter your password',
                  prefixIcon: const Icon(Icons.lock_outline, color: AppColors.primary),
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility, color: Colors.grey),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                  filled: true,
                  fillColor: AppColors.white,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                ),
              ),

              // Forgot Password
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => context.push('/forgot-password'),
                  child: Text('Forgot Password?', style: AppTextStyles.labelLarge.copyWith(color: AppColors.primary)),
                ),
              ),

              // Error message
              if (_errorMessage != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.error.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(_isLocked ? Icons.lock : Icons.warning_amber_rounded, color: AppColors.error, size: 20),
                      const SizedBox(width: 8),
                      Expanded(child: Text(_errorMessage!, style: AppTextStyles.bodyMedium.copyWith(color: AppColors.error))),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              const SizedBox(height: 8),

              // Login Button
              ElevatedButton(
                onPressed: (_isLoading || _isLocked) ? null : _login,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: _isLoading
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Login', style: TextStyle(fontSize: 16)),
              ),

              const SizedBox(height: 24),

              // Switch to OTP login
              TextButton(
                onPressed: () {
                  context.pop();
                  context.push('/login-otp');
                },
                child: Text('Login with OTP instead', style: AppTextStyles.labelLarge.copyWith(color: AppColors.primary)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
