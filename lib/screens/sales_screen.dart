import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/toast_helper.dart';

class SalesScreen extends StatefulWidget {
  final List<SaleRecord> sales;
  final BusinessSettings settings;
  final SalesStatusFilter? initialStatusFilter;
  final VoidCallback? onStatusFilterApplied;
  final void Function(SaleRecord sale) onViewReceipt;
  final void Function(SaleRecord sale) onSettlePayment;
  final void Function(SaleRecord sale) onRepeatSale;
  final Future<void> Function(String id) onDeleteSale;

  const SalesScreen({
    super.key,
    required this.sales,
    required this.settings,
    this.initialStatusFilter,
    this.onStatusFilterApplied,
    required this.onViewReceipt,
    required this.onSettlePayment,
    required this.onRepeatSale,
    required this.onDeleteSale,
  });

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

enum _DatePreset { all, today, d7, month, custom }
enum _SortOption { newest, oldest, amountDesc, dueDesc }

class _SalesScreenState extends State<SalesScreen> {
  final _searchCtrl = TextEditingController();
  SalesStatusFilter _statusFilter = SalesStatusFilter.all;
  _DatePreset _datePreset = _DatePreset.all;
  _SortOption _sortBy = _SortOption.newest;
  DateTime? _fromDate;
  DateTime? _toDate;
  bool _groupByDate = true;
  String? _confirmDeleteId;

