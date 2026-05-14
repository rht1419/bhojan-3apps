import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/bhojan_buttons.dart';
import '../../../../core/widgets/bhojan_quantity_stepper.dart';
import '../models/cart_model.dart';
import '../providers/cart_provider.dart';

class ItemDetailSheet extends ConsumerStatefulWidget {
  final CartItem? initialItem; // If null, Add mode; else Edit mode
  final String? menuId;
  final String? itemName;
  final double? itemBasePrice;
  final bool isVeg;
  final List<Variant> availableVariants;
  final List<AddOn> availableAddOns;
  // Required for real add-to-cart API calls
  final String? vendorId;
  final String? tenantId;

  const ItemDetailSheet({
    super.key,
    this.initialItem,
    this.menuId,
    this.itemName,
    this.itemBasePrice,
    this.isVeg = true,
    this.availableVariants = const [],
    this.availableAddOns = const [],
    this.vendorId,
    this.tenantId,
  });

  @override
  ConsumerState<ItemDetailSheet> createState() => _ItemDetailSheetState();
}

class _ItemDetailSheetState extends ConsumerState<ItemDetailSheet> {
  late int _quantity;
  Variant? _selectedVariant;
  late Set<String> _selectedAddOnIds;
  late TextEditingController _notesController;
  bool _isOutOfStock = false; // Mocking OOS state
  bool _isSubmitting = false;
  static final RegExp _uuidRx = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-5][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
  );

  @override
  void initState() {
    super.initState();
    if (widget.initialItem != null) {
      _quantity = widget.initialItem!.quantity;
      _selectedVariant = widget.initialItem!.selectedVariant;
      _selectedAddOnIds = widget.initialItem!.selectedAddOns.map((e) => e.id).toSet();
      _notesController = TextEditingController(text: widget.initialItem!.instructions);
    } else {
      _quantity = 1;
      _selectedVariant = widget.availableVariants.isNotEmpty ? widget.availableVariants.first : null;
      _selectedAddOnIds = {};
      _notesController = TextEditingController();
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  double get _currentUnitPrice {
    double base = widget.initialItem?.basePrice ?? widget.itemBasePrice ?? 0.0;
    if (_selectedVariant != null) {
      base = _selectedVariant!.price;
    }
    
    final addOns = widget.initialItem != null 
        ? widget.availableAddOns // In real app, fetch from item details
        : widget.availableAddOns;

    for (final addOn in addOns) {
      if (_selectedAddOnIds.contains(addOn.id)) {
        base += addOn.price;
      }
    }
    return base;
  }

  double get _currentTotalPrice => _currentUnitPrice * _quantity;

  bool get _canSubmit {
    if (_isOutOfStock) return false;
    if (widget.availableVariants.isNotEmpty && _selectedVariant == null) return false;
    return true;
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    if (_isSubmitting) return;

    final addOnsList = widget.availableAddOns
        .where((a) => _selectedAddOnIds.contains(a.id))
        .toList();
    setState(() => _isSubmitting = true);

    if (widget.initialItem != null) {
      // Edit mode — update quantity (and notes via the real API)
      await ref.read(cartProvider.notifier).updateQuantity(
        widget.initialItem!.id,
        _quantity,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
      return;
    } else {
      // Add mode — call real API when vendorId/tenantId are available
      final vid = widget.vendorId;
      final tid = widget.tenantId;
      if (vid == null || tid == null || tid.isEmpty || widget.menuId == null) {
        if (mounted) {
          setState(() => _isSubmitting = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Unable to add item. Please retry.')),
          );
        }
        return;
      }

      // CART-02 guard: one active vendor cart at a time.
      final existingCart = ref.read(cartProvider).value;
      if (existingCart != null &&
          existingCart.items.isNotEmpty &&
          existingCart.vendorId != vid) {
        final shouldReplace = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Replace existing cart?'),
                content: Text(
                  'Your cart has items from ${existingCart.vendorName}. '
                  'Do you want to clear it and add this item instead?',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const Text('Replace cart'),
                  ),
                ],
              ),
            ) ??
            false;
        if (!shouldReplace) {
          if (mounted) setState(() => _isSubmitting = false);
          return;
        }
        await ref.read(cartProvider.notifier).clearCart();
      }

      final safeVariantId =
          (_selectedVariant != null && _uuidRx.hasMatch(_selectedVariant!.id))
              ? _selectedVariant!.id
              : null;
      final safeAddonIds = addOnsList
          .map((a) => a.id)
          .where((id) => _uuidRx.hasMatch(id))
          .toList();
      final error = await ref.read(cartProvider.notifier).addItem(
        vendorId: vid,
        tenantId: tid,
        menuItemId: widget.menuId!,
        variantId: safeVariantId,
        addonIds: safeAddonIds,
        quantity: _quantity,
        notes: _notesController.text.isNotEmpty ? _notesController.text : null,
      );
      if (!mounted) return;
      if (error == null) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.initialItem?.name ?? widget.itemName ?? 'Item Details';
    final buttonLabel = widget.initialItem != null
        ? 'Update Item ₹${_currentTotalPrice.toStringAsFixed(2)}'
        : 'Add to Cart ₹${_currentTotalPrice.toStringAsFixed(2)}';

    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              // Drag handle
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12, bottom: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SizedBox(width: 24), // Spacer
                    Text('Item Details', style: AppTextStyles.headlineSmall),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(16.0),
                  children: [
                    // Hero block
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration: BoxDecoration(
                            color: AppColors.neutral,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.fastfood, color: Colors.grey),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(title, style: AppTextStyles.headlineMedium.copyWith(fontSize: 18)),
                              const SizedBox(height: 4),
                              Text('₹${(widget.initialItem?.basePrice ?? widget.itemBasePrice ?? 0).toStringAsFixed(2)} base', style: AppTextStyles.bodyMedium),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Variants
                    if (widget.availableVariants.isNotEmpty) ...[
                      Text('Choose a variant', style: AppTextStyles.headlineSmall.copyWith(fontSize: 16)),
                      const SizedBox(height: 8),
                      ...widget.availableVariants.map((variant) {
                        return RadioListTile<Variant>(
                          title: Text(variant.name, style: AppTextStyles.bodyLarge),
                          subtitle: Text('₹${variant.price.toStringAsFixed(2)}', style: AppTextStyles.bodyMedium),
                          value: variant,
                          groupValue: _selectedVariant,
                          activeColor: AppColors.primary,
                          contentPadding: EdgeInsets.zero,
                          onChanged: (val) {
                            setState(() {
                              _selectedVariant = val;
                            });
                          },
                        );
                      }),
                      const SizedBox(height: 16),
                    ],

                    // Add-ons
                    if (widget.availableAddOns.isNotEmpty) ...[
                      Text('Add extras', style: AppTextStyles.headlineSmall.copyWith(fontSize: 16)),
                      const SizedBox(height: 8),
                      ...widget.availableAddOns.map((addOn) {
                        return CheckboxListTile(
                          title: Text(addOn.name, style: AppTextStyles.bodyLarge),
                          subtitle: Text('+₹${addOn.price.toStringAsFixed(2)}', style: AppTextStyles.bodyMedium),
                          value: _selectedAddOnIds.contains(addOn.id),
                          activeColor: AppColors.primary,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (val) {
                            setState(() {
                              if (val == true) {
                                _selectedAddOnIds.add(addOn.id);
                              } else {
                                _selectedAddOnIds.remove(addOn.id);
                              }
                            });
                          },
                        );
                      }),
                      const SizedBox(height: 16),
                    ],

                    // Notes
                    Text('Special Instructions', style: AppTextStyles.headlineSmall.copyWith(fontSize: 16)),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _notesController,
                      decoration: InputDecoration(
                        hintText: 'Any special instruction?',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.all(12),
                      ),
                      maxLines: 2,
                    ),
                    const SizedBox(height: 24),

                    // OOS Warning
                    if (_isOutOfStock)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16.0),
                        child: Text(
                          'Item currently unavailable',
                          style: AppTextStyles.labelLarge.copyWith(color: AppColors.error),
                        ),
                      ),

                    // Quantity and Submit
                    Row(
                      children: [
                        BhojanQuantityStepper(
                          quantity: _quantity,
                          onIncrement: () => setState(() => _quantity++),
                          onDecrement: () {
                            if (_quantity > 1) setState(() => _quantity--);
                          },
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: BhojanPrimaryButton(
                            text: _isSubmitting ? 'Adding...' : buttonLabel,
                            onPressed: (_canSubmit && !_isSubmitting) ? _submit : null,
                          ),
                        ),
                      ],
                    ),
                    // Safe area bottom padding
                    SizedBox(height: MediaQuery.of(context).padding.bottom + 16),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
