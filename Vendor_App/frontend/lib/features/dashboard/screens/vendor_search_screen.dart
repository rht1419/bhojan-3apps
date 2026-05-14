import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';

class VendorSearchScreen extends StatefulWidget {
  const VendorSearchScreen({super.key});

  @override
  State<VendorSearchScreen> createState() => _VendorSearchScreenState();
}

class _VendorSearchScreenState extends State<VendorSearchScreen> {
  final _controller = TextEditingController();

  final List<Map<String, String>> _items = const [
    {'title': 'Masala Dosa', 'meta': 'Menu Item'},
    {'title': 'Filter Coffee', 'meta': 'Menu Item'},
    {'title': 'Paneer Butter Masala', 'meta': 'Menu Item'},
    {'title': 'Order #1042', 'meta': 'Order'},
    {'title': 'Order #1041', 'meta': 'Order'},
    {'title': 'Today Payout', 'meta': 'Finance'},
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _controller.text.trim().toLowerCase();
    final results = query.isEmpty
        ? _items
        : _items.where((e) => e['title']!.toLowerCase().contains(query)).toList();

    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.textPrimary,
        title: Text(
          'Search',
          style: AppTextStyles.headlineSmall.copyWith(color: Colors.white),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _controller,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search menu, orders, payouts...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _controller.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close),
                      ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: results.isEmpty
                  ? const Center(child: Text('No results found'))
                  : ListView.separated(
                      itemBuilder: (_, i) => ListTile(
                        tileColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        title: Text(results[i]['title']!, style: AppTextStyles.bodyLarge),
                        subtitle: Text(results[i]['meta']!, style: AppTextStyles.labelMedium),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemCount: results.length,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

