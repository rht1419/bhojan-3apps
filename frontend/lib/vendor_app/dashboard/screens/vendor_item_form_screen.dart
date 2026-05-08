import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../features/discovery/models/vendor_menu_model.dart';
import '../../../features/discovery/models/mock_discovery_data.dart';
import '../../menu/providers/vendor_menu_provider.dart';

class VendorItemFormScreen extends ConsumerStatefulWidget {
  final String? itemId; // If null, create mode; else edit mode

  const VendorItemFormScreen({super.key, this.itemId});

  @override
  ConsumerState<VendorItemFormScreen> createState() => _VendorItemFormScreenState();
}

class _VendorItemFormScreenState extends ConsumerState<VendorItemFormScreen> {
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUploading = false;

  // Form State
  String? _imageUrl;
  Uint8List? _selectedImageBytes;
  late TextEditingController _imageUrlCtrl;
  late TextEditingController _nameCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _descCtrl;
  
  String? _selectedCategoryId;
  List<MenuCategoryModel> _availableCategories = [];
  
  String _foodType = 'VEG';
  
  // Nutrition
  late TextEditingController _caloriesCtrl;
  late TextEditingController _proteinCtrl;
  int _spiceLevel = 0;
  bool _isHealthy = false;
  
  // Variants & Addons
  List<ItemVariantModel> _variants = [];
  List<ItemAddonModel> _addons = [];

  Future<void> _fetchCategories() async {
    final svc = ref.read(vendorMenuApiProvider);
    final List<Map<String, dynamic>> categoriesJson = await svc.getCategories();
    setState(() {
      _availableCategories = categoriesJson.map((c) => MenuCategoryModel.fromJson(c)).toList();
    });
  }

