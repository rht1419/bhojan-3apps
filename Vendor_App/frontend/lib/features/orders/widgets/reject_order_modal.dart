import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class RejectOrderModal extends StatefulWidget {
  final void Function(String reason) onConfirm;
  const RejectOrderModal({super.key, required this.onConfirm});

  @override
  State<RejectOrderModal> createState() => _RejectOrderModalState();
}

class _RejectOrderModalState extends State<RejectOrderModal> {
  static const _reasons = [
    'Out of stock',
    'Too busy right now',
    'Item unavailable',
    'Closing early',
    'Other',
  ];

  String? _selected;
  final _otherController = TextEditingController();

  @override
  void dispose() {
    _otherController.dispose();
    super.dispose();
  }

  bool get _canConfirm =>
      _selected != null &&
      (_selected != 'Other' || _otherController.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Reject Order',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Select a reason — this will be visible to the customer.',
              style: GoogleFonts.manrope(fontSize: 13, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 20),
            ..._reasons.map(
              (reason) => GestureDetector(
                onTap: () => setState(() => _selected = reason),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: _selected == reason
                        ? Colors.red.shade50
                        : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _selected == reason
                          ? Colors.red.shade300
                          : Colors.grey.shade200,
                      width: _selected == reason ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _selected == reason
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off,
                        color: _selected == reason
                            ? Colors.red.shade600
                            : Colors.grey.shade400,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        reason,
                        style: GoogleFonts.manrope(
                          fontSize: 14,
                          fontWeight: _selected == reason
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: _selected == reason
                              ? Colors.red.shade700
                              : Colors.grey.shade800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_selected == 'Other') ...[
              const SizedBox(height: 4),
              TextField(
                controller: _otherController,
                autofocus: true,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Describe the reason...',
                  hintStyle: GoogleFonts.manrope(color: Colors.grey.shade400),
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
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.red),
                  ),
                  contentPadding: const EdgeInsets.all(14),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _canConfirm
                    ? () {
                        final reason = _selected == 'Other'
                            ? _otherController.text.trim()
                            : _selected!;
                        Navigator.of(context).pop();
                        widget.onConfirm(reason);
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade600,
                  disabledBackgroundColor: Colors.red.shade100,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  'Confirm Rejection',
                  style: GoogleFonts.manrope(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

