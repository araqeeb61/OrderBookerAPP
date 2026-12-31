import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

class InsightsScreen extends StatefulWidget {
  final List<SaleRecord> sales;
  final List<Product> products;
  final BusinessSettings settings;
  final void Function(SaleRecord sale) onViewReceipt;
  final void Function(SalesStatusFilter filter) onJumpToSales;

  const InsightsScreen({
    super.key,
    required this.sales,
    required this.products,
    required this.settings,
    required this.onViewReceipt,
    required this.onJumpToSales,
  });

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

enum _RangeKey { d7, d30, d90, all }

class _InsightsScreenState extends State<InsightsScreen> {
  _RangeKey _range = _RangeKey.d30;

  List<SaleRecord> get _scopedSales {
    if (_range == _RangeKey.all) return widget.sales;
    final days = _range == _RangeKey.d7
        ? 7
        : _range == _RangeKey.d30
            ? 30
            : 90;
    final now = DateTime.now();
    final cutoff = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: days - 1));
    return widget.sales.where((s) {
      final dt = DateTime.tryParse(s.createdAt)?.toLocal();
      return dt != null && !dt.isBefore(cutoff);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final cur = widget.settings.currencySymbol;
    final scoped = _scopedSales;

    final revenue = roundMoney(scoped.fold<double>(0, (s, r) => s + r.soldPrice));
    final originalTotal = roundMoney(scoped.fold<double>(0, (s, r) => s + r.originalPrice));
    final collected = roundMoney(scoped.fold<double>(0, (s, r) => s + r.totalPaid));
    final pending = roundMoney(scoped.fold<double>(0, (s, r) => s + r.balanceDue));
    final totalDiscount = roundMoney(
      scoped.fold<double>(0, (s, r) => s + math.max(0, r.discountAmount)),
    );
    final avgDiscountPct = originalTotal > 0 ? roundMoney((totalDiscount / originalTotal) * 100) : 0.0;
    final collectionRate = revenue > 0 ? roundMoney((collected / revenue) * 100) : 0.0;
    final avgOrderValue = scoped.isNotEmpty ? roundMoney(revenue / scoped.length) : 0.0;
    final totalUnits = scoped.fold<int>(0, (s, r) => s + r.quantity);
    final lowStockCount = widget.products.where((p) => p.stockQty != null && p.stockQty! <= 3).length;

    // Pending orders
    final allDue = scoped.where((s) => s.balanceDue > 0).toList()
      ..sort((a, b) => b.balanceDue.compareTo(a.balanceDue));
    final topDue = allDue.take(5).toList();

    // Daily trend data
    final trendMap = <String, ({double sold, double collected})>{};
    if (_range == _RangeKey.d7 || _range == _RangeKey.d30) {
      final days = _range == _RangeKey.d7 ? 7 : 30;
      final now = DateTime.now();
      for (int i = days - 1; i >= 0; i--) {
        final d = DateTime(now.year, now.month, now.day).subtract(Duration(days: i));
        trendMap[localDateKey(d.toIso8601String())] = (sold: 0, collected: 0);
      }
    }
    for (final s in scoped) {
      final key = localDateKey(s.createdAt);
      final prev = trendMap[key] ?? (sold: 0.0, collected: 0.0);
      trendMap[key] = (
        sold: roundMoney(prev.sold + s.soldPrice),
        collected: roundMoney(prev.collected + s.totalPaid),
      );
    }
    final trendKeys = trendMap.keys.toList()..sort();

    // Status breakdown
    int paidCount = 0, advCount = 0, unpaidCount = 0;
    double paidAmt = 0, advAmt = 0, unpaidAmt = 0;
    for (final s in scoped) {
      if (s.balanceDue <= 0) {
        paidCount++;
        paidAmt += s.soldPrice;
      } else if (s.totalPaid > 0) {
        advCount++;
        advAmt += s.soldPrice;
      } else {
        unpaidCount++;
        unpaidAmt += s.soldPrice;
      }
    }
    final statusSlices = <({
      SalesStatusFilter key,
      String name,
      double value,
      int count,
      Color color,
    })>[
      if (paidCount > 0)
        (key: SalesStatusFilter.paid, name: 'Fully Paid', value: roundMoney(paidAmt), count: paidCount, color: AppColors.emerald),
      if (advCount > 0)
        (key: SalesStatusFilter.advance, name: 'Advance Paid', value: roundMoney(advAmt), count: advCount, color: AppColors.amberBright),
      if (unpaidCount > 0)
        (key: SalesStatusFilter.unpaid, name: 'Unpaid', value: roundMoney(unpaidAmt), count: unpaidCount, color: AppColors.red),
    ];

    // Top products
    final prodMap = <String, ({String name, double revenue, int units})>{};
    for (final s in scoped) {
      final key = s.productCode.isNotEmpty ? s.productCode : s.productName;
      final prev = prodMap[key] ?? (name: s.productName, revenue: 0.0, units: 0);
      prodMap[key] = (
        name: prev.name,
        revenue: roundMoney(prev.revenue + s.soldPrice),
        units: prev.units + s.quantity,
      );
    }
    final topProducts = prodMap.values.toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));
    final topProductsSlice = topProducts.take(6).toList();