  @override
  void initState() {
    super.initState();
    if (widget.initialStatusFilter != null) {
      _statusFilter = widget.initialStatusFilter!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onStatusFilterApplied?.call();
      });
    }
  }

  @override
  void didUpdateWidget(covariant SalesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialStatusFilter != null &&
        widget.initialStatusFilter != oldWidget.initialStatusFilter) {
      _statusFilter = widget.initialStatusFilter!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        widget.onStatusFilterApplied?.call();
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _searchCtrl.text.trim().isNotEmpty ||
      _statusFilter != SalesStatusFilter.all ||
      _datePreset != _DatePreset.all;

  void _resetFilters() {
    _searchCtrl.clear();
    setState(() {
      _statusFilter = SalesStatusFilter.all;
      _datePreset = _DatePreset.all;
      _fromDate = null;
      _toDate = null;
    });
  }

  List<SaleRecord> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final sevenDaysStart = todayStart.subtract(const Duration(days: 6));
    final monthStart = DateTime(now.year, now.month, 1);

    final list = widget.sales.where((s) {
      final dt = DateTime.tryParse(s.createdAt)?.toLocal() ?? now;
      if (_datePreset == _DatePreset.today && dt.isBefore(todayStart)) return false;
      if (_datePreset == _DatePreset.d7 && dt.isBefore(sevenDaysStart)) return false;
      if (_datePreset == _DatePreset.month && dt.isBefore(monthStart)) return false;
      if (_datePreset == _DatePreset.custom) {
        if (_fromDate != null) {
          final start = DateTime(_fromDate!.year, _fromDate!.month, _fromDate!.day);
          if (dt.isBefore(start)) return false;
        }
        if (_toDate != null) {
          final end = DateTime(_toDate!.year, _toDate!.month, _toDate!.day, 23, 59, 59, 999);
          if (dt.isAfter(end)) return false;
        }
      }

      if (_statusFilter == SalesStatusFilter.paid && s.balanceDue > 0) return false;
      if (_statusFilter == SalesStatusFilter.due && s.balanceDue <= 0) return false;
      if (_statusFilter == SalesStatusFilter.advance &&
          (s.balanceDue <= 0 || s.totalPaid <= 0)) return false;
      if (_statusFilter == SalesStatusFilter.unpaid &&
          (s.balanceDue <= 0 || s.totalPaid > 0)) return false;

      if (q.isEmpty) return true;
      return s.customerName.toLowerCase().contains(q) ||
          s.customerPhone.toLowerCase().contains(q) ||
          s.productName.toLowerCase().contains(q) ||
          s.productCode.toLowerCase().contains(q) ||
          s.receiptNo.toLowerCase().contains(q);
    }).toList();

    list.sort((a, b) {
      switch (_sortBy) {
        case _SortOption.oldest:
          return a.createdAt.compareTo(b.createdAt);
        case _SortOption.amountDesc:
          return b.soldPrice.compareTo(a.soldPrice);
        case _SortOption.dueDesc:
          return b.balanceDue.compareTo(a.balanceDue);
        case _SortOption.newest:
          return b.createdAt.compareTo(a.createdAt);
      }
    });
    return list;
  }

  Future<void> _exportCsv(List<SaleRecord> filtered) async {
    try {
      final csv = LedgerRepository.buildSalesCsv(filtered);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/filtered-sales-receipts.csv');
      await file.writeAsString(csv, flush: true);
      await Share.shareXFiles([XFile(file.path, mimeType: 'text/csv')]);
      if (mounted) {
        showAppToast(context, 'Exported ${filtered.length} receipt(s) to CSV.');
      }
    } catch (_) {
      if (mounted) showAppToast(context, 'Could not export CSV.', isError: true);
    }
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final now = DateTime.now();
    final initial = (isFrom ? _fromDate : _toDate) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isFrom) {
          _fromDate = picked;
        } else {
          _toDate = picked;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = widget.settings.currencySymbol;
    final filtered = _filtered;

    int paidCount = 0, advCount = 0, unpaidCount = 0;
    for (final s in widget.sales) {
      if (s.paymentStatus == 'paid' || s.balanceDue <= 0) {
        paidCount++;
      } else if (s.paymentStatus == 'advance' || s.totalPaid > 0) {
        advCount++;
      } else {
        unpaidCount++;
      }
    }

    final grossSales = filtered.fold<double>(0, (s, r) => s + r.soldPrice);
    final totalCollected = filtered.fold<double>(0, (s, r) => s + r.totalPaid);
    final totalDue = filtered.fold<double>(0, (s, r) => s + r.balanceDue);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      children: [
        // Header
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sales Ledger',
                    style: AppTypography.display(
                      size: 26,
                      weight: FontWeight.w700,
                      color: context.textPrimary,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Filter orders and receipts by date range, paid, advance paid, or unpaid status.',
                    style: AppTypography.sans(size: 13.5, color: context.textMuted),
                  ),
                ],
              ),
            ),
            if (filtered.isNotEmpty) ...[
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => _exportCsv(filtered),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  side: BorderSide(color: context.borderStrongColor),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.download_outlined, size: 15),
                label: Text('CSV', style: AppTypography.sans(size: 12.5, weight: FontWeight.w600)),
              ),
            ],
          ],
        ),
        const SizedBox(height: 18),

        // KPI Row
        Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _kpiCard(
                    context,
                    _hasActiveFilters ? 'Matching Orders' : 'Total Orders',
                    '${filtered.length}',
                    context.textPrimary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _kpiCard(
                    context,
                    'Sold Value',
                    formatCurrency(grossSales, cur),
                    context.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _kpiCard(
                    context,
                    'Collected',
                    formatCurrency(totalCollected, cur),
                    context.emeraldText,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _kpiCard(
                    context,
                    'Remaining Due',
                    formatCurrency(totalDue, cur),
                    context.amberText,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Filters panel
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search customer, phone, receipt #, product...',
                  prefixIcon: Icon(Icons.search_rounded, size: 20, color: context.textMuted),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.close_rounded, size: 18, color: context.textMuted),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<_SortOption>(
                      value: _sortBy,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                      items: const [
                        DropdownMenuItem(value: _SortOption.newest, child: Text('Newest First')),
                        DropdownMenuItem(value: _SortOption.oldest, child: Text('Oldest First')),
                        DropdownMenuItem(value: _SortOption.amountDesc, child: Text('Highest Amount')),
                        DropdownMenuItem(value: _SortOption.dueDesc, child: Text('Highest Due')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _sortBy = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => _groupByDate = !_groupByDate),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                      child: Row(
                        children: [
                          Checkbox(
                            value: _groupByDate,
                            onChanged: (v) => setState(() => _groupByDate = v ?? true),
                            activeColor: AppColors.primary,
                            visualDensity: VisualDensity.compact,
                          ),
                          Text('Group by date',
                              style: AppTypography.sans(
                                  size: 12.5,
                                  weight: FontWeight.w500,
                                  color: context.textSecondary)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Status chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: context.surfaceAltColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      _statusTab(context, SalesStatusFilter.all, 'All (${widget.sales.length})'),
                      _statusTab(context, SalesStatusFilter.paid, 'Paid ($paidCount)'),
                      _statusTab(context, SalesStatusFilter.advance, 'Advance ($advCount)'),
                      _statusTab(context, SalesStatusFilter.unpaid, 'Unpaid ($unpaidCount)'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Divider(color: context.borderColor),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.calendar_today_outlined, size: 14, color: context.textMuted),
                      const SizedBox(width: 4),
                      Text('Date:',
                          style: AppTypography.sans(
                              size: 12, weight: FontWeight.w500, color: context.textMuted)),
                    ],
                  ),
                  _dateChip(context, _DatePreset.all, 'All Dates'),
                  _dateChip(context, _DatePreset.today, 'Today'),
                  _dateChip(context, _DatePreset.d7, 'Last 7 Days'),
                  _dateChip(context, _DatePreset.month, 'This Month'),
                  _dateChip(context, _DatePreset.custom, 'Custom'),
                  if (_hasActiveFilters)
                    TextButton(
                      onPressed: _resetFilters,
                      child: Text(
                        'Reset filters',
                        style: AppTypography.sans(
                            size: 12, weight: FontWeight.w600, color: context.primaryAccent),
                      ),
                    ),
                ],
              ),
              if (_datePreset == _DatePreset.custom) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickDate(isFrom: true),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          side: BorderSide(color: context.borderStrongColor),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.event, size: 15),
                        label: Text(
                          _fromDate == null
                              ? 'From Date'
                              : formatDateShort(_fromDate!.toIso8601String()),
                          style: AppTypography.mono(size: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickDate(isFrom: false),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          side: BorderSide(color: context.borderStrongColor),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        icon: const Icon(Icons.event, size: 15),
                        label: Text(
                          _toDate == null
                              ? 'To Date'
                              : formatDateShort(_toDate!.toIso8601String()),
                          style: AppTypography.mono(size: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),

        // List / Grouped list
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: context.borderStrongColor),
            ),
            child: Column(
              children: [
                Icon(Icons.receipt_long_outlined, size: 40, color: context.textMuted),
                const SizedBox(height: 12),
                Text(
                  widget.sales.isEmpty
                      ? 'No sales recorded yet'
                      : 'No receipts match these filters',
                  style: AppTypography.display(
                    size: 18,
                    weight: FontWeight.w600,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.sales.isEmpty
                      ? 'Open the Products tab and tap any product card to record a sale.'
                      : 'Adjust the date range, payment status, or search term.',
                  style: AppTypography.sans(size: 13.5, color: context.textMuted),
                  textAlign: TextAlign.center,
                ),
                if (_hasActiveFilters) ...[
                  const SizedBox(height: 14),
                  OutlinedButton(
                    onPressed: _resetFilters,
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: context.borderStrongColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Clear Filters'),
                  ),
                ],
              ],
            ),
          )
        else if (_groupByDate &&
            (_sortBy == _SortOption.newest || _sortBy == _SortOption.oldest))
          ..._buildGroupedSections(context, filtered, cur)
        else
          ...filtered.map((s) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildSaleCard(context, s, cur),
              )),
      ],
    );
  }

  List<Widget> _buildGroupedSections(
    BuildContext context,
    List<SaleRecord> filtered,
    String cur,
  ) {
    final groups = <String, List<SaleRecord>>{};
    for (final s in filtered) {
      final key = localDateKey(s.createdAt);
      groups.putIfAbsent(key, () => []).add(s);
    }

    final widgets = <Widget>[];
    for (final entry in groups.entries) {
      final items = entry.value;
      final collected = items.fold<double>(0, (s, r) => s + r.totalPaid);
      final due = items.fold<double>(0, (s, r) => s + r.balanceDue);

      widgets.add(
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: formatDateShort(items.first.createdAt),
                          style: AppTypography.sans(
                              size: 12.5,
                              weight: FontWeight.w700,
                              color: context.textPrimary),
                        ),
                        TextSpan(
                          text: '  ${items.length} order${items.length == 1 ? '' : 's'}',
                          style: AppTypography.sans(size: 12, color: context.textMuted),
                        ),
                      ],
                    ),
                  ),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'Collected ${formatCurrency(collected, cur)}',
                          style: AppTypography.mono(
                              size: 11.5, color: context.emeraldText),
                        ),
                        if (due > 0)
                          TextSpan(
                            text: ' · Due ${formatCurrency(due, cur)}',
                            style: AppTypography.mono(
                                size: 11.5, color: context.amberText),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Divider(color: context.borderColor),
            ],
          ),
        ),
      );

      for (final sale in items) {
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _buildSaleCard(context, sale, cur),
          ),
        );
      }
    }
    return widgets;
  }

  Widget _buildSaleCard(BuildContext context, SaleRecord sale, String cur) {
    final isDue = sale.balanceDue > 0;
    final isUnpaid = isDue && sale.totalPaid <= 0;
    final confirmingDelete = _confirmDeleteId == sale.id;

    final statusColor = isUnpaid
        ? context.redText
        : isDue
            ? context.amberText
            : context.emeraldText;
    final statusText = isUnpaid
        ? 'Unpaid · Pending Delivery'
        : isDue
            ? '${getPaymentStatusLabel(sale.paymentStatus)} · Pending Delivery'
            : 'Paid · Delivered';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 2,
            children: [
              Text(
                sale.receiptNo,
                style: AppTypography.mono(
                  size: 12,
                  weight: FontWeight.w600,
                  color: context.primaryAccent,
                ),
              ),
              Text('·', style: TextStyle(color: context.textMuted)),
              Text(
                formatDateTime(sale.createdAt),
                style: AppTypography.mono(size: 11.5, color: context.textMuted),
              ),
              Text('·', style: TextStyle(color: context.textMuted)),
              Text(
                statusText,
                style: AppTypography.sans(
                  size: 12,
                  weight: FontWeight.w700,
                  color: statusColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sale.customerName,
                      style: AppTypography.display(
                        size: 17,
                        weight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                    Text(
                      sale.customerPhone,
                      style: AppTypography.mono(size: 12, color: context.textMuted),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${sale.productName} (${sale.productCode} × ${sale.quantity})',
                      style: AppTypography.sans(size: 13.5, color: context.textSecondary),
                    ),
                    if (sale.paymentDescription.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        '${sale.paymentMode} · ${sale.paymentDescription}',
                        style: AppTypography.sans(size: 12, color: context.textMuted),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatCurrency(sale.soldPrice, cur),
                    style: AppTypography.mono(
                      size: 19,
                      weight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                  ),
                  Text(
                    sale.discountAmount > 0
                        ? 'Orig ${formatCurrency(sale.originalPrice, cur)} (${sale.discountPercent.toStringAsFixed(1)}% off)'
                        : 'Orig ${formatCurrency(sale.originalPrice, cur)}',
                    style: AppTypography.mono(
                      size: 11,
                      color: sale.discountAmount > 0
                          ? context.emeraldText
                          : context.textMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'Paid ${formatCurrency(sale.totalPaid, cur)}',
                          style: AppTypography.mono(
                              size: 11.5, color: context.textSecondary),
                        ),
                        if (isDue)
                          TextSpan(
                            text: ' · Due ${formatCurrency(sale.balanceDue, cur)}',
                            style: AppTypography.mono(
                              size: 11.5,
                              weight: FontWeight.w700,
                              color: isUnpaid ? context.redText : context.amberText,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(color: context.borderColor),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: () => widget.onViewReceipt(sale),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.receipt_long_outlined, size: 15),
                label: Text('View Receipt',
                    style: AppTypography.sans(
                        size: 12, weight: FontWeight.w600, color: Colors.white)),
              ),
              if (isDue)
                OutlinedButton.icon(
                  onPressed: () => widget.onSettlePayment(sale),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: context.isDark
                        ? const Color(0xFF052E16).withValues(alpha: 0.45)
                        : AppColors.emeraldBgLight,
                    side: BorderSide(
                      color: context.isDark
                          ? const Color(0xFF166534)
                          : AppColors.emeraldBorderLight,
                    ),
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: Icon(Icons.check_circle_outline,
                      size: 15, color: context.emeraldText),
                  label: Text('Mark Paid',
                      style: AppTypography.sans(
                          size: 12,
                          weight: FontWeight.w600,
                          color: context.emeraldText)),
                ),
              OutlinedButton.icon(
                onPressed: () => widget.onRepeatSale(sale),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 38),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  side: BorderSide(color: context.borderStrongColor),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: Icon(Icons.replay_rounded, size: 15, color: context.textSecondary),
                label: Text('Repeat',
                    style: AppTypography.sans(
                        size: 12,
                        weight: FontWeight.w500,
                        color: context.textSecondary)),
              ),
              if (confirmingDelete)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () => setState(() => _confirmDeleteId = null),
                      child: const Text('Cancel', style: TextStyle(fontSize: 12)),
                    ),
                    FilledButton(
                      onPressed: () async {
                        await widget.onDeleteSale(sale.id);
                        if (mounted) setState(() => _confirmDeleteId = null);
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.red,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: const Text('Delete', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                )
              else
                IconButton(
                  onPressed: () => setState(() => _confirmDeleteId = sale.id),
                  tooltip: 'Delete record',
                  icon: Icon(Icons.delete_outline_rounded, size: 18, color: context.textMuted),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kpiCard(BuildContext context, String label, String value, Color color) {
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
            style: AppTypography.mono(size: 19, weight: FontWeight.w700, color: color),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _statusTab(BuildContext context, SalesStatusFilter id, String label) {
    final active = _statusFilter == id;
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: () => setState(() => _statusFilter = id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? context.surfaceColor : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: AppTypography.sans(
            size: 12.5,
            weight: FontWeight.w600,
            color: active ? context.textPrimary : context.textMuted,
          ),
        ),
      ),
    );
  }

  Widget _dateChip(BuildContext context, _DatePreset preset, String label) {
    final active = _datePreset == preset;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => setState(() => _datePreset = preset),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: active ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: active ? null : Border.all(color: context.borderStrongColor),
        ),
        child: Text(
          label,
          style: AppTypography.sans(
            size: 12,
            weight: FontWeight.w500,
            color: active ? Colors.white : context.textSecondary,
          ),
        ),
      ),
    );
  }
}
