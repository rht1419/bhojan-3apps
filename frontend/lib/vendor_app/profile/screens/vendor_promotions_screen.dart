import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../menu/providers/vendor_menu_provider.dart';

class VendorPromoModel {
  final String id;
  final String title;
  final String imageUrl;
  final String type; // e.g. "Main App Carousel", "Category Header"
  final DateTime startDate;
  final DateTime endDate;
  final int impressions;
  final int clicks;
  final String status; // ACTIVE, ENDING_SOON

  VendorPromoModel({
    required this.id,
    required this.title,
    required this.imageUrl,
    required this.type,
    required this.startDate,
    required this.endDate,
    required this.impressions,
    required this.clicks,
    required this.status,
  });

  double get ctr => impressions == 0 ? 0 : (clicks / impressions) * 100;
}

class VendorPromotionsScreen extends ConsumerStatefulWidget {
  const VendorPromotionsScreen({super.key});

  @override
  ConsumerState<VendorPromotionsScreen> createState() => _VendorPromotionsScreenState();
}

class _VendorPromotionsScreenState extends ConsumerState<VendorPromotionsScreen> {
  bool _isLoading = true;

  List<VendorPromoModel> _promotions = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final res = await ref.read(vendorMenuApiProvider).getPromotions();
      _promotions = res.map((e) {
        String typeLabel = 'Promotion';
        final type = e['type']?.toString();
        if (type == 'VENDOR') typeLabel = 'Vendor Feature';
        if (type == 'MENU_ITEM') typeLabel = 'Dish Promotion';
        if (type == 'MENU_CATEGORY') typeLabel = 'Category Highlight';

        return VendorPromoModel(
          id: e['id']?.toString() ?? '',
          title: e['title']?.toString() ?? '',
          imageUrl: e['image_url']?.toString() ?? '',
          type: typeLabel,
          startDate: e['start_date'] != null ? DateTime.tryParse(e['start_date']) ?? DateTime.now() : DateTime.now(),
          endDate: e['end_date'] != null ? DateTime.tryParse(e['end_date']) ?? DateTime.now() : DateTime.now(),
          impressions: (e['impressions'] as num?)?.toInt() ?? 0,
          clicks: (e['clicks'] as num?)?.toInt() ?? 0,
          status: e['status']?.toString() ?? 'ACTIVE',
        );
      }).toList();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load promotions: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.neutral,
      appBar: AppBar(
        backgroundColor: AppColors.neutral,
        elevation: 0,
        centerTitle: false,
        title: Text('Active Promotions', style: GoogleFonts.plusJakartaSans(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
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
                      'Monitor the performance and reach of your current marketing campaigns across the platform.',
                      style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600, height: 1.5),
                    ),
                    const SizedBox(height: 16),
                    _buildSystemStatus(),
                    const SizedBox(height: 24),
                    _buildOverviewStats(),
                    const SizedBox(height: 32),
                    Text('Active Tenant Banners', style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                    const SizedBox(height: 16),
                    if (_promotions.isEmpty)
                      _buildEmptyState()
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _promotions.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 20),
                        itemBuilder: (context, index) => _buildPromoCard(_promotions[index]),
                      ),
                    const SizedBox(height: 24),
                    _buildUpcomingOpportunities(),
                    const SizedBox(height: 40),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildSystemStatus() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade100),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, color: Colors.green.shade700, size: 16),
          const SizedBox(width: 8),
          Text('System Status · Healthy', style: AppTextStyles.labelMedium.copyWith(color: Colors.green.shade700)),
        ],
      ),
    );
  }

  Widget _buildOverviewStats() {
    final activeCount = _promotions.where((p) => p.status == 'ACTIVE').length;
    final totalReach = _promotions.fold(0, (sum, p) => sum + p.impressions);
    final totalClicks = _promotions.fold(0, (sum, p) => sum + p.clicks);

    return Column(
      children: [
        _buildStatCard(
          icon: Icons.campaign_outlined,
          title: 'ACTIVE PROMOTIONS',
          value: activeCount.toString().padLeft(2, '0'),
          subtitle: 'campaigns running',
          valueColor: AppColors.textPrimary,
        ),
        const SizedBox(height: 12),
        _buildStatCard(
          icon: Icons.visibility_outlined,
          title: 'TOTAL REACH',
          value: _formatNumber(totalReach),
          subtitle: '',
          valueColor: AppColors.textPrimary,
        ),
        const SizedBox(height: 12),
        _buildStatCard(
          icon: Icons.touch_app_outlined,
          title: 'TOTAL ENGAGEMENT',
          value: _formatNumber(totalClicks),
          subtitle: 'clicks across all',
          valueColor: Colors.white,
          backgroundColor: AppColors.primary,
          titleColor: Colors.white70,
          subtitleColor: Colors.white70,
        ),
      ],
    );
  }

  Widget _buildStatCard({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
    String? trendValue,
    Color backgroundColor = Colors.white,
    Color titleColor = Colors.grey,
    Color valueColor = AppColors.textPrimary,
    Color subtitleColor = Colors.grey,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: backgroundColor == Colors.white ? [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)] : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: titleColor == Colors.grey ? Colors.grey.shade100 : Colors.white.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 16, color: titleColor == Colors.grey ? Colors.grey.shade700 : Colors.white),
              ),
              const SizedBox(width: 8),
              Text(title, style: AppTextStyles.labelMedium.copyWith(color: titleColor, letterSpacing: 0.5)),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(value, style: GoogleFonts.plusJakartaSans(fontSize: 32, fontWeight: FontWeight.bold, color: valueColor)),
              const SizedBox(width: 8),
              if (trendValue != null)
                Row(
                  children: [
                    Icon(Icons.trending_up, size: 16, color: Colors.green.shade600),
                    const SizedBox(width: 4),
                    Text(trendValue, style: AppTextStyles.labelMedium.copyWith(color: Colors.green.shade600)),
                  ],
                ),
              if (subtitle.isNotEmpty)
                Text(subtitle, style: AppTextStyles.bodyMedium.copyWith(color: subtitleColor)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPromoCard(VendorPromoModel promo) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image Banner
          Stack(
            children: [
              Container(
                height: 140,
                width: double.infinity,
                color: Colors.grey.shade100,
                child: promo.imageUrl.isNotEmpty
                    ? Image.network(
                        promo.imageUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Center(
                            child: Icon(Icons.broken_image_outlined,
                                size: 40, color: Colors.grey.shade300)),
                      )
                    : Center(
                        child: Icon(Icons.image_outlined,
                            size: 40, color: Colors.grey.shade300)),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: promo.status == 'ACTIVE' ? Colors.green.shade700.withValues(alpha: 0.9) : Colors.grey.shade700.withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    promo.status,
                    style: AppTextStyles.labelMedium.copyWith(color: Colors.white, fontSize: 10, letterSpacing: 0.5),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(promo.title, style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(8)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.layers_outlined, size: 14, color: Colors.grey.shade600),
                          const SizedBox(width: 6),
                          Text(promo.type, style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade700, fontSize: 10)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.calendar_today_outlined, size: 14, color: Colors.grey.shade500),
                    const SizedBox(width: 6),
                    Text(
                      '${_formatDate(promo.startDate)} - ${_formatDate(promo.endDate)}',
                      style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600, fontSize: 12),
                    ),
                    if (promo.status == 'ENDING SOON')
                      Text(' [Ends Tomorrow]', style: AppTextStyles.bodyMedium.copyWith(color: Colors.red.shade400, fontSize: 12)),
                  ],
                ),
                const SizedBox(height: 20),
                const Divider(height: 1),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('IMPRESSIONS', style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade500, fontSize: 10, letterSpacing: 0.5)),
                          const SizedBox(height: 4),
                          Text(_formatNumber(promo.impressions), style: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('TOTAL CLICKS', style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade500, fontSize: 10, letterSpacing: 0.5)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Text(_formatNumber(promo.clicks), style: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.bold)),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(4)),
                                child: Text('${promo.ctr.toStringAsFixed(1)}% CTR', style: AppTextStyles.labelMedium.copyWith(color: Colors.green.shade700, fontSize: 10)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              ],
            ),
          )
        ],
      ),
    );
  }

  Widget _buildUpcomingOpportunities() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.grey.shade200, shape: BoxShape.circle),
            child: Icon(Icons.event_available_outlined, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 16),
          Text('Upcoming Opportunities', style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(
            'There are currently no new promotion slots available for your vendor tier. Check back soon for holiday season campaign opportunities.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600, height: 1.5),
          ),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: () {},
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: Colors.grey.shade300),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: Text('View Campaign Calendar', style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade700)),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.03), blurRadius: 10)],
      ),
      child: Column(
        children: [
          Icon(Icons.campaign_outlined, size: 48, color: Colors.grey.shade300),
          const SizedBox(height: 16),
          Text('No active promotions', style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(
            'There are no active promotions featuring you right now.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[date.month - 1]} ${date.day}';
  }

  String _formatNumber(int num) {
    if (num >= 1000) {
      return '${(num / 1000).toStringAsFixed(1)}k'; // 45.2k
    }
    return num.toString();
  }
}
