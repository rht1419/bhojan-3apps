import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../models/vendor_menu_model.dart';

/// Shows the U-23 Item Detail Bottom Sheet.
/// Returns true if item was added to cart (future Module 3).
Future<bool?> showItemDetailSheet(
  BuildContext context, {
  required MenuItemModel item,
  required String vendorName,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ItemDetailSheet(item: item, vendorName: vendorName),
  );
}

class _ItemDetailSheet extends StatefulWidget {
  final MenuItemModel item;
  final String vendorName;
  const _ItemDetailSheet({required this.item, required this.vendorName});
  @override
  State<_ItemDetailSheet> createState() => _ItemDetailSheetState();
}

class _ItemDetailSheetState extends State<_ItemDetailSheet> {
  ItemVariantModel? _selectedVariant;
  final Set<String> _selectedAddonIds = {};
  int _quantity = 1;

  MenuItemModel get _item => widget.item;
  bool get _isOOS => !_item.isAvailable;

  @override
  void initState() {
    super.initState();
    if (_item.variants.isNotEmpty) _selectedVariant = _item.variants.last;
  }

  double get _unitPrice {
    double base = _item.basePrice;
    if (_selectedVariant != null) base += _selectedVariant!.priceAdjustment;
    double addons = _item.addons
        .where((a) => _selectedAddonIds.contains(a.id))
        .fold(0.0, (sum, a) => sum + a.price);
    return base + addons;
  }

  double get _totalPrice => _unitPrice * _quantity;

  Color _foodTypeColor(String type) {
    switch (type) {
      case 'VEG':
        return const Color(0xFF388E3C);
      case 'NON_VEG':
        return Colors.red.shade700;
      case 'VEGAN':
        return Colors.purple.shade600;
      case 'JAIN':
        return Colors.orange.shade700;
      default:
        return Colors.grey;
    }
  }

