import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../utils/receipt_renderer.dart';
import '../widgets/product_image.dart';
import '../widgets/toast_helper.dart';

class ReceiptModal extends StatefulWidget {
  final SaleRecord sale;
  final BusinessSettings settings;
  final Future<SaleRecord?> Function(SaleRecord sale) onCollectPayment;

  const ReceiptModal({
    super.key,
    required this.sale,
    required this.settings,
    required this.onCollectPayment,
  });

  static Future<void> show(
    BuildContext context, {
    required SaleRecord sale,
    required BusinessSettings settings,
    required Future<SaleRecord?> Function(SaleRecord sale) onCollectPayment,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ReceiptModal(
        sale: sale,
        settings: settings,
        onCollectPayment: onCollectPayment,
      ),
    );
  }

  @override
  State<ReceiptModal> createState() => _ReceiptModalState();
}

class _ReceiptModalState extends State<ReceiptModal> {
  late SaleRecord _sale;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _sale = widget.sale;
  }

  Future<void> _handlePrintPdf() async {
    setState(() => _exporting = true);
    try {
      final pdfBytes = await ReceiptRenderer.buildReceiptPdf(_sale, widget.settings);
      await Printing.layoutPdf(
        name: '${_sale.receiptNo}.pdf',
        onLayout: (_) async => pdfBytes,
      );
    } catch (e) {
      if (mounted) showAppToast(context, 'Could not open print preview.', isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _handleSavePng() async {
    setState(() => _exporting = true);
    try {
      final pngBytes = await ReceiptRenderer.renderReceiptToPng(_sale, widget.settings);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${_sale.receiptNo}.png');
      await file.writeAsBytes(pngBytes, flush: true);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        subject: '${widget.settings.businessName} — ${_sale.receiptNo}',
      );
    } catch (_) {
      if (mounted) showAppToast(context, 'Could not generate receipt image.', isError: true);
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _handleShare() async {
    final summary = ReceiptRenderer.buildReceiptSummaryText(_sale, widget.settings);
    setState(() => _exporting = true);
    try {
      final pngBytes = await ReceiptRenderer.renderReceiptToPng(_sale, widget.settings);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/${_sale.receiptNo}.png');
      await file.writeAsBytes(pngBytes, flush: true);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png')],
        text: summary,
        subject: '${widget.settings.businessName} — ${_sale.receiptNo}',
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: summary));
      if (mounted) showAppToast(context, 'Receipt summary copied to clipboard.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = widget.settings.currencySymbol;
    final isPaid = _sale.balanceDue <= 0;
    final wmOpacity = widget.settings.watermarkOpacity.clamp(0.03, 0.22);

    return Container(
      margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 16),
      decoration: BoxDecoration(
        color: context.surfaceAltColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Toolbar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            decoration: BoxDecoration(
              color: context.surfaceColor,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(bottom: BorderSide(color: context.borderColor)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilledButton.icon(
                          onPressed: _exporting ? null : _handlePrintPdf,
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.print_outlined, size: 16),
                          label: Text('Print / PDF',
                              style: AppTypography.sans(size: 12.5, weight: FontWeight.w600, color: Colors.white)),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _exporting ? null : _handleSavePng,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            side: BorderSide(color: context.borderStrongColor),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.download_outlined, size: 16),
                          label: Text('Save PNG',
                              style: AppTypography.sans(size: 12.5, weight: FontWeight.w500)),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _exporting ? null : _handleShare,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            side: BorderSide(color: context.borderStrongColor),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          icon: const Icon(Icons.share_outlined, size: 16),
                          label: Text('Share',
                              style: AppTypography.sans(size: 12.5, weight: FontWeight.w500)),
                        ),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: context.textMuted),
                ),
              ],
            ),
          ),

          // Receipt paper preview
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.lightBorder),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    // Watermark
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Center(
                          child: widget.settings.logoDataUrl != null &&
                                  widget.settings.logoDataUrl!.isNotEmpty
                              ? Opacity(
                                  opacity: wmOpacity,
                                  child: SizedBox(
                                    width: 220,
                                    height: 220,
                                    child: StoredImageView(
                                      source: widget.settings.logoDataUrl,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                )
                              : Transform.rotate(
                                  angle: -math.pi / 9,
                                  child: Text(
                                    (widget.settings.businessName.isEmpty
                                            ? 'RECEIPT'
                                            : widget.settings.businessName)
                                        .toUpperCase(),
                                    textAlign: TextAlign.center,
                                    style: AppTypography.display(
                                      size: 36,
                                      weight: FontWeight.w700,
                                      color: AppColors.primary.withValues(alpha: wmOpacity),
                                      letterSpacing: 2,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),

                    // Content
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(height: 8, color: AppColors.primary),
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Header
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (widget.settings.logoDataUrl != null &&
                                      widget.settings.logoDataUrl!.isNotEmpty) ...[
                                    Container(
                                      width: 44,
                                      height: 44,
                                      padding: const EdgeInsets.all(3),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: AppColors.lightBorder),
                                        color: Colors.white,
                                      ),
                                      child: StoredImageView(
                                        source: widget.settings.logoDataUrl,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                  ],
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          widget.settings.businessName.isEmpty
                                              ? 'Business Receipt'
                                              : widget.settings.businessName,
                                          style: AppTypography.display(
                                            size: 20,
                                            weight: FontWeight.w700,
                                            color: AppColors.lightText,
                                          ),
                                        ),
                                        if (widget.settings.tagline.isNotEmpty)
                                          Text(
                                            widget.settings.tagline,
                                            style: AppTypography.sans(
                                              size: 11.5,
                                              color: AppColors.lightTextSecondary,
                                            ),
                                          ),
                                        const SizedBox(height: 2),
                                        Text(
                                          [widget.settings.phone, widget.settings.address]
                                              .where((e) => e.isNotEmpty)
                                              .join(' · '),
                                          style: AppTypography.sans(
                                            size: 11,
                                            color: AppColors.lightTextMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    _sale.receiptNo,
                                    style: AppTypography.mono(
                                      size: 12,
                                      weight: FontWeight.w700,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                  Text(
                                    isPaid && _sale.deliveryStatus == 'delivered'
                                        ? 'Paid in Full · Delivered'
                                        : getPaymentStatusLabel(_sale.paymentStatus),
                                    style: AppTypography.sans(
                                      size: 12,
                                      weight: FontWeight.w700,
                                      color: isPaid ? AppColors.emerald : AppColors.amber,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                formatDateTime(_sale.createdAt),
                                style: AppTypography.mono(
                                  size: 11,
                                  color: AppColors.lightTextMuted,
                                ),
                              ),

                              const SizedBox(height: 14),
                              const Divider(color: AppColors.lightBorder),
                              const SizedBox(height: 14),

                              // Customer & delivery info
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Customer',
                                            style: AppTypography.sans(
                                                size: 11, color: AppColors.lightTextMuted)),
                                        const SizedBox(height: 2),
                                        Text(_sale.customerName,
                                            style: AppTypography.sans(
                                                size: 14,
                                                weight: FontWeight.w700,
                                                color: AppColors.lightText)),
                                        Text(_sale.customerPhone,
                                            style: AppTypography.mono(
                                                size: 12, color: AppColors.lightTextSecondary)),
                                        if (_sale.customerAddress.isNotEmpty)
                                          Text(_sale.customerAddress,
                                              style: AppTypography.sans(
                                                  size: 11.5, color: AppColors.lightTextMuted)),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text('Delivery',
                                          style: AppTypography.sans(
                                              size: 11, color: AppColors.lightTextMuted)),
                                      const SizedBox(height: 2),
                                      Text(
                                        _sale.deliveryStatus == 'delivered'
                                            ? 'Delivered'
                                            : 'Pending',
                                        style: AppTypography.sans(
                                          size: 13,
                                          weight: FontWeight.w600,
                                          color: AppColors.lightText,
                                        ),
                                      ),
                                      Text('Mode: ${_sale.paymentMode}',
                                          style: AppTypography.sans(
                                              size: 11.5, color: AppColors.lightTextMuted)),
                                    ],
                                  ),
                                ],
                              ),

                              const SizedBox(height: 16),

                              // Item table
                              Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.lightBorder),
                                ),
                                child: Column(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 8),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.vertical(top: Radius.circular(7)),
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            flex: 4,
                                            child: Text('Product',
                                                style: AppTypography.sans(
                                                    size: 11.5,
                                                    weight: FontWeight.w700,
                                                    color: AppColors.lightTextSecondary)),
                                          ),
                                          Expanded(
                                            flex: 1,
                                            child: Text('Qty',
                                                textAlign: TextAlign.center,
                                                style: AppTypography.sans(
                                                    size: 11.5,
                                                    weight: FontWeight.w700,
                                                    color: AppColors.lightTextSecondary)),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Text('Sold Price',
                                                textAlign: TextAlign.right,
                                                style: AppTypography.sans(
                                                    size: 11.5,
                                                    weight: FontWeight.w700,
                                                    color: AppColors.lightTextSecondary)),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Divider(color: AppColors.lightBorder),
                                    Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            flex: 4,
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(_sale.productName,
                                                    style: AppTypography.sans(
                                                        size: 13.5,
                                                        weight: FontWeight.w600,
                                                        color: AppColors.lightText)),
                                                Text(
                                                  '${_sale.productCode} · Orig ${formatCurrency(_sale.originalPrice, cur)}',
                                                  style: AppTypography.mono(
                                                      size: 11, color: AppColors.lightTextMuted),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Expanded(
                                            flex: 1,
                                            child: Text('${_sale.quantity}',
                                                textAlign: TextAlign.center,
                                                style: AppTypography.mono(
                                                    size: 13, color: AppColors.lightText)),
                                          ),
                                          Expanded(
                                            flex: 2,
                                            child: Text(formatCurrency(_sale.soldPrice, cur),
                                                textAlign: TextAlign.right,
                                                style: AppTypography.mono(
                                                    size: 13.5,
                                                    weight: FontWeight.w700,
                                                    color: AppColors.lightText)),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 16),

                              // Totals
                              _totalRow('Original Price', formatCurrency(_sale.originalPrice, cur)),
                              const SizedBox(height: 6),
                              _totalRow(
                                _sale.discountAmount >= 0
                                    ? 'Discount (${_sale.discountPercent.toStringAsFixed(1)}%)'
                                    : 'Price Adjustment (+${_sale.discountPercent.abs().toStringAsFixed(1)}%)',
                                _sale.discountAmount >= 0
                                    ? '- ${formatCurrency(_sale.discountAmount, cur)}'
                                    : '+ ${formatCurrency(_sale.discountAmount.abs(), cur)}',
                                valueColor: _sale.discountAmount >= 0
                                    ? AppColors.emerald
                                    : AppColors.lightText,
                              ),
                              const SizedBox(height: 8),
                              const Divider(color: AppColors.lightBorder),
                              const SizedBox(height: 8),
                              _totalRow('Final Sold Price', formatCurrency(_sale.soldPrice, cur),
                                  bold: true),
                              const SizedBox(height: 6),
                              _totalRow('Total Paid (Advance / Settled)',
                                  formatCurrency(_sale.totalPaid, cur),
                                  labelColor: AppColors.primary,
                                  valueColor: AppColors.primary),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: isPaid
                                      ? AppColors.emeraldBgLight
                                      : AppColors.amberBgLight,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isPaid
                                        ? AppColors.emeraldBorderLight
                                        : AppColors.amberBorderLight,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      isPaid ? 'Balance Due' : 'Balance on Delivery',
                                      style: AppTypography.sans(
                                        size: 13.5,
                                        weight: FontWeight.w700,
                                        color: isPaid
                                            ? const Color(0xFF166534)
                                            : const Color(0xFF92400E),
                                      ),
                                    ),
                                    Text(
                                      formatCurrency(_sale.balanceDue, cur),
                                      style: AppTypography.mono(
                                        size: 14,
                                        weight: FontWeight.w700,
                                        color: isPaid
                                            ? const Color(0xFF166534)
                                            : const Color(0xFF92400E),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              if (_sale.paymentDescription.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                const Divider(color: AppColors.lightBorder),
                                const SizedBox(height: 10),
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: 'Payment Note: ',
                                        style: AppTypography.sans(
                                            size: 12,
                                            weight: FontWeight.w700,
                                            color: AppColors.lightTextSecondary),
                                      ),
                                      TextSpan(
                                        text: _sale.paymentDescription,
                                        style: AppTypography.sans(
                                            size: 12, color: AppColors.lightTextMuted),
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              if (_sale.payments.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                Text(
                                  'Payment History',
                                  style: AppTypography.sans(
                                      size: 12,
                                      weight: FontWeight.w700,
                                      color: AppColors.lightTextSecondary),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppColors.lightBorder),
                                  ),
                                  child: Column(
                                    children: [
                                      for (int i = 0; i < _sale.payments.length; i++) ...[
                                        if (i > 0) const Divider(color: AppColors.lightBorder),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 8),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      '${_sale.payments[i].mode} · ${_sale.payments[i].note.isNotEmpty ? _sale.payments[i].note : _sale.payments[i].kind}',
                                                      style: AppTypography.sans(
                                                          size: 12,
                                                          weight: FontWeight.w500,
                                                          color: AppColors.lightText),
                                                    ),
                                                    Text(
                                                      formatDateTime(_sale.payments[i].timestamp),
                                                      style: AppTypography.mono(
                                                          size: 10.5,
                                                          color: AppColors.lightTextMuted),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              Text(
                                                formatCurrency(_sale.payments[i].amount, cur),
                                                style: AppTypography.mono(
                                                  size: 12.5,
                                                  weight: FontWeight.w700,
                                                  color: AppColors.lightText,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],

                              if (widget.settings.receiptFooter.isNotEmpty) ...[
                                const SizedBox(height: 16),
                                const Divider(color: AppColors.lightBorder),
                                const SizedBox(height: 10),
                                Text(
                                  widget.settings.receiptFooter,
                                  textAlign: TextAlign.center,
                                  style: AppTypography.sans(
                                    size: 11.5,
                                    color: AppColors.lightTextMuted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Collect balance bottom bar
          if (!isPaid)
            Container(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                12 + MediaQuery.of(context).padding.bottom,
              ),
              decoration: BoxDecoration(
                color: context.surfaceColor,
                border: Border(top: BorderSide(color: context.borderColor)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('Pending on delivery',
                            style: AppTypography.sans(size: 11.5, color: context.textMuted)),
                        Text(
                          formatCurrency(_sale.balanceDue, cur),
                          style: AppTypography.mono(
                            size: 15,
                            weight: FontWeight.w700,
                            color: context.amberText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () async {
                      final updated = await widget.onCollectPayment(_sale);
                      if (updated != null && mounted) {
                        setState(() => _sale = updated);
                      }
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.emerald,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                    label: Text(
                      'Collect Balance',
                      style: AppTypography.sans(
                          size: 13, weight: FontWeight.w600, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _totalRow(
    String label,
    String value, {
    bool bold = false,
    Color? labelColor,
    Color? valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTypography.sans(
            size: 13,
            weight: bold ? FontWeight.w700 : FontWeight.w400,
            color: labelColor ?? (bold ? AppColors.lightText : AppColors.lightTextSecondary),
          ),
        ),
        Text(
          value,
          style: AppTypography.mono(
            size: 13,
            weight: bold ? FontWeight.w700 : FontWeight.w500,
            color: valueColor ?? AppColors.lightText,
          ),
        ),
      ],
    );
  }
}