    // Payment modes
    final modeMap = <String, double>{};
    for (final s in scoped) {
      if (s.payments.isNotEmpty) {
        for (final p in s.payments) {
          modeMap[p.mode] = roundMoney((modeMap[p.mode] ?? 0) + p.amount);
        }
      } else if (s.totalPaid > 0) {
        modeMap[s.paymentMode] = roundMoney((modeMap[s.paymentMode] ?? 0) + s.totalPaid);
      }
    }
    final paymentModes = modeMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      children: [
        // Header
        Text(
          'Business Insights',
          style: AppTypography.display(
            size: 26,
            weight: FontWeight.w700,
            color: context.textPrimary,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Track revenue, collections, pending balances, discounts, and top-selling products.',
          style: AppTypography.sans(size: 13.5, color: context.textMuted),
        ),
        const SizedBox(height: 14),

        // Timeframe selector
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: context.surfaceAltColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              _rangeBtn(context, _RangeKey.d7, '7 Days'),
              _rangeBtn(context, _RangeKey.d30, '30 Days'),
              _rangeBtn(context, _RangeKey.d90, '90 Days'),
              _rangeBtn(context, _RangeKey.all, 'All Time'),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // KPI Grid
        Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _kpiCard(
                    context,
                    'Net Revenue',
                    formatCurrency(revenue, cur),
                    '${scoped.length} orders · $totalUnits units',
                    context.textPrimary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _kpiCard(
                    context,
                    'Cash Collected',
                    formatCurrency(collected, cur),
                    '${collectionRate.toStringAsFixed(1)}% collection rate',
                    context.emeraldText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => widget.onJumpToSales(SalesStatusFilter.due),
                    child: _kpiCard(
                      context,
                      'Pending Receivable',
                      formatCurrency(pending, cur),
                      'View ${allDue.length} due order${allDue.length == 1 ? '' : 's'} →',
                      context.amberText,
                      subColor: context.primaryAccent,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _kpiCard(
                    context,
                    'Discounts Given',
                    formatCurrency(totalDiscount, cur),
                    '${avgDiscountPct.toStringAsFixed(1)}% avg off list price',
                    context.textPrimary,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 18),

        if (scoped.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.borderStrongColor),
            ),
            child: Column(
              children: [
                Text(
                  'No sales data in this period',
                  style: AppTypography.display(
                    size: 18,
                    weight: FontWeight.w600,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Switch to a wider timeframe or record a sale to populate your charts.',
                  style: AppTypography.sans(size: 13.5, color: context.textMuted),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else ...[
          // Sales vs Collected Area Chart
          _sectionCard(
            context,
            title: 'Sales vs. Collected Over Time',
            subtitle: 'Compare total agreed order value against actual payments received.',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _legendDot(AppColors.primary, 'Sold'),
                const SizedBox(width: 10),
                _legendDot(AppColors.emeraldBright, 'Collected'),
              ],
            ),
            child: SizedBox(
              height: 220,
              child: _buildTrendChart(context, trendKeys, trendMap, cur),
            ),
          ),
          const SizedBox(height: 14),

          // Order Payment Status Donut
          _sectionCard(
            context,
            title: 'Order Payment Status',
            subtitle: 'Value share by paid, advance, and unpaid orders.',
            child: Column(
              children: [
                SizedBox(
                  height: 190,
                  child: PieChart(
                    PieChartData(
                      centerSpaceRadius: 48,
                      sectionsSpace: 2,
                      sections: statusSlices
                          .map((s) => PieChartSectionData(
                                value: s.value,
                                color: s.color,
                                radius: 28,
                                showTitle: false,
                              ))
                          .toList(),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Divider(color: context.borderColor),
                const SizedBox(height: 8),
                ...statusSlices.map(
                  (item) => InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => widget.onJumpToSales(item.key),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: item.color,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(item.name,
                              style: AppTypography.sans(
                                  size: 13,
                                  weight: FontWeight.w500,
                                  color: context.textPrimary)),
                          const SizedBox(width: 6),
                          Text('(${item.count})',
                              style: AppTypography.mono(size: 12, color: context.textMuted)),
                          const Spacer(),
                          Text(formatCurrency(item.value, cur),
                              style: AppTypography.mono(
                                  size: 13,
                                  weight: FontWeight.w700,
                                  color: context.textPrimary)),
                          const SizedBox(width: 4),
                          Icon(Icons.arrow_forward_rounded, size: 14, color: context.textMuted),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Top Products by Revenue
          _sectionCard(
            context,
            title: 'Top Products by Revenue',
            subtitle: 'Best-performing catalog items in this timeframe.',
            child: Column(
              children: [
                for (final item in topProductsSlice) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${item.name} (${item.units}u)',
                                style: AppTypography.sans(
                                  size: 12.5,
                                  weight: FontWeight.w500,
                                  color: context.textPrimary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              formatCurrency(item.revenue, cur),
                              style: AppTypography.mono(
                                size: 12.5,
                                weight: FontWeight.w700,
                                color: context.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: topProductsSlice.first.revenue > 0
                                ? item.revenue / topProductsSlice.first.revenue
                                : 0,
                            minHeight: 8,
                            backgroundColor: context.surfaceAltColor,
                            valueColor: const AlwaysStoppedAnimation<Color>(AppColors.primary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Collections by Payment Mode
          _sectionCard(
            context,
            title: 'Collections by Payment Mode',
            subtitle: 'Breakdown of actual advance and delivery payments received.',
            child: paymentModes.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Center(
                      child: Text(
                        'No collected payments in this period yet.',
                        style: AppTypography.sans(size: 13, color: context.textMuted),
                      ),
                    ),
                  )
                : SizedBox(
                    height: 210,
                    child: BarChart(
                      BarChartData(
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          getDrawingHorizontalLine: (_) =>
                              FlLine(color: context.borderColor, strokeWidth: 1, dashArray: [4, 4]),
                        ),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 48,
                              getTitlesWidget: (v, _) => Text(
                                formatCurrency(v, cur),
                                style: AppTypography.mono(size: 10, color: context.textMuted),
                              ),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 30,
                              getTitlesWidget: (v, _) {
                                final idx = v.toInt();
                                if (idx < 0 || idx >= paymentModes.length) {
                                  return const SizedBox.shrink();
                                }
                                final label = paymentModes[idx].key.split(' ').first;
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    label,
                                    style: AppTypography.sans(size: 11, color: context.textMuted),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        barGroups: [
                          for (int i = 0; i < paymentModes.length; i++)
                            BarChartGroupData(
                              x: i,
                              barRods: [
                                BarChartRodData(
                                  toY: paymentModes[i].value,
                                  color: AppColors.emerald,
                                  width: 24,
                                  borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
          ),
          const SizedBox(height: 14),

          // Key Takeaways
          _sectionCard(
            context,
            title: 'Key Takeaways',
            child: Column(
              children: [
                _takeawayRow(context, 'Average Order Value', formatCurrency(avgOrderValue, cur), context.textPrimary),
                Divider(color: context.borderColor),
                _takeawayRow(context, 'Collection Rate', '${collectionRate.toStringAsFixed(1)}%', context.emeraldText),
                Divider(color: context.borderColor),
                _takeawayRow(
                  context,
                  'Top Product',
                  topProductsSlice.isNotEmpty ? topProductsSlice.first.name : '—',
                  context.textPrimary,
                  mono: false,
                ),
                Divider(color: context.borderColor),
                _takeawayRow(
                  context,
                  'Low Stock Items (≤ 3)',
                  '$lowStockCount',
                  lowStockCount > 0 ? context.amberText : context.textPrimary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Pending Balances to Collect
          _sectionCard(
            context,
            title: 'Pending Balances to Collect',
            trailing: topDue.isNotEmpty
                ? TextButton(
                    onPressed: () => widget.onJumpToSales(SalesStatusFilter.due),
                    child: Text('See all due',
                        style: AppTypography.sans(
                            size: 12.5,
                            weight: FontWeight.w600,
                            color: context.primaryAccent)),
                  )
                : null,
            child: topDue.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        'All orders in this period are fully paid.',
                        style: AppTypography.sans(size: 13, color: context.textMuted),
                      ),
                    ),
                  )
                : Column(
                    children: [
                      for (int i = 0; i < topDue.length; i++) ...[
                        if (i > 0) Divider(color: context.borderColor),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      topDue[i].customerName,
                                      style: AppTypography.sans(
                                        size: 13.5,
                                        weight: FontWeight.w600,
                                        color: context.textPrimary,
                                      ),
                                    ),
                                    Text(
                                      '${topDue[i].receiptNo} · ${formatDateShort(topDue[i].createdAt)} · ${topDue[i].totalPaid <= 0 ? 'Unpaid' : 'Advance Paid'}',
                                      style: AppTypography.mono(
                                          size: 11, color: context.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                formatCurrency(topDue[i].balanceDue, cur),
                                style: AppTypography.mono(
                                  size: 13.5,
                                  weight: FontWeight.w700,
                                  color: topDue[i].totalPaid <= 0
                                      ? context.redText
                                      : context.amberText,
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.outlined(
                                onPressed: () => widget.onViewReceipt(topDue[i]),
                                style: IconButton.styleFrom(
                                  minimumSize: const Size(36, 36),
                                  side: BorderSide(color: context.borderColor),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                                ),
                                icon: Icon(Icons.receipt_long_outlined,
                                    size: 16, color: context.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ],
    );
  }

  Widget _buildTrendChart(
    BuildContext context,
    List<String> keys,
    Map<String, ({double sold, double collected})> map,
    String cur,
  ) {
    if (keys.isEmpty) return const SizedBox.shrink();
    double maxY = 10;
    final soldSpots = <FlSpot>[];
    final collSpots = <FlSpot>[];
    for (int i = 0; i < keys.length; i++) {
      final v = map[keys[i]]!;
      soldSpots.add(FlSpot(i.toDouble(), v.sold));
      collSpots.add(FlSpot(i.toDouble(), v.collected));
      maxY = math.max(maxY, math.max(v.sold, v.collected));
    }

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: maxY * 1.15,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) =>
              FlLine(color: context.borderColor, strokeWidth: 1, dashArray: [4, 4]),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 48,
              getTitlesWidget: (v, _) => Text(
                formatCurrency(v, cur),
                style: AppTypography.mono(size: 10, color: context.textMuted),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: math.max(1, (keys.length / 5).floorToDouble()),
              getTitlesWidget: (v, _) {
                final idx = v.toInt();
                if (idx < 0 || idx >= keys.length) return const SizedBox.shrink();
                final k = keys[idx];
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    k.length >= 10 ? k.substring(5) : k,
                    style: AppTypography.mono(size: 10, color: context.textMuted),
                  ),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: soldSpots,
            isCurved: true,
            color: AppColors.primary,
            barWidth: 2.2,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: AppColors.primary.withValues(alpha: 0.14),
            ),
          ),
          LineChartBarData(
            spots: collSpots,
            isCurved: true,
            color: AppColors.emeraldBright,
            barWidth: 2.2,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: AppColors.emeraldBright.withValues(alpha: 0.14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _rangeBtn(BuildContext context, _RangeKey key, String label) {
    final active = _range == key;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () => setState(() => _range = key),
        child: Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? context.surfaceColor : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            label,
            style: AppTypography.sans(
              size: 12,
              weight: FontWeight.w600,
              color: active ? context.textPrimary : context.textMuted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _kpiCard(
    BuildContext context,
    String label,
    String value,
    String subtitle,
    Color valueColor, {
    Color? subColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label,
              style: AppTypography.sans(
                  size: 12, weight: FontWeight.w500, color: context.textMuted)),
          const SizedBox(height: 6),
          Text(
            value,
            style: AppTypography.mono(size: 19, weight: FontWeight.w700, color: valueColor),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: AppTypography.mono(size: 10.5, color: subColor ?? context.textMuted),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _sectionCard(
    BuildContext context, {
    required String title,
    String? subtitle,
    Widget? trailing,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTypography.display(
                        size: 16,
                        weight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: AppTypography.sans(size: 12, color: context.textMuted),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 4),
        Text(label, style: AppTypography.sans(size: 11.5, color: context.textSecondary)),
      ],
    );
  }

  Widget _takeawayRow(
    BuildContext context,
    String label,
    String value,
    Color valColor, {
    bool mono = true,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTypography.sans(size: 13.5, color: context.textSecondary)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: mono
                  ? AppTypography.mono(size: 13.5, weight: FontWeight.w700, color: valColor)
                  : AppTypography.sans(size: 13.5, weight: FontWeight.w600, color: valColor),
            ),
          ),
        ],
      ),
    );
  }
}
