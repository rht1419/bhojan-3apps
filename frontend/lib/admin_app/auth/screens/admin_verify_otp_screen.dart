import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../providers/admin_auth_provider.dart';

class AdminVerifyOtpScreen extends ConsumerStatefulWidget {
  const AdminVerifyOtpScreen({super.key});

  @override
  ConsumerState<AdminVerifyOtpScreen> createState() => _AdminVerifyOtpScreenState();
}

class _AdminVerifyOtpScreenState extends ConsumerState<AdminVerifyOtpScreen> {
  final int _otpLength = 6;
  late List<FocusNode> _focusNodes;
  late List<TextEditingController> _controllers;
  bool _isLoading = false;
  int _secondsLeft = 60;
  bool _resendLoading = false;
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _focusNodes = List.generate(_otpLength, (index) => FocusNode());
    _controllers = List.generate(_otpLength, (index) => TextEditingController());
    _ticker = Ticker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    for (var node in _focusNodes) { node.dispose(); }
    for (var controller in _controllers) { controller.dispose(); }
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    if (!mounted || _secondsLeft <= 0) return;
    // Update once per second.
    final next = 60 - elapsed.inSeconds;
    if (next != _secondsLeft && next >= 0) {
      setState(() => _secondsLeft = next);
    }
    if (_secondsLeft == 0) {
      _ticker.stop();
    }
  }

  void _restartTimer() {
    _ticker.stop();
    setState(() => _secondsLeft = 60);
    _ticker.start();
  }

  Future<void> _resendOtp() async {
    final email = ref.read(adminAuthNotifierProvider).emailOrPhone;
    if (email == null || _secondsLeft > 0 || _resendLoading) return;

    setState(() => _resendLoading = true);
    final ok = await ref.read(adminAuthNotifierProvider.notifier).requestOtp(email);
    if (!mounted) return;

    setState(() => _resendLoading = false);
    if (ok) {
      for (final c in _controllers) {
        c.clear();
      }
      _focusNodes.first.requestFocus();
      _restartTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('OTP resent successfully.')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(ref.read(adminAuthNotifierProvider).errorMessage ?? 'Failed to resend OTP'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _onOtpChanged(String value, int index) {
    if (value.isNotEmpty) {
      if (index < _otpLength - 1) {
        _focusNodes[index + 1].requestFocus();
      } else {
        _focusNodes[index].unfocus();
      }
    } else {
      if (index > 0) {
        _focusNodes[index - 1].requestFocus();
      }
    }
  }

  Future<void> _verifyOtp() async {
    final otp = _controllers.map((c) => c.text).join();
    if (otp.length < _otpLength) return;

    setState(() => _isLoading = true);

    final success = await ref.read(adminAuthNotifierProvider.notifier).verifyOtp(otp);

    if (!mounted) return;

    if (success) {
      context.go('/admin/select-role');
    } else {
      final state = ref.read(adminAuthNotifierProvider);
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(state.errorMessage ?? 'Invalid OTP'), backgroundColor: AppColors.error),
      );
      for (var c in _controllers) { c.clear(); }
      _focusNodes[0].requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(adminAuthNotifierProvider);
    final email = state.emailOrPhone ?? 'admin@bhojan.in';

    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Verify Identity', style: AppTextStyles.headlineSmall.copyWith(color: AppColors.textPrimary)),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Icon
              Center(
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.admin_panel_settings, color: AppColors.primary, size: 40),
                ),
              ),
              const SizedBox(height: 32),

              // Title
              Text('Enter your OTP', style: AppTextStyles.headlineLarge.copyWith(fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(
                "Sent to $email",
                style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade700),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),

              // OTP Input Row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(_otpLength, (index) {
                  return SizedBox(
                    width: 48,
                    height: 56,
                    child: TextFormField(
                      controller: _controllers[index],
                      focusNode: _focusNodes[index],
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 1,
                      style: AppTextStyles.headlineSmall.copyWith(color: AppColors.primary),
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: Colors.white,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: Colors.grey.shade300),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.primary, width: 2),
                        ),
                      ),
                      onChanged: (val) => _onOtpChanged(val, index),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 24),

              // Resend timer + action
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _secondsLeft > 0
                        ? 'Resend OTP in 0:${_secondsLeft.toString().padLeft(2, '0')}'
                        : 'Didn\'t get OTP?',
                    style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade600),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: (_secondsLeft == 0 && !_resendLoading) ? _resendOtp : null,
                    child: _resendLoading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Resend'),
                  ),
                ],
              ),

              const Spacer(),

              // Verify Button
              ElevatedButton(
                onPressed: _isLoading ? null : _verifyOtp,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 56),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                  elevation: 0,
                ),
                child: _isLoading 
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Verify & Login', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