  void _createNewCategory() async {
    final catNameCtrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('New Category', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold)),
        content: TextField(
          controller: catNameCtrl,
          decoration: const InputDecoration(hintText: 'e.g. Beverages', border: OutlineInputBorder()),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.pop(ctx, catNameCtrl.text.trim()),
            child: const Text('Create', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (name != null && name.isNotEmpty && mounted) {
      setState(() => _isSaving = true);
      try {
        final svc = ref.read(vendorMenuApiProvider);
        await svc.createCategory(name);
        await _fetchCategories();
        
        final newCat = _availableCategories.where((c) => c.name == name).lastOrNull;
        if (newCat != null) {
          setState(() => _selectedCategoryId = newCat.id);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to create category: $e'), backgroundColor: AppColors.error),
          );
        }
      } finally {
        if (mounted) setState(() => _isSaving = false);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _priceCtrl = TextEditingController();
    _descCtrl = TextEditingController();
    _caloriesCtrl = TextEditingController();
    _proteinCtrl = TextEditingController();
    _imageUrlCtrl = TextEditingController();

    _loadData();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _descCtrl.dispose();
    _caloriesCtrl.dispose();
    _proteinCtrl.dispose();
    _imageUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    
    try {
      final svc = ref.read(vendorMenuApiProvider);
      
      final List<Map<String, dynamic>> categoriesJson = await svc.getCategories();
      final List<Map<String, dynamic>> itemsJson = await svc.getItems();
      
      // Build the available categories correctly handling the JSON structures
      // The menu model expects categories to have an items list, but we can just map the categories directly.
      _availableCategories = categoriesJson.map((c) => MenuCategoryModel.fromJson(c)).toList();
      
      // Load items into categories just like the mock data does
      _availableCategories = _availableCategories.map((cat) {
        final catItems = itemsJson
            .where((i) => i['category_id'] == cat.id)
            .map((i) => MenuItemModel.fromJson(i))
            .toList();
        return cat.copyWith(items: catItems, itemCount: catItems.length);
      }).toList();

      if (_availableCategories.isNotEmpty) {
        _selectedCategoryId = _availableCategories.first.id;
      }

      if (widget.itemId != null) {
        // Edit Mode: Find item
        MenuItemModel? itemToEdit;
        for (final item in itemsJson) {
          if (item['id'] == widget.itemId) {
             itemToEdit = MenuItemModel.fromJson(item);
             _selectedCategoryId = item['category_id'];
             break;
          }
        }

        if (itemToEdit != null) {
          _imageUrl = itemToEdit.imageUrl;
          _imageUrlCtrl.text = itemToEdit.imageUrl ?? '';
          _nameCtrl.text = itemToEdit.name;
          _priceCtrl.text = itemToEdit.basePrice.toString();
          _descCtrl.text = itemToEdit.description ?? '';
          _foodType = itemToEdit.foodType;
          
          if (itemToEdit.attributes != null) {
            _caloriesCtrl.text = itemToEdit.attributes!.caloriesKcal?.toString() ?? '';
            _proteinCtrl.text = itemToEdit.attributes!.proteinG?.toString() ?? '';
            _spiceLevel = itemToEdit.attributes!.spiceLevel ?? 0;
            _isHealthy = itemToEdit.attributes!.isHealthy ?? false;
          }
          
          _variants = List.from(itemToEdit.variants);
          _addons = List.from(itemToEdit.addons);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load menu data: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _saveItem() async {
    if (!_formKey.currentState!.validate()) return;
    
    if (_selectedCategoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a category'), backgroundColor: AppColors.error),
      );
      return;
    }

    setState(() => _isSaving = true);
    final svc = ref.read(vendorMenuApiProvider);

    try {
      final data = <String, dynamic>{
        "name": _nameCtrl.text.trim(),
        "category_id": _selectedCategoryId,
        "base_price": double.tryParse(_priceCtrl.text) ?? 0,
        "food_type": _foodType,
      };
      final desc = _descCtrl.text.trim();
      if (desc.isNotEmpty) {
        data["description"] = desc;
      }

      // URL field takes priority; local file picker is preview-only (no upload API yet)
      final enteredUrl = _imageUrlCtrl.text.trim();
      if (enteredUrl.isNotEmpty) {
        data["image_url"] = enteredUrl;
      } else if (_imageUrl != null && _selectedImageBytes == null) {
        data["image_url"] = _imageUrl;
      }

      if (_variants.isNotEmpty) {
        data['variants'] = _variants.map((v) => <String, dynamic>{
          'name': v.name,
          'price_delta': v.priceAdjustment,
        }).toList();
      } else {
        data['variants'] = <Map<String, dynamic>>[];
      }

      // Add Nutrition Attributes
      final attributes = <String, dynamic>{
        "spice_level": _spiceLevel,
        "is_healthy": _isHealthy,
      };
      if (_caloriesCtrl.text.isNotEmpty) {
        attributes["calories_kcal"] = int.tryParse(_caloriesCtrl.text) ?? 0;
      }
      if (_proteinCtrl.text.isNotEmpty) {
        attributes["protein_g"] = int.tryParse(_proteinCtrl.text) ?? 0;
      }
      data["attributes"] = attributes;

      if (widget.itemId == null) {
        await svc.createItem(data);
      } else {
        await svc.updateItem(widget.itemId!, data);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.itemId == null ? 'Item created successfully' : 'Item updated successfully'),
            backgroundColor: AppColors.primary,
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _deleteItem() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text('Delete Item?', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold)),
        content: Text('Are you sure you want to delete "${_nameCtrl.text}"? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogCtx).pop(false), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      setState(() => _isSaving = true);
      final svc = ref.read(vendorMenuApiProvider);
      try {
        await svc.deleteItem(widget.itemId!);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Item deleted'), backgroundColor: AppColors.primary),
          );
          context.pop();
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error),
          );
        }
      } finally {
        if (mounted) setState(() => _isSaving = false);
      }
    }
  }

  Color _foodTypeColor(String type) {
    switch (type) {
      case 'VEG': return const Color(0xFF388E3C);
      case 'NON_VEG': return Colors.red.shade700;
      case 'VEGAN': return Colors.purple.shade600;
      case 'JAIN': return Colors.orange.shade700;
      default: return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        title: Text(widget.itemId == null ? 'New Item' : 'Edit Item', 
            style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => context.pop(),
        ),
      ),
      body: _isLoading 
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildImageSection(),
                    const SizedBox(height: 24),
                    _buildBasicInfoSection(),
                    const SizedBox(height: 24),
                    _buildNutritionSection(),
                    const SizedBox(height: 24),
                    _buildVariantsSection(),
                    const SizedBox(height: 24),
                    _buildAddonsSection(),
                    const SizedBox(height: 100), // Padding for bottom bar
                  ],
                ),
              ),
            ),
      bottomSheet: _isLoading ? null : _buildBottomBar(),
    );
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    try {
      final XFile? image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (image == null) return;

      final bytes = await image.readAsBytes();
      setState(() {
        _selectedImageBytes = bytes;
        _isUploading = true;
      });

      // Upload immediately to Supabase Storage
      final svc = ref.read(vendorMenuApiProvider);
      final ext = image.name.endsWith('.png') ? 'png' : 'jpg';
      final url = await svc.uploadMenuImage(bytes, 'menu_${DateTime.now().millisecondsSinceEpoch}.$ext');

      setState(() {
        _imageUrlCtrl.text = url;
        _isUploading = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image uploaded successfully'), backgroundColor: AppColors.primary),
        );
      }
    } catch (e) {
      setState(() => _isUploading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $e'), backgroundColor: AppColors.error),
        );
      }
    }
  }

  Widget _buildImageSection() {
    // Determine what to preview: URL field > local bytes > existing imageUrl
    final urlEntered = _imageUrlCtrl.text.trim();
    DecorationImage? decorationImage;
    if (urlEntered.isNotEmpty) {
      decorationImage = DecorationImage(image: NetworkImage(urlEntered), fit: BoxFit.cover);
    } else if (_selectedImageBytes != null) {
      decorationImage = DecorationImage(image: MemoryImage(_selectedImageBytes!), fit: BoxFit.cover);
    } else if (_imageUrl != null && _imageUrl!.startsWith('http')) {
      decorationImage = DecorationImage(image: NetworkImage(_imageUrl!), fit: BoxFit.cover);
    }

    final hasImage = decorationImage != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Item Image', style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
        const SizedBox(height: 12),

        // Image preview
        Container(
          height: 160,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade300),
            image: decorationImage,
          ),
          child: !hasImage
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.image_outlined, size: 40, color: Colors.grey.shade400),
                    const SizedBox(height: 8),
                    Text('No image selected', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500)),
                  ],
                )
              : null,
        ),

        const SizedBox(height: 12),

        // URL input
        TextFormField(
          controller: _imageUrlCtrl,
          decoration: _inputDecoration('Image URL', 'https://...').copyWith(
            prefixIcon: const Icon(Icons.link, color: AppColors.primary),
            suffixIcon: _imageUrlCtrl.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 18),
                    onPressed: () => setState(() { _imageUrlCtrl.clear(); _imageUrl = null; _selectedImageBytes = null; }),
                  )
                : null,
          ),
          onChanged: (_) => setState(() {}),
          keyboardType: TextInputType.url,
        ),

        const SizedBox(height: 8),

        // Divider with OR
        Row(
          children: [
            Expanded(child: Divider(color: Colors.grey.shade300)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('OR', style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade500)),
            ),
            Expanded(child: Divider(color: Colors.grey.shade300)),
          ],
        ),

        const SizedBox(height: 8),

        // Pick from gallery button
        OutlinedButton.icon(
          onPressed: _isUploading ? null : _pickImage,
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: Colors.grey.shade300),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            minimumSize: const Size(double.infinity, 48),
          ),
          icon: _isUploading
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
              : const Icon(Icons.photo_library_outlined, color: AppColors.primary),
          label: Text(
            _isUploading ? 'Uploading...' : 'Pick from Gallery',
            style: AppTextStyles.labelMedium.copyWith(color: AppColors.primary),
          ),
        ),
      ],
    );
  }

  Widget _buildBasicInfoSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Basic Info', style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          const SizedBox(height: 20),
          
          // Name
          TextFormField(
            controller: _nameCtrl,
            decoration: _inputDecoration('Item Name', 'e.g. Signature Harvest Bowl'),
            validator: (v) => v?.trim().isEmpty == true ? 'Required' : null,
            maxLength: 100,
          ),
          const SizedBox(height: 16),
          
          // Category
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _selectedCategoryId,
                  decoration: _inputDecoration('Category', ''),
                  items: _availableCategories.map((cat) => DropdownMenuItem(value: cat.id, child: Text(cat.name))).toList(),
                  onChanged: (v) => setState(() => _selectedCategoryId = v),
                  validator: (v) => v == null ? 'Required' : null,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: IconButton(
                  icon: const Icon(Icons.add, color: AppColors.primary),
                  tooltip: 'Create New Category',
                  onPressed: _createNewCategory,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          
          // Base Price
          TextFormField(
            controller: _priceCtrl,
            decoration: _inputDecoration('Base Price (₹)', '0.00').copyWith(prefixText: '₹ '),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
            validator: (v) {
              if (v?.trim().isEmpty == true) return 'Required';
              if (double.tryParse(v!) == null || double.parse(v) < 1) return 'Min ₹1';
              return null;
            },
          ),
          const SizedBox(height: 20),
          
          // Description
          TextFormField(
            controller: _descCtrl,
            decoration: _inputDecoration('Description (Optional)', 'Describe the dish...'),
            maxLines: 3,
            maxLength: 500,
          ),
          const SizedBox(height: 16),

          // Food Type
          Text('Food Type', style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade700)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: ['VEG', 'NON_VEG', 'VEGAN', 'JAIN'].map((type) {
              final isSelected = _foodType == type;
              final label = type == 'NON_VEG' ? 'NON-VEG' : type;
              return ChoiceChip(
                label: Text(label),
                selected: isSelected,
                onSelected: (selected) {
                  if (selected) setState(() => _foodType = type);
                },
                selectedColor: _foodTypeColor(type).withValues(alpha: 0.1),
                backgroundColor: Colors.white,
                labelStyle: TextStyle(
                  color: isSelected ? _foodTypeColor(type) : Colors.grey.shade600,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: isSelected ? _foodTypeColor(type) : Colors.grey.shade300),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildNutritionSection() {
    return _buildCollapsibleSection(
      title: 'Nutrition Info (Optional)',
      icon: Icons.monitor_weight_outlined,
      children: [
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _caloriesCtrl,
                decoration: _inputDecoration('Calories (kcal)', 'e.g. 450'),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: TextFormField(
                controller: _proteinCtrl,
                decoration: _inputDecoration('Protein (g)', 'e.g. 25'),
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        
        Text('Spice Level: $_spiceLevel', style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade700)),
        Slider(
          value: _spiceLevel.toDouble(),
          min: 0,
          max: 3,
          divisions: 3,
          activeColor: Colors.orange.shade700,
          onChanged: (v) => setState(() => _spiceLevel = v.toInt()),
          label: ['Mild', 'Medium', 'Hot', 'Extra Hot'][_spiceLevel],
        ),
        const SizedBox(height: 8),
        
        SwitchListTile.adaptive(
          title: Text('Mark as Healthy', style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade700)),
          contentPadding: EdgeInsets.zero,
          value: _isHealthy,
          activeColor: Colors.green.shade600,
          onChanged: (v) => setState(() => _isHealthy = v),
        ),
      ],
    );
  }

  Widget _buildVariantsSection() {
    return _buildCollapsibleSection(
      title: 'Variants',
      icon: Icons.layers_outlined,
      action: TextButton.icon(
        onPressed: () {
          setState(() {
            _variants.add(ItemVariantModel(
              id: 'var-${DateTime.now().millisecondsSinceEpoch}', 
              name: '', 
              priceAdjustment: 0,
            ));
          });
        },
        icon: const Icon(Icons.add, size: 16),
        label: const Text('Add'),
      ),
      children: [
        if (_variants.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('No variants added. E.g. Half / Full sizes.', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500)),
          )
        else
          ..._variants.asMap().entries.map((entry) {
            final idx = entry.key;
            final variant = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      initialValue: variant.name,
                      decoration: _inputDecoration('Name', 'e.g. Full'),
                      onChanged: (v) => _variants[idx] = ItemVariantModel(id: _variants[idx].id, name: v, priceAdjustment: _variants[idx].priceAdjustment),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      initialValue: variant.priceAdjustment.toString(),
                      decoration: _inputDecoration('Price (+₹)', '0'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
                      onChanged: (v) => _variants[idx] = ItemVariantModel(id: _variants[idx].id, name: _variants[idx].name, priceAdjustment: double.tryParse(v) ?? 0),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_outline, color: Colors.red.shade400),
                    onPressed: () => setState(() => _variants.removeAt(idx)),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildAddonsSection() {
    return _buildCollapsibleSection(
      title: 'Add-ons',
      icon: Icons.extension_outlined,
      action: TextButton.icon(
        onPressed: () {
          setState(() {
            _addons.add(ItemAddonModel(
              id: 'add-${DateTime.now().millisecondsSinceEpoch}', 
              name: '', 
              price: 0,
            ));
          });
        },
        icon: const Icon(Icons.add, size: 16),
        label: const Text('Add'),
      ),
      children: [
        if (_addons.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('No add-ons added. E.g. Extra Cheese.', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500)),
          )
        else
          ..._addons.asMap().entries.map((entry) {
            final idx = entry.key;
            final addon = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      initialValue: addon.name,
                      decoration: _inputDecoration('Name', 'e.g. Extra Cheese'),
                      onChanged: (v) => _addons[idx] = ItemAddonModel(id: addon.id, name: v, price: addon.price),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      initialValue: addon.price.toString(),
                      decoration: _inputDecoration('Price (₹)', '0'),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))],
                      onChanged: (v) => _addons[idx] = ItemAddonModel(id: addon.id, name: addon.name, price: double.tryParse(v) ?? 0),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.delete_outline, color: Colors.red.shade400),
                    onPressed: () => setState(() => _addons.removeAt(idx)),
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildCollapsibleSection({required String title, required IconData icon, required List<Widget> children, Widget? action}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: false,
          iconColor: AppColors.primary,
          collapsedIconColor: Colors.grey.shade500,
          title: Row(
            children: [
              Icon(icon, size: 20, color: Colors.grey.shade600),
              const SizedBox(width: 12),
              Text(title, style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              if (action != null) const Spacer(),
              if (action != null) action,
            ],
          ),
          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 10, offset: const Offset(0, -5))],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.itemId != null) ...[
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: _isSaving ? null : _deleteItem,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.red.shade600),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: Icon(Icons.delete_outline, color: Colors.red.shade600),
                  label: Text('Delete Item', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold, color: Colors.red.shade600)),
                ),
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton.icon(
                onPressed: (_isSaving || _isUploading) ? null : _saveItem,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                icon: _isSaving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.save_outlined, color: Colors.white),
                label: Text(_isSaving ? 'Saving...' : 'Save Item', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, String hint) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600),
      hintStyle: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade400),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.primary, width: 2)),
      errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.error)),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    );
  }
}
