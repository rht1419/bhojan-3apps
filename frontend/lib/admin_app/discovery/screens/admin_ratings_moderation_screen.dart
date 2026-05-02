import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/admin_discovery_provider.dart';
import '../services/admin_discovery_service_interface.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../models/admin_discovery_models.dart';


class AdminRatingsModerationScreen extends ConsumerStatefulWidget {
  final String tenantId;
  final String tenantName;
  const AdminRatingsModerationScreen({super.key, required this.tenantId, required this.tenantName});
  @override
  ConsumerState<AdminRatingsModerationScreen> createState() => _RatingsState();
}

class _RatingsState extends ConsumerState<AdminRatingsModerationScreen> with AutomaticKeepAliveClientMixin {
  late final AdminDiscoveryServiceInterface _svc;
  List<AdminReview> _flagged = [], _all = [], _hidden = [];
  bool _loading = true;
  int _tab = 0; // 0=Flagged, 1=All, 2=Hidden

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
      final r = await Future.wait([
        _svc.getReviews(flagged: true),
        _svc.getReviews(),
        _svc.getReviews(hidden: true),
      ]);
      _flagged = r[0];
      _all = r[1];
      _hidden = r[2];
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), backgroundColor: AppColors.error),
        );
      }
    }
    if (mounted) setState(() => _loading = false);
  }

  List<AdminReview> get _current => _tab == 0 ? _flagged : _tab == 1 ? _all : _hidden;

  void _showHideSheet(AdminReview review) {
    final reasonCtrl = TextEditingController();
    showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        bool busy = false;
        return StatefulBuilder(builder: (ctx, ss) => Padding(
          padding: EdgeInsets.only(left: 24, right: 24, top: 24, bottom: MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
            const SizedBox(height: 20),
            Text('Hide this review?', style: AppTextStyles.headlineSmall.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            TextFormField(controller: reasonCtrl, maxLines: 3, decoration: InputDecoration(hintText: 'Reason...',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: AppColors.primary)))),
            const SizedBox(height: 16),
            SizedBox(width: double.infinity, height: 50, child: ElevatedButton(
              onPressed: busy ? null : () async {
                if (reasonCtrl.text.trim().isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Reason required'), backgroundColor: Colors.orange)); return; }
                ss(() => busy = true);
                try { await _svc.moderateReview(review.id, true, reason: reasonCtrl.text.trim()); if (!mounted) return; Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Hidden'), backgroundColor: AppColors.success)); _load();
                } catch (e) { ss(() => busy = false); }
              },
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Confirm Hide', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            )),
          ]),
        ));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Column(children: [
      Padding(padding: const EdgeInsets.all(16), child: Row(children: [
        _tabBtn(0, 'Flagged (${_flagged.length})'), const SizedBox(width: 8),
        _tabBtn(1, 'All (${_all.length})'), const SizedBox(width: 8),
        _tabBtn(2, 'Hidden (${_hidden.length})'),
      ])),
      Expanded(child: _tab == 0 
        ? (_current.isEmpty
            ? Center(child: Text('No flagged reviews', style: TextStyle(color: Colors.grey.shade500)))
            : RefreshIndicator(onRefresh: _load, child: ListView.builder(padding: const EdgeInsets.symmetric(horizontal: 16), itemCount: _current.length, itemBuilder: (_, i) => _card(_current[i]))))
        : Center(child: Text('Coming Soon: Global review listing is pending backend implementation.', style: TextStyle(color: Colors.grey.shade500)))
      ),
    ]);
  }

  Widget _tabBtn(int idx, String label) => Expanded(child: GestureDetector(
    onTap: () => setState(() => _tab = idx),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(color: _tab == idx ? AppColors.primary : Colors.white, borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _tab == idx ? AppColors.primary : Colors.grey.shade300)),
      child: Center(child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: _tab == idx ? Colors.white : AppColors.textPrimary))),
    ),
  ));

  Widget _card(AdminReview r) => Container(
    margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 4))]),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text(r.vendorName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
        if (r.flagCount > 0) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(12)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(Icons.flag, size: 14, color: Colors.orange.shade700), const SizedBox(width: 4), Text('${r.flagCount}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.orange.shade700))])),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        Text(r.userName ?? 'Anonymous', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        const Spacer(),
        if (r.createdAt != null) Text('${r.createdAt!.day}/${r.createdAt!.month}/${r.createdAt!.year}', style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
      ]),
      const SizedBox(height: 8),
      Row(children: List.generate(5, (i) => Icon(i < r.rating ? Icons.star : Icons.star_border, size: 18, color: Colors.amber))),
      if (r.reviewText != null && r.reviewText!.isNotEmpty) ...[const SizedBox(height: 8), Text(r.reviewText!, style: TextStyle(fontSize: 13, color: Colors.grey.shade700, height: 1.4))],
      const SizedBox(height: 10),
      if (_tab != 2 && !r.isHidden) ElevatedButton.icon(onPressed: () => _showHideSheet(r), icon: const Icon(Icons.visibility_off, size: 16), label: const Text('Hide'),
        style: ElevatedButton.styleFrom(backgroundColor: AppColors.error, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), textStyle: const TextStyle(fontSize: 13))),
      if (_tab == 2 && r.isHidden) ElevatedButton.icon(onPressed: () async {
        try {
          await _svc.moderateReview(r.id, false);
          _load();
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('$e'), backgroundColor: AppColors.error),
            );
          }
        }
      },
        icon: const Icon(Icons.visibility, size: 16), label: const Text('Unhide'),
        style: ElevatedButton.styleFrom(backgroundColor: AppColors.success, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), textStyle: const TextStyle(fontSize: 13))),
    ]),
  );
}
