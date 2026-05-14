import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/api_datetime.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../menu/providers/vendor_menu_provider.dart';
import '../../menu/services/vendor_menu_api_service.dart';

class VendorPromoModel {
  final String id;
  final String title;
  final String imageUrl;
  final String type;
  final DateTime startDate;
  final DateTime endDate;
  final int impressions;
  final int clicks;
  final String status;
  final String phase;
  final String? ctaText;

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
    required this.phase,
    this.ctaText,
  });

  double get ctr => impressions == 0 ? 0 : (clicks / impressions) * 100;

  bool get endingSoon {
    if (phase != 'live') return false;
    final left = endDate.difference(DateTime.now());
    return left.inHours > 0 && left.inHours <= 36;
  }

  factory VendorPromoModel.fromApiMap(Map<String, dynamic> e) {
    String typeLabel = 'Promotion';
    final type = (e['target_type'] ?? e['type'])?.toString();
    if (type == 'VENDOR') typeLabel = 'Vendor feature';
    if (type == 'MENU_ITEM') typeLabel = 'Dish promotion';
    if (type == 'MENU_CATEGORY') typeLabel = 'Category highlight';

    DateTime coerceDate(Iterable<String> keys) {
      for (final k in keys) {
        final v = e[k];
        if (v != null) {
          final d = tryParseApiDateTimeToLocal(v.toString());
          if (d != null) return d;
        }
      }
      return DateTime.now();
    }

    return VendorPromoModel(
      id: e['id']?.toString() ?? '',
      title: e['title']?.toString() ?? 'Untitled',
      imageUrl: e['image_url']?.toString() ?? '',
      type: typeLabel,
      startDate: coerceDate(const ['start_date', 'start_at']),
      endDate: coerceDate(const ['end_date', 'end_at']),
      impressions: (e['impressions'] as num?)?.toInt() ?? 0,
      clicks: (e['clicks'] as num?)?.toInt() ?? 0,
      status: e['status']?.toString() ?? 'ACTIVE',
      phase: e['phase']?.toString() ?? 'live',
      ctaText: e['cta_text']?.toString(),
    );
  }
}

class VendorPromotionsScreen extends ConsumerStatefulWidget {
  const VendorPromotionsScreen({super.key});

  @override
  ConsumerState<VendorPromotionsScreen> createState() => _VendorPromotionsScreenState();
}

