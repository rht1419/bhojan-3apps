import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../models/user_rating_model.dart';
import '../services/discovery_service.dart';

class MyReviewsScreen extends ConsumerStatefulWidget {
  const MyReviewsScreen({super.key});

  @override
  ConsumerState<MyReviewsScreen> createState() => _MyReviewsScreenState();
}

class _MyReviewsScreenState extends ConsumerState<MyReviewsScreen> {
  List<UserRatingModel> _rows = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final rows = await ref.read(discoveryServiceProvider).getMyRatings();
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _show('Unable to load reviews');
    }
  }

  Future<void> _edit(UserRatingModel row) async {
    var rating = row.rating;
    final reviewController = TextEditingController(text: row.review ?? '');
    final didSave = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Edit review',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (idx) {
                  final star = idx + 1;
                  return IconButton(
                    onPressed: () => setSheet(() => rating = star),
                    icon: Icon(
                      rating >= star ? Icons.star : Icons.star_border,
                      color: rating >= star ? Colors.amber : Colors.grey,
                    ),
                  );
                }),
              ),
              TextField(
                controller: reviewController,
                maxLines: 4,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Review',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (didSave != true) return;
    try {
      await ref.read(discoveryServiceProvider).updateOrderRating(
            orderId: row.orderId,
            rating: rating,
            review: reviewController.text.trim().isEmpty
                ? null
                : reviewController.text.trim(),
          );
      await _load();
      if (!mounted) return;
      _show('Review updated');
    } catch (_) {
      if (!mounted) return;
      _show('Unable to update review');
    } finally {
      reviewController.dispose();
    }
  }

  void _show(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
          onPressed: () => context.pop(),
        ),
        title: Text(
          'My reviews',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.primary,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _rows.isEmpty
              ? Center(
                  child: Text(
                    'No reviews yet',
                    style: GoogleFonts.manrope(color: Colors.grey.shade600),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemBuilder: (_, i) {
                      final row = _rows[i];
                      return Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.all(12),
                          title: Text(
                            row.vendorName,
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 6),
                              Text('Order: ${row.orderId}'),
                              const SizedBox(height: 6),
                              Row(
                                children: List.generate(
                                  5,
                                  (idx) => Icon(
                                    row.rating >= idx + 1
                                        ? Icons.star
                                        : Icons.star_border,
                                    size: 16,
                                    color: row.rating >= idx + 1
                                        ? Colors.amber
                                        : Colors.grey,
                                  ),
                                ),
                              ),
                              if ((row.review ?? '').isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(row.review!),
                              ],
                            ],
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _edit(row),
                          ),
                        ),
                      );
                    },
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemCount: _rows.length,
                  ),
                ),
    );
  }
}
