import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_colors.dart';

/// Single OTP digit cell shared by user, vendor, and admin apps so entered
/// digits render with the same size, weight, and vertical centering.
class OtpDigitField extends StatelessWidget {
  static const double boxWidth = 48;
  static const double boxHeight = 56;
  static const double borderRadius = 12;
  /// Fits a 56px-tall box with symmetric padding (no vertical clip).
  static const double fontSize = 22;
  static const double gap = 8;

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  const OtpDigitField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  static TextStyle digitStyle() {
    return GoogleFonts.manrope(
      fontSize: fontSize,
      fontWeight: FontWeight.w700,
      height: 1.0,
      letterSpacing: 0,
      color: AppColors.textPrimary,
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = digitStyle();
    return SizedBox(
      width: boxWidth,
      height: boxHeight,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.next,
        textAlign: TextAlign.center,
        textAlignVertical: TextAlignVertical.center,
        maxLength: 1,
        style: style,
        strutStyle: StrutStyle(
          fontSize: fontSize,
          height: 1.0,
          fontWeight: FontWeight.w700,
          leading: 0,
          fontFamily: style.fontFamily,
        ),
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          counterText: '',
          isDense: true,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 15),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(borderRadius),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(borderRadius),
            borderSide: const BorderSide(color: AppColors.primary, width: 2),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(borderRadius),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
        ),
        onChanged: onChanged,
      ),
    );
  }
}

/// Horizontally lays out [length] OTP cells with fixed spacing (not spaceBetween).
Widget buildOtpDigitRow({
  required int length,
  required List<TextEditingController> controllers,
  required List<FocusNode> focusNodes,
  required void Function(String value, int index) onChanged,
}) {
  assert(controllers.length == length && focusNodes.length == length);
  return Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      for (var i = 0; i < length; i++) ...[
        if (i > 0) const SizedBox(width: OtpDigitField.gap),
        OtpDigitField(
          controller: controllers[i],
          focusNode: focusNodes[i],
          onChanged: (v) => onChanged(v, i),
        ),
      ],
    ],
  );
}




