import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/admin_discovery_provider.dart';
import '../services/admin_discovery_service_interface.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../models/admin_discovery_models.dart';


class AdminDiscoveryAnalyticsScreen extends ConsumerStatefulWidget {
  final String tenantId;
  final String tenantName;
  const AdminDiscoveryAnalyticsScreen({super.key, required this.tenantId, required this.tenantName});
  @override
  ConsumerState<AdminDiscoveryAnalyticsScreen> createState() => _AnalyticsState();
}

class _AnalyticsState extends ConsumerState<AdminDiscoveryAnalyticsScreen> with AutomaticKeepAliveClientMixin {
  late final AdminDiscoveryServiceInterface _svc;
  DiscoveryAnalytics? _data;
  bool _loading = true;
  String _range = '7';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _svc = ref.read(adminDiscoveryServiceProvider);
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final now = DateTime.now();
      final from = now.subtract(Duration(days: int.parse(_range)));
      _data = await _svc.getAnalytics(
        widget.tenantId,
        from: from.toUtc().toIso8601String(),
        to: now.toUtc().toIso8601String(),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: AppColors.error),
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_data == null) return Center(child: Text('No data', style: TextStyle(color: Colors.grey.shade500)));
    return RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(20), children: [
      // Date range + export
      Row(children: [
        _rangeChip('7', '7 days'), const SizedBox(width: 8),
        _rangeChip('30', '30 days'), const SizedBox(width: 8),
        _rangeChip('90', '90 days'),
        const Spacer(),
        IconButton(icon: const Icon(Icons.file_download, color: AppColors.primary), onPressed: () async {
          try {
            final now = DateTime.now();
            final from = now.subtract(Duration(days: int.parse(_range)));
            await _svc.exportAnalytics(
              widget.tenantId,
              from: from.toUtc().toIso8601String(),
              to: now.toUtc().toIso8601String(),
            );
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Export completed'), backgroundColor: AppColors.success),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('$e'), backgroundColor: AppColors.error),
              );
            }
          }
        }, tooltip: 'Export CSV'),
      ]),
      const SizedBox(height: 20),
      // KPI tiles
      GridView.count(crossAxisCount: 2, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.5, children: [
        _kpi('Total Favourites', '${_data!.totalFavourites}', Icons.favorite, Colors.pink),
        _kpi('Promo Clicks', '${_data!.promotionClicks}', Icons.ads_click, Colors.blue),
        _kpi('Avg Rating', _data!.avgRating.toStringAsFixed(1), Icons.star, Colors.amber),
        _kpi('Top Search', _data!.topSearchTerm.isEmpty ? 'N/A' : _data!.topSearchTerm, Icons.search, AppColors.primary),
      ]),
      const SizedBox(height: 24),
      // Vendor popularity
      Text('Vendor Popularity', style: AppTextStyles.headlineSmall.copyWith(fontSize: 18)), const SizedBox(height: 12),
      if (_data!.vendorPopularity.isEmpty) Text('No data', style: TextStyle(color: Colors.grey.shade500))
      else ..._data!.vendorPopularity.take(5).map((v) => _barRow(v.vendorName, v.favouriteCount, _data!.vendorPopularity.first.favouriteCount)),
      const SizedBox(height: 24),
      // Rating distribution
      Text('Rating Distribution', style: AppTextStyles.headlineSmall.copyWith(fontSize: 18)), const SizedBox(height: 12),
      _ratingDist(),
      const SizedBox(height: 24),
      // Daily clicks
      Text('Daily Promo Clicks', style: AppTextStyles.headlineSmall.copyWith(fontSize: 18)), const SizedBox(height: 12),
      if (_data!.dailyClicks.isEmpty) Text('No data', style: TextStyle(color: Colors.grey.shade500))
      else SizedBox(height: 180, child: _miniChart()),
    ]));
  }

  Widget _rangeChip(String val, String label) => ChoiceChip(
    label: Text(label), selected: _range == val,
    selectedColor: AppColors.primary, labelStyle: TextStyle(color: _range == val ? Colors.white : AppColors.textPrimary, fontSize: 12, fontWeight: FontWeight.w600),
    onSelected: (_) { setState(() => _range = val); _load(); },
  );

  Widget _kpi(String title, String value, IconData icon, Color color) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10)]),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: color.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, size: 18, color: color)),
      const SizedBox(height: 10),
      Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20), overflow: TextOverflow.ellipsis),
      const SizedBox(height: 2),
      Text(title, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
    ]),
  );

  Widget _barRow(String name, int count, int max) {
    final pct = max > 0 ? count / max : 0.0;
    return Padding(padding: const EdgeInsets.only(bottom: 10), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Expanded(child: Text(name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500))), Text('$count', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary))]),
      const SizedBox(height: 4),
      ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: pct, backgroundColor: Colors.grey.shade200, valueColor: const AlwaysStoppedAnimation(AppColors.primary), minHeight: 8)),
    ]));
  }

  Widget _ratingDist() {
    final dist = _data!.ratingDistribution;
    final total = dist.values.fold<int>(0, (a, b) => a + b);
    return Container(padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10)]),
      child: Column(children: List.generate(5, (i) {
        final star = 5 - i; final count = dist[star] ?? 0; final pct = total > 0 ? count / total : 0.0;
        return Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [
          SizedBox(width: 20, child: Text('$star', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
          const Icon(Icons.star, size: 14, color: Colors.amber), const SizedBox(width: 8),
          Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: pct, backgroundColor: Colors.grey.shade200, valueColor: const AlwaysStoppedAnimation(Colors.amber), minHeight: 8))),
          const SizedBox(width: 8), SizedBox(width: 30, child: Text('$count', style: TextStyle(fontSize: 12, color: Colors.grey.shade600))),
        ]));
      })),
    );
  }

  Widget _miniChart() {
    final clicks = _data!.dailyClicks;
    final maxC = clicks.map((c) => c.clicks).fold<int>(0, (a, b) => a > b ? a : b);
    return Container(padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10)]),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: clicks.map((c) {
        final h = maxC > 0 ? (c.clicks / maxC) * 120 : 4.0;
        return Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            Text('${c.clicks}', style: TextStyle(fontSize: 9, color: Colors.grey.shade600)), const SizedBox(height: 4),
            Container(height: h, decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(4))),
          ]),
        ));
      }).toList()),
    );
  }
}




