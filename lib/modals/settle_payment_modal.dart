import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';

class SettlePaymentModal extends StatefulWidget {
  final SaleRecord sale;
  final BusinessSettings settings;
  final Future<SaleRecord> Function({
    required String saleId,
    required double amount,
    required String mode,
    required String note,
    required bool markDelivered,
  }) onConfirm;

  const SettlePaymentModal({
    super.key,
    required this.sale,
    required this.settings,
    required this.onConfirm,
  });

  static Future<SaleRecord?> show(
    BuildContext context, {
    required SaleRecord sale,
    required BusinessSettings settings,
    required Future<SaleRecord> Function({
      required String saleId,
      required double amount,
      required String mode,
      required String note,
      required bool markDelivered,
    }) onConfirm,
  }) {
    return showModalBottomSheet<SaleRecord>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SettlePaymentModal(
        sale: sale,
        settings: settings,
        onConfirm: onConfirm,
      ),
    );
  }

  @override
  State<SettlePaymentModal> createState() => _SettlePaymentModalState();
}

class _SettlePaymentModalState extends State<SettlePaymentModal> {
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController(text: 'Final balance paid on delivery');
  String _mode = 'Cash';
  bool _markDelivered = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final due = widget.sale.balanceDue;
    _amountCtrl.text = due == due.roundToDouble() ? due.toInt().toString() : due.toStringAsFixed(2);
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    final amount = double.tryParse(_amountCtrl.text.trim());
    if (amount == null || amount < 0) {
      setState(() => _error = 'Enter a valid payment amount.');
      return;
    }
    if (amount == 0 && !_markDelivered) {
      setState(() => _error = 'Enter an amount greater than 0 or mark as delivered.');
      return;
    }

    setState(() => _submitting = true);
    try {
      final clamped = amount > widget.sale.balanceDue ? widget.sale.balanceDue : amount;
      final updated = await widget.onConfirm(
        saleId: widget.sale.id,
        amount: clamped,
        mode: _mode,
        note: _noteCtrl.text.trim(),
        markDelivered: _markDelivered || amount >= widget.sale.balanceDue - 0.01,
      );
      if (mounted) Navigator.of(context).pop(updated);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceFirst('Exception: ', '');
          _submitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = widget.settings.currencySymbol;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: context.borderColor),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          20 + MediaQuery.of(context).padding.bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.sale.receiptNo,
                        style: AppTypography.mono(size: 11.5, color: context.textMuted),
                      ),
                      Text(
                        'Collect Delivery Payment',
                        style: AppTypography.display(
                          size: 18,
                          weight: FontWeight.w700,
                          color: context.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: context.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: context.isDark
                    ? const Color(0xFF451A03).withValues(alpha: 0.4)
                    : AppColors.amberBgLight,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: context.isDark
                      ? const Color(0xFF92400E)
                      : AppColors.amberBorderLight,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Remaining Balance',
                            style: AppTypography.sans(
                                size: 12,
                                weight: FontWeight.w600,
                                color: context.amberText)),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.sale.customerName} · ${widget.sale.productName}',
                          style: AppTypography.sans(size: 12, color: context.textSecondary),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    formatCurrency(widget.sale.balanceDue, cur),
                    style: AppTypography.mono(
                      size: 19,
                      weight: FontWeight.w700,
                      color: context.amberText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Amount Collected Now ($cur)',
                    style: AppTypography.sans(
                        size: 12.5, weight: FontWeight.w500, color: context.textSecondary)),
                TextButton(
                  onPressed: () {
                    final due = widget.sale.balanceDue;
                    _amountCtrl.text =
                        due == due.roundToDouble() ? due.toInt().toString() : due.toStringAsFixed(2);
                  },
                  child: Text('Fill full balance',
                      style: AppTypography.sans(
                          size: 12, weight: FontWeight.w600, color: context.primaryAccent)),
                ),
              ],
            ),
            TextField(
              controller: _amountCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: AppTypography.mono(
                  size: 15, weight: FontWeight.w700, color: context.textPrimary),
            ),
            const SizedBox(height: 14),
            Text('Payment Mode',
                style: AppTypography.sans(
                    size: 12.5, weight: FontWeight.w500, color: context.textSecondary)),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: _mode,
              items: kPaymentModes
                  .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _mode = v);
              },
            ),
            const SizedBox(height: 14),
            Text('Payment Description',
                style: AppTypography.sans(
                    size: 12.5, weight: FontWeight.w500, color: context.textSecondary)),
            const SizedBox(height: 6),
            TextField(
              controller: _noteCtrl,
              decoration: const InputDecoration(hintText: 'e.g. Received on doorstep delivery'),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              value: _markDelivered,
              onChanged: (v) => setState(() => _markDelivered = v ?? true),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: AppColors.primary,
              title: Text(
                'Mark order as Delivered',
                style: AppTypography.sans(size: 14, color: context.textPrimary),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: context.isDark ? const Color(0xFF450A0A) : AppColors.redBgLight,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: context.isDark ? const Color(0xFF7F1D1D) : AppColors.redBorderLight,
                  ),
                ),
                child: Text(_error!,
                    style: AppTypography.sans(size: 12.5, color: context.redText)),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    side: BorderSide(color: context.borderStrongColor),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 10),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(130, 44),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    _submitting ? 'Saving...' : 'Save Payment',
                    style: AppTypography.sans(weight: FontWeight.w600, color: Colors.white),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
