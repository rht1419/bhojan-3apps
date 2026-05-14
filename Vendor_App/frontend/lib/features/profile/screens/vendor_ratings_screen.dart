import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/api_datetime.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../menu/providers/vendor_menu_provider.dart';

class ReviewModel {
  final String id;
  final String authorName;
  final int rating;
  final String text;
  final DateTime date;

  ReviewModel({
    required this.id,
    required this.authorName,
    required this.rating,
    required this.text,
    required this.date,
  });
}

class VendorRatingsScreen extends ConsumerStatefulWidget {
  const VendorRatingsScreen({super.key});

  @override
  ConsumerState<VendorRatingsScreen> createState() => _VendorRatingsScreenState();
}

class _VendorRatingsScreenState extends ConsumerState<VendorRatingsScreen> {
  bool _isLoading = true;
  bool _isLoadingMore = false;
  int _currentPage = 1;
  bool _hasMoreReviews = true;

  double _averageRating = 0.0;
  int _totalReviews = 0;
  Map<int, int> _ratingDistribution = {5: 0, 4: 0, 3: 0, 2: 0, 1: 0};

  List<ReviewModel> _reviews = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    _currentPage = 1;
    _hasMoreReviews = true;

    try {
      final svc = ref.read(vendorMenuApiProvider);
      final summary = await svc.getRatingSummary();
      
      _averageRating = (summary['avg_rating'] as num?)?.toDouble() ?? 0.0;
      _totalReviews = (summary['total_ratings'] as num?)?.toInt() ?? 0;
      
      if (summary['breakdown'] is Map) {
         final dist = summary['breakdown'] as Map;
         _ratingDistribution = {
           5: (dist['5'] as num?)?.toInt() ?? 0,
           4: (dist['4'] as num?)?.toInt() ?? 0,
           3: (dist['3'] as num?)?.toInt() ?? 0,
           2: (dist['2'] as num?)?.toInt() ?? 0,
           1: (dist['1'] as num?)?.toInt() ?? 0,
         };
      }

      final revs = await svc.getReviews(page: _currentPage);
      _reviews = revs.map(_parseReview).toList();
      _hasMoreReviews = revs.length == 10; // backend REVIEWS_PAGE_SIZE = 10
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load ratings: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMoreReviews) return;
    setState(() => _isLoadingMore = true);
    _currentPage++;
    try {
       final svc = ref.read(vendorMenuApiProvider);
       final revs = await svc.getReviews(page: _currentPage);
       if (revs.isEmpty) {
         _hasMoreReviews = false;
       } else {
         _reviews.addAll(revs.map(_parseReview));
         _hasMoreReviews = revs.length == 10; // backend REVIEWS_PAGE_SIZE = 10
       }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load more reviews: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  ReviewModel _parseReview(Map<String, dynamic> data) {
     return ReviewModel(
       id: data['rating_id']?.toString() ?? data['id']?.toString() ?? '',
       authorName: data['user_name']?.toString() ?? 'Anonymous',
       rating: (data['rating'] as num?)?.toInt() ?? 5,
       text: data['review']?.toString() ?? '',
       date: data['created_at'] != null
           ? (tryParseApiDateTimeToLocal(data['created_at'].toString()) ??
               DateTime.now())
           : DateTime.now(),
     );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.neutral,
        elevation: 0,
        centerTitle: true,
        title: Text('Ratings & Reviews', style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : RefreshIndicator(
              onRefresh: _loadData,
              color: AppColors.primary,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Manage customer feedback and monitor your overall rating performance.',
                      style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 24),
                    _buildSummaryCard(),
                    const SizedBox(height: 16),
                    _buildDistributionCard(),
                    const SizedBox(height: 16),
                    _buildReviewsCard(),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildSummaryCard() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(_averageRating.toStringAsFixed(1), style: GoogleFonts.plusJakartaSans(fontSize: 48, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
              const SizedBox(width: 8),
              Icon(Icons.star_border_rounded, size: 36, color: AppColors.primary),
            ],
          ),
          const SizedBox(height: 8),
          Text('$_totalReviews reviews', style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(5, (index) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Icon(
                  index < _averageRating.floor() ? Icons.star_rounded : Icons.star_border_rounded,
                  color: AppColors.primary,
                  size: 20,
                ),
              );
            }),
          )
        ],
      ),
    );
  }

  Widget _buildDistributionCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Rating Distribution', style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
          const SizedBox(height: 20),
          for (int i = 5; i >= 1; i--) _buildDistributionRow(i, _ratingDistribution[i] ?? 0),
        ],
      ),
    );
  }

  Widget _buildDistributionRow(int star, int count) {
    final double percentage = _totalReviews == 0 ? 0 : count / _totalReviews;
    
    // Determine color based on star rating
    Color barColor = AppColors.primary;
    if (star == 3) barColor = Colors.greenAccent.shade400;
    if (star == 2) barColor = Colors.orange.shade300;
    if (star == 1) barColor = Colors.red.shade600;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            child: Row(
              children: [
                Text('$star', style: GoogleFonts.manrope(fontWeight: FontWeight.bold, color: Colors.grey.shade700)),
                Icon(Icons.star_border_rounded, size: 14, color: Colors.grey.shade500),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: percentage,
                minHeight: 8,
                backgroundColor: Colors.grey.shade200,
                valueColor: AlwaysStoppedAnimation<Color>(barColor),
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 32,
            child: Text('$count', textAlign: TextAlign.right, style: GoogleFonts.manrope(fontSize: 13, color: Colors.grey.shade700)),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewsCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Recent Reviews', style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                Text('Filter', style: GoogleFonts.manrope(fontWeight: FontWeight.bold, color: AppColors.primary)),
              ],
            ),
          ),
          const Divider(height: 1),
          if (_reviews.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                "No reviews yet. They'll appear here once customers rate you.",
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _reviews.length,
              separatorBuilder: (context, index) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final review = _reviews[index];
                return Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Row(
                            children: List.generate(5, (starIdx) {
                              return Icon(
                                starIdx < review.rating ? Icons.star_border_rounded : Icons.star_border_rounded, // Assuming hollow stars as per image, but active color
                                color: starIdx < review.rating ? AppColors.primary : Colors.grey.shade300,
                                size: 16,
                              );
                            }),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text(review.authorName, style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold, fontSize: 13))),
                          Text(
                            '${_getMonth(review.date.month)} ${review.date.day}, ${review.date.year}',
                            style: GoogleFonts.manrope(fontSize: 12, color: Colors.grey.shade500, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        review.text,
                        style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade700, height: 1.5),
                      ),
                    ],
                  ),
                );
              },
            ),
          if (_reviews.isNotEmpty && _hasMoreReviews) ...[
            const Divider(height: 1),
            TextButton(
              onPressed: _isLoadingMore ? null : _loadMore,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: const RoundedRectangleBorder(borderRadius: BorderRadius.only(bottomLeft: Radius.circular(16), bottomRight: Radius.circular(16))),
              ),
              child: _isLoadingMore 
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text('Load More', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold, color: AppColors.primary)),
            ),
          ]
        ],
      ),
    );
  }

  String _getMonth(int month) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return months[month - 1];
  }
}