  String _spiceLabel(int level) {
    switch (level) {
      case 0:
        return 'No Spice';
      case 1:
        return 'Mild';
      case 2:
        return 'Medium';
      case 3:
        return 'Hot';
      default:
        return 'Mild';
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.of(context).size.height * 0.88;
    return Container(
      constraints: BoxConstraints(maxHeight: maxH),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(children: [
        Expanded(
          child: SingleChildScrollView(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _buildImage(),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(),
                      const SizedBox(height: 12),
                      _buildPriceRow(),
                      const SizedBox(height: 12),
                      _buildNutritionRow(),
                      if (_item.description != null) ...[
                        const SizedBox(height: 16),
                        Text(_item.description!,
                            style: AppTextStyles.bodyMedium.copyWith(
                                color: Colors.grey.shade600,
                                fontSize: 14,
                                height: 1.5)),
                      ],
                    ]),
              ),
              if (_item.variants.isNotEmpty) _buildVariants(),
              if (_item.addons.isNotEmpty) _buildAddons(),
              const SizedBox(height: 16),
            ]),
          ),
        ),
        _buildBottomBar(),
      ]),
    );
  }

  // ── Image Banner ──────────────────────────────────────────────────

  Widget _buildImage() {
    return Stack(children: [
      SizedBox(
        width: double.infinity,
        height: 200,
        child: _item.imageUrl != null
            ? ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
                child: Image.asset(_item.imageUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _fallbackImage()),
              )
            : _fallbackImage(),
      ),
      // Close button
      Positioned(
        top: 12,
        right: 12,
        child: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.9),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1), blurRadius: 6)
                ]),
            child: const Icon(Icons.close_rounded,
                size: 20, color: AppColors.textPrimary),
          ),
        ),
      ),
    ]);
  }

  Widget _fallbackImage() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Center(
          child: Icon(Icons.restaurant_rounded,
              size: 56, color: AppColors.primary.withValues(alpha: 0.25))),
    );
  }

  // ── Header ────────────────────────────────────────────────────────

  Widget _buildHeader() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // Food type dot + name
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
                border: Border.all(
                    color: _foodTypeColor(_item.foodType), width: 1.5),
                borderRadius: BorderRadius.circular(4)),
            child: Center(
                child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                        color: _foodTypeColor(_item.foodType),
                        shape: BoxShape.circle))),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
            child: Text(_item.name,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary))),
      ]),
      const SizedBox(height: 4),
      Padding(
        padding: const EdgeInsets.only(left: 24),
        child: Text('from ${widget.vendorName}',
            style:
                GoogleFonts.manrope(fontSize: 13, color: Colors.grey.shade500)),
      ),
    ]);
  }

  // ── Price Row ─────────────────────────────────────────────────────

  Widget _buildPriceRow() {
    return Row(children: [
      Text(
          '₹${_item.basePrice.toStringAsFixed(_item.basePrice.truncateToDouble() == _item.basePrice ? 0 : 2)}',
          style: GoogleFonts.plusJakartaSans(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary)),
      if (_item.attributes?.caloriesKcal != null) ...[
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8)),
          child: Text('${_item.attributes!.caloriesKcal} kcal',
              style: GoogleFonts.manrope(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade600)),
        ),
      ],
    ]);
  }

  // ── Nutrition Row ─────────────────────────────────────────────────

  Widget _buildNutritionRow() {
    final attrs = _item.attributes;
    if (attrs == null) return const SizedBox.shrink();
    final badges = <Widget>[];

    if (attrs.isHealthy == true)
      badges.add(_nutBadge('Healthy Choice', Icons.bolt_rounded));
    if (attrs.proteinG != null)
      badges.add(_nutBadge(
          '${attrs.proteinG}g Protein', Icons.fitness_center_rounded));
    if (attrs.spiceLevel != null)
      badges.add(_nutBadge(
          'Spice: ${_spiceLabel(attrs.spiceLevel!)}', Icons.whatshot_rounded));
    if (_item.foodType == 'VEGAN')
      badges.add(_nutBadge('Vegan', Icons.eco_rounded));

    if (badges.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 8, runSpacing: 6, children: badges);
  }

  Widget _nutBadge(String text, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
          color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 13, color: Colors.grey.shade600),
        const SizedBox(width: 5),
        Text(text,
            style: GoogleFonts.manrope(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700)),
      ]),
    );
  }

  // ── Variants ──────────────────────────────────────────────────────

  Widget _buildVariants() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: AppColors.neutral, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('Choose Size',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(6)),
            child: Text('Required',
                style: GoogleFonts.manrope(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Colors.red.shade600)),
          ),
        ]),
        const SizedBox(height: 12),
        ..._item.variants.map((v) {
          final isSelected = _selectedVariant?.id == v.id;
          final price = _item.basePrice + v.priceAdjustment;
          return GestureDetector(
            onTap: () => setState(() => _selectedVariant = v),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color:
                        isSelected ? AppColors.primary : Colors.grey.shade200,
                    width: isSelected ? 2 : 1),
              ),
              child: Row(children: [
                // Radio
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: isSelected
                              ? AppColors.primary
                              : Colors.grey.shade400,
                          width: 2)),
                  child: isSelected
                      ? Center(
                          child: Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppColors.primary)))
                      : null,
                ),
                const SizedBox(width: 12),
                Text(v.name,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight:
                            isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: AppColors.textPrimary)),
                const Spacer(),
                Text(
                    '₹${price.toStringAsFixed(price.truncateToDouble() == price ? 0 : 2)}',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary)),
              ]),
            ),
          );
        }),
      ]),
    );
  }

  // ── Add-ons ───────────────────────────────────────────────────────

  Widget _buildAddons() {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Extra Toppings',
            style: GoogleFonts.plusJakartaSans(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary)),
        const SizedBox(height: 10),
        ..._item.addons.map((addon) {
          final isChecked = _selectedAddonIds.contains(addon.id);
          return GestureDetector(
            onTap: () => setState(() {
              if (isChecked) {
                _selectedAddonIds.remove(addon.id);
              } else {
                _selectedAddonIds.add(addon.id);
              }
            }),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: isChecked ? AppColors.primary : Colors.white,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                        color: isChecked
                            ? AppColors.primary
                            : Colors.grey.shade400,
                        width: 1.5),
                  ),
                  child: isChecked
                      ? const Icon(Icons.check_rounded,
                          size: 16, color: Colors.white)
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(addon.name,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 14, color: AppColors.textPrimary))),
                Text(
                    '+₹${addon.price.toStringAsFixed(addon.price.truncateToDouble() == addon.price ? 0 : 2)}',
                    style: GoogleFonts.manrope(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade600)),
              ]),
            ),
          );
        }),
      ]),
    );
  }

  // ── Bottom Bar ────────────────────────────────────────────────────

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      decoration: BoxDecoration(color: Colors.white, boxShadow: [
        BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, -2))
      ]),
      child: Row(children: [
        // Quantity stepper
        Container(
          decoration: BoxDecoration(
              color: AppColors.neutral,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200)),
          child: Row(children: [
            _stepperBtn(Icons.remove_rounded, () {
              if (_quantity > 1) setState(() => _quantity--);
            }),
            SizedBox(
              width: 32,
              child: Center(
                  child: Text('$_quantity',
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary))),
            ),
            _stepperBtn(Icons.add_rounded, () => setState(() => _quantity++)),
          ]),
        ),
        const SizedBox(width: 14),
        // Add to Cart button
        Expanded(
          child: SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _isOOS ? null : () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    _isOOS ? Colors.grey.shade400 : AppColors.primary,
                disabledBackgroundColor: Colors.grey.shade300,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                elevation: 0,
              ),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(
                  _isOOS ? 'Currently Unavailable' : 'Add to Cart',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white),
                ),
                if (!_isOOS) ...[
                  const SizedBox(width: 8),
                  Text(
                    '₹${_totalPrice.toStringAsFixed(_totalPrice.truncateToDouble() == _totalPrice ? 0 : 2)}',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: Colors.white),
                  ),
                ],
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _stepperBtn(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, size: 20, color: AppColors.textPrimary)),
    );
  }
}