class _VendorPromotionsScreenState extends ConsumerState<VendorPromotionsScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  VendorPromotionsBundle _bundle = VendorPromotionsBundle.empty();
  List<VendorPromoModel> _live = [];
  List<VendorPromoModel> _upcoming = [];
  List<VendorPromoModel> _past = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final bundle = await ref.read(vendorMenuApiProvider).getPromotions();
      _bundle = bundle;
      _live = bundle.live.map(VendorPromoModel.fromApiMap).toList();
      _upcoming = bundle.upcoming.map(VendorPromoModel.fromApiMap).toList();
      _past = bundle.past.map(VendorPromoModel.fromApiMap).toList();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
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
        title: Text(
          'Promotional banners',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
          : _errorMessage != null
              ? _buildError()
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
                          'Banners managed by your tenant that mention your storefront, dishes, or categories. '
                          'Live = shown in the app now; Scheduled = not started; Ended = finished in the last 90 days.',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: Colors.grey.shade600,
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildCountSummary(),
                        const SizedBox(height: 20),
                        if (_bundle.totalCount == 0) ...[
                          _buildEmptyState(),
                        ] else ...[
                          _sectionTitle('Live now', _bundle.counts['live'] ?? _live.length, Icons.play_circle_outline),
                          const SizedBox(height: 12),
                          if (_live.isEmpty)
                            _sectionEmpty('No banners are live in the current date range.')
                          else
                            ..._live.map((p) => Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: _buildPromoCard(p),
                                )),
                          const SizedBox(height: 8),
                          _sectionTitle('Scheduled', _bundle.counts['upcoming'] ?? _upcoming.length, Icons.schedule),
                          const SizedBox(height: 12),
                          if (_upcoming.isEmpty)
                            _sectionEmpty('Nothing scheduled yet.')
                          else
                            ..._upcoming.map((p) => Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: _buildPromoCard(p),
                                )),
                          const SizedBox(height: 8),
                          _sectionTitle('Recently ended (90 days)', _bundle.counts['past'] ?? _past.length, Icons.history),
                          const SizedBox(height: 12),
                          if (_past.isEmpty)
                            _sectionEmpty('No ended campaigns in the last 90 days.')
                          else
                            ..._past.map((p) => Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: _buildPromoCard(p),
                                )),
                        ],
                        const SizedBox(height: 32),
                      ],
                    ),
                  ),
                ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.cloud_off_outlined, size: 48, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            Text(
              'Could not load banners',
              style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _loadData,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String label, int count, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 22, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Text(
            '$count',
            style: GoogleFonts.manrope(fontWeight: FontWeight.w800, color: AppColors.textPrimary),
          ),
        ),
      ],
    );
  }

  Widget _sectionEmpty(String message) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        message,
        style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500, fontSize: 13),
      ),
    );
  }

  Widget _buildCountSummary() {
    final live = _bundle.counts['live'] ?? _live.length;
    final up = _bundle.counts['upcoming'] ?? _upcoming.length;
    final past = _bundle.counts['past'] ?? _past.length;
    final total = _bundle.totalCount;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Overview',
            style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _countChip('Total', total, AppColors.textPrimary),
              const SizedBox(width: 8),
              _countChip('Live', live, Colors.green.shade700),
              const SizedBox(width: 8),
              _countChip('Scheduled', up, Colors.blue.shade700),
              const SizedBox(width: 8),
              _countChip('Ended', past, Colors.grey.shade700),
            ],
          ),
        ],
      ),
    );
  }

  Widget _countChip(String label, int value, Color fg) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: fg.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              '$value',
              style: GoogleFonts.plusJakartaSans(fontSize: 20, fontWeight: FontWeight.w800, color: fg),
            ),
            Text(
              label,
              style: AppTextStyles.labelMedium.copyWith(color: fg.withValues(alpha: 0.85), fontSize: 10),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Color _statusBadgeColor(VendorPromoModel promo) {
    switch (promo.status) {
      case 'ACTIVE':
        return Colors.green.shade700;
      case 'SCHEDULED':
        return Colors.blue.shade700;
      case 'PAUSED':
        return Colors.orange.shade800;
      case 'ENDED':
        return Colors.grey.shade700;
      default:
        return Colors.grey.shade600;
    }
  }

  Widget _buildPromoCard(VendorPromoModel promo) {
    final badgeColor = _statusBadgeColor(promo);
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
                          child: Icon(Icons.broken_image_outlined, size: 40, color: Colors.grey.shade300),
                        ),
                      )
                    : Center(
                        child: Icon(Icons.image_outlined, size: 40, color: Colors.grey.shade300),
                      ),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    promo.status.replaceAll('_', ' '),
                    style: AppTextStyles.labelMedium.copyWith(
                      color: Colors.white,
                      fontSize: 10,
                      letterSpacing: 0.5,
                    ),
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        promo.title,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.layers_outlined, size: 14, color: Colors.grey.shade600),
                          const SizedBox(width: 6),
                          Text(
                            promo.type,
                            style: AppTextStyles.labelMedium.copyWith(color: Colors.grey.shade700, fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (promo.ctaText != null && promo.ctaText!.trim().isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'CTA: ${promo.ctaText}',
                    style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.calendar_today_outlined, size: 14, color: Colors.grey.shade500),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${_formatDate(promo.startDate)} → ${_formatDate(promo.endDate)}',
                        style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade600, fontSize: 12),
                      ),
                    ),
                    if (promo.endingSoon)
                      Text(
                        ' · Ending soon',
                        style: AppTextStyles.bodyMedium.copyWith(color: Colors.orange.shade800, fontSize: 12),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'IMPRESSIONS',
                            style: AppTextStyles.labelMedium.copyWith(
                              color: Colors.grey.shade500,
                              fontSize: 10,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _formatNumber(promo.impressions),
                            style: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'CLICKS',
                            style: AppTextStyles.labelMedium.copyWith(
                              color: Colors.grey.shade500,
                              fontSize: 10,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Text(
                                _formatNumber(promo.clicks),
                                style: GoogleFonts.manrope(fontSize: 16, fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.green.shade50,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  '${promo.ctr.toStringAsFixed(1)}% CTR',
                                  style: AppTextStyles.labelMedium.copyWith(
                                    color: Colors.green.shade700,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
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
          Text(
            'No banners yet',
            style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'When your tenant runs a campaign that targets your vendor, dish, or category, it will appear here with dates and performance.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium.copyWith(color: Colors.grey.shade500, height: 1.4),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  String _formatNumber(int num) {
    if (num >= 1000) {
      return '${(num / 1000).toStringAsFixed(1)}k';
    }
    return num.toString();
  }
}

