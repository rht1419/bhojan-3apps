import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:bhojan_frontend/core/theme/app_colors.dart';
import 'package:bhojan_frontend/core/theme/app_text_styles.dart';
import 'package:bhojan_frontend/vendor_app/core/widgets/ops_app_bar.dart';

class VendorKitchenPairingScreen extends StatefulWidget {
  const VendorKitchenPairingScreen({super.key});

  @override
  State<VendorKitchenPairingScreen> createState() => _VendorKitchenPairingScreenState();
}

class _VendorKitchenPairingScreenState extends State<VendorKitchenPairingScreen> {
  String _pairingToken = '829 441';
  int _secondsRemaining = 300;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsRemaining = 300);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        _timer?.cancel();
      }
    });
  }

  void _regenerateToken() {
    setState(() {
      _pairingToken = '${(100 + (DateTime.now().millisecond % 899))} ${(100 + (DateTime.now().microsecond % 899))}';
    });
    _startTimer();
  }

  String _formatTime(int seconds) {
    final mins = seconds ~/ 60;
    final secs = seconds % 60;
    return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool isExpired = _secondsRemaining == 0;

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: const OpsAppBar(title: 'Kitchen Pairing'),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 20)],
                ),
                child: Column(
                  children: [
                    Text('Pair New Display', style: AppTextStyles.headlineSmall),
                    const SizedBox(height: 8),
                    Text(
                      'Enter this code on your Kitchen Display System (KDS) app to sync orders.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey),
                    ),
                    const SizedBox(height: 40),
                    
                    // Token Card
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 32),
                      decoration: BoxDecoration(
                        color: isExpired ? Colors.grey.shade100 : AppColors.neutral,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: isExpired ? Colors.grey.shade300 : AppColors.primary.withValues(alpha: 0.2)),
                      ),
                      child: Text(
                        isExpired ? 'EXPIRED' : _pairingToken,
                        style: GoogleFonts.robotoMono(
                          fontSize: 40,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 4,
                          color: isExpired ? Colors.grey : AppColors.primary,
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 40),
                    
                    // Mock QR Representation
                    Container(
                      width: 200,
                      height: 200,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        border: Border.all(color: Colors.grey.shade200),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(Icons.qr_code_2, size: 160, color: isExpired ? Colors.grey.shade300 : Colors.black87),
                          if (isExpired)
                            Container(
                              color: Colors.white.withValues(alpha: 0.8),
                              child: const Icon(Icons.warning, color: AppColors.error, size: 48),
                            ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 32),
                    
                    // Timer
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.timer_outlined, size: 18, color: isExpired ? AppColors.error : Colors.grey),
                        const SizedBox(width: 8),
                        Text(
                          isExpired ? 'Token Expired' : 'Expires in ${_formatTime(_secondsRemaining)}',
                          style: AppTextStyles.labelLarge.copyWith(
                            color: isExpired ? AppColors.error : Colors.grey,
                            fontWeight: isExpired ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 32),
              
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _regenerateToken,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
                  child: const Text('Regenerate Token', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
              
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('Cancel', style: TextStyle(color: Colors.grey.shade600)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
