import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:bhojan_frontend/core/theme/app_colors.dart';
import 'package:bhojan_frontend/core/theme/app_text_styles.dart';
import 'package:bhojan_frontend/admin_app/features/analytics/providers/notif_analytics_provider.dart';
import 'package:bhojan_frontend/admin_app/features/analytics/models/notif_analytics_model.dart';

class AdminNotifAnalyticsScreen extends ConsumerStatefulWidget {
  const AdminNotifAnalyticsScreen({super.key});

  @override
  ConsumerState<AdminNotifAnalyticsScreen> createState() => _AdminNotifAnalyticsScreenState();
}

class _AdminNotifAnalyticsScreenState extends ConsumerState<AdminNotifAnalyticsScreen> {
  String _tenantFilter = 'ALL';
  DateTimeRange? _dateRange;
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(adminNotifAnalyticsProvider);
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 900;

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: const Text('Notification Analytics', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        actions: [
          TextButton.icon(
            onPressed: () => ref.read(adminNotifAnalyticsProvider.notifier).exportCSV(),
            icon: const Icon(Icons.download, size: 18),
            label: isMobile ? const Text('Export') : const Text('Export CSV'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          _buildFilterHeader(state, isMobile),
          Expanded(
            child: state.isLoading 
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: () => ref.read(adminNotifAnalyticsProvider.notifier).loadAnalytics(),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(isMobile ? 16 : 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildKPIGrid(state.kpis, isMobile),
                        const SizedBox(height: 24),
                        if (isMobile) ...[
                          _buildVolumeChart(state.trend),
                          const SizedBox(height: 24),
                          _buildTrendSummary(state.trend),
                        ] else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 2, child: _buildVolumeChart(state.trend)),
                              const SizedBox(width: 24),
                              Expanded(flex: 1, child: _buildTrendSummary(state.trend)),
                            ],
                          ),
                        const SizedBox(height: 32),
                        _buildTemplatesTable(state.templates, isMobile),
                      ],
                    ),
                  ),
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterHeader(AdminNotifAnalyticsState state, bool isMobile) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24, vertical: 12),
      color: Colors.white,
      child: isMobile 
        ? Column(
            children: [
              DropdownButtonFormField<String>(
                value: _tenantFilter,
                decoration: const InputDecoration(labelText: 'Tenant Filter', contentPadding: EdgeInsets.zero),
                items: state.availableTenants.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                onChanged: (val) {
                  setState(() => _tenantFilter = val!);
                  ref.read(adminNotifAnalyticsProvider.notifier).loadAnalytics(tenantId: val == 'ALL' ? null : val);
                },
              ),
              const SizedBox(height: 12),
              _buildDateRangePicker(),
            ],
          )
        : Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: _tenantFilter,
                  decoration: const InputDecoration(labelText: 'Tenant Filter', border: InputBorder.none),
                  items: state.availableTenants.map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                  onChanged: (val) {
                    setState(() => _tenantFilter = val!);
                    ref.read(adminNotifAnalyticsProvider.notifier).loadAnalytics(tenantId: val == 'ALL' ? null : val);
                  },
                ),
              ),
              const SizedBox(width: 24),
              Expanded(child: _buildDateRangePicker()),
            ],
          ),
    );
  }

  Widget _buildDateRangePicker() {
    return InkWell(
      onTap: () async {
        final d = await showDateRangePicker(context: context, firstDate: DateTime(2023), lastDate: DateTime.now());
        if (d != null) {
          setState(() => _dateRange = d);
          ref.read(adminNotifAnalyticsProvider.notifier).loadAnalytics(dateRange: d);
        }
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Date Range', style: TextStyle(fontSize: 10, color: Colors.grey)),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.calendar_today, size: 14, color: Colors.blueGrey),
              const SizedBox(width: 8),
              Text(_dateRange == null ? 'Last 7 Days' : '${DateFormat('MM/dd').format(_dateRange!.start)} - ${DateFormat('MM/dd').format(_dateRange!.end)}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKPIGrid(NotifAnalyticsKPIs kpis, bool isMobile) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: isMobile ? 2 : 4,
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: isMobile ? 1.2 : 1.4,
      children: [
        _buildKPICard('Total Sent', kpis.totalSent.toString(), Icons.send_rounded, Colors.blue),
        _buildKPICard('Delivered', '${kpis.deliveryRate}%', Icons.check_circle_outline, Colors.green),
        _buildKPICard('Open Rate', '${kpis.openRate}%', Icons.drafts_outlined, Colors.purple),
        _buildKPICard('CTR', '${kpis.ctr}%', Icons.mouse_outlined, Colors.orange),
      ],
    );
  }

  Widget _buildKPICard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 16),
          Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildVolumeChart(List<NotifTrendPoint> trend) {
    if (trend.isEmpty) {
      return Container(
        height: 200,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: const Center(child: Text('No data for selected period')),
      );
    }

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Daily Volume Trend', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 32),
          SizedBox(
            height: 200,
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: false),
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 22,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        if (value.toInt() < 0 || value.toInt() >= trend.length) return const SizedBox.shrink();
                        return Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text(
                            DateFormat('E').format(trend[value.toInt()].date),
                            style: const TextStyle(color: Colors.grey, fontSize: 10),
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: trend.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.volume.toDouble())).toList(),
                    isCurved: true,
                    color: AppColors.primary,
                    barWidth: 4,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: true),
                    belowBarData: BarAreaData(
                      show: true,
                      color: AppColors.primary.withOpacity(0.1),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrendSummary(List<NotifTrendPoint> trend) {
    final avgOpenRate = trend.isEmpty ? 0.0 : trend.map((e) => e.openRate).reduce((a, b) => a + b) / trend.length;
    final avgClickRate = trend.isEmpty ? 0.0 : trend.map((e) => e.clickRate).reduce((a, b) => a + b) / trend.length;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Performance Trends', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 24),
          _buildStatRow('Avg Open Rate', '${avgOpenRate.toStringAsFixed(1)}%', Colors.purple, avgOpenRate > 20),
          const Divider(height: 32),
          _buildStatRow('Avg Click Rate', '${avgClickRate.toStringAsFixed(1)}%', Colors.orange, avgClickRate > 5),
          const SizedBox(height: 24),
          Text(trend.isEmpty ? 'No data available for this period.' : 'Engagement is being calculated based on the last ${trend.length} data points.', 
            style: const TextStyle(fontSize: 12, color: Colors.grey, fontStyle: FontStyle.italic)),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value, Color color, bool isPositive) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 4),
            Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ],
        ),
        Icon(isPositive ? Icons.trending_up : Icons.trending_down, color: color),
      ],
    );
  }

  Widget _buildTemplatesTable(List<NotifTemplatePerformance> templates, bool isMobile) {
    final table = Table(
      columnWidths: const {
        0: FlexColumnWidth(3),
        1: FlexColumnWidth(2),
        2: FlexColumnWidth(1),
        3: FlexColumnWidth(1.2),
        4: FlexColumnWidth(1),
      },
      children: [
        TableRow(
          children: ['TEMPLATE NAME', 'TYPE', 'SENT', 'OPEN RATE', 'CTR'].map((h) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(h, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.grey)),
          )).toList(),
        ),
        ...templates.map((t) => TableRow(
          decoration: BoxDecoration(border: Border(top: BorderSide(color: Colors.grey.shade100))),
          children: [
            Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(t.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
            Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(t.type, style: const TextStyle(fontSize: 12, color: Colors.blueGrey))),
            Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text(t.sent.toString(), style: const TextStyle(fontSize: 12))),
            Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text('${t.openRate}%', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.purple, fontSize: 12))),
            Padding(padding: const EdgeInsets.symmetric(vertical: 16), child: Text('${t.ctr}%', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.orange, fontSize: 12))),
          ],
        )),
      ],
    );

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Top Performing Templates', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              TextButton(onPressed: () {}, child: const Text('View All')),
            ],
          ),
          const SizedBox(height: 16),
          isMobile 
            ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: SizedBox(width: 600, child: table))
            : table,
        ],
      ),
    );
  }
}
