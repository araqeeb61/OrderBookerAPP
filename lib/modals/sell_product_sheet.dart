import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/product_image.dart';

class SellProductSheet extends StatefulWidget {
  final Product product;
  final SaleRecord? repeatFromSale;
  final BusinessSettings settings;
  final Future<SaleRecord> Function({
    required Product product,
    required int quantity,
    required double soldPrice,
    required String customerName,
    required String customerPhone,
    required String customerAddress,
    required double advancePaid,
    required String paymentMode,
    required String paymentDescription,
    required bool deliveredImmediately,
  }) onConfirmSale;

  const SellProductSheet({
    super.key,
    required this.product,
    this.repeatFromSale,
    required this.settings,
    required this.onConfirmSale,
  });

  static Future<SaleRecord?> show(
    BuildContext context, {
    required Product product,
    SaleRecord? repeatFromSale,
    required BusinessSettings settings,
    required Future<SaleRecord> Function({
      required Product product,
      required int quantity,
      required double soldPrice,
      required String customerName,
      required String customerPhone,
      required String customerAddress,
      required double advancePaid,
      required String paymentMode,
      required String paymentDescription,
      required bool deliveredImmediately,
    }) onConfirmSale,
  }) {
    return showModalBottomSheet<SaleRecord>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SellProductSheet(
        product: product,
        repeatFromSale: repeatFromSale,
        settings: settings,
        onConfirmSale: onConfirmSale,
      ),
    );
  }

  @override
  State<SellProductSheet> createState() => _SellProductSheetState();
}

class _SellProductSheetState extends State<SellProductSheet> {
  final _customerNameCtrl = TextEditingController();
  final _customerPhoneCtrl = TextEditingController();
  final _customerAddressCtrl = TextEditingController();
  final _soldPriceCtrl = TextEditingController();
  final _advanceCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  int _quantity = 1;
  bool _fullDelivery = false;
  String _paymentMode = 'Cash';
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final rep = widget.repeatFromSale;
    _quantity = rep?.quantity ?? 1;
    final origTotal = roundMoney(widget.product.originalPrice * _quantity);
    final initSold = rep?.soldPrice ?? origTotal;
    _soldPriceCtrl.text = _cleanNum(initSold);
    _customerNameCtrl.text = rep?.customerName ?? '';
    _customerPhoneCtrl.text = rep?.customerPhone ?? '';
    _customerAddressCtrl.text = rep?.customerAddress ?? '';
    _advanceCtrl.text = _cleanNum(roundMoney(origTotal * 0.5));
    _paymentMode = rep?.paymentMode ?? 'Cash';
    _descCtrl.text = rep?.paymentDescription ?? '';

    _soldPriceCtrl.addListener(() => setState(() {}));
    _advanceCtrl.addListener(() => setState(() {}));
  }

  String _cleanNum(double n) =>
      n == n.roundToDouble() ? n.toInt().toString() : n.toStringAsFixed(2);

  @override
  void dispose() {
    _customerNameCtrl.dispose();
    _customerPhoneCtrl.dispose();
    _customerAddressCtrl.dispose();
    _soldPriceCtrl.dispose();
    _advanceCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  double get _origTotal => roundMoney(widget.product.originalPrice * _quantity);

  double get _soldPrice {
    final v = double.tryParse(_soldPriceCtrl.text.trim());
    return (v != null && v >= 0) ? roundMoney(v) : 0;
  }

  DiscountResult get _discount => calculateDiscount(_origTotal, _soldPrice);

  double get _advancePaid {
    if (_fullDelivery) return _soldPrice;
    final v = double.tryParse(_advanceCtrl.text.trim());
    if (v == null || v < 0) return 0;
    return v > _soldPrice ? _soldPrice : roundMoney(v);
  }

  double get _balanceDue => roundMoney((_soldPrice - _advancePaid).clamp(0, double.infinity));

  void _adjustQuantity(int delta) {
    final nextQty = (_quantity + delta).clamp(1, 9999);
    final prevOrig = roundMoney(widget.product.originalPrice * _quantity);
    final nextOrig = roundMoney(widget.product.originalPrice * nextQty);
    final syncSold = (_soldPrice - prevOrig).abs() < 0.01;
    setState(() {
      _quantity = nextQty;
      if (syncSold) {
        _soldPriceCtrl.text = _cleanNum(nextOrig);
      }
    });
  }

  void _applyAdvancePct(int pct) {
    if (pct >= 100) {
      setState(() {
        _fullDelivery = true;
        _advanceCtrl.text = _cleanNum(_soldPrice);
      });
    } else {
      setState(() {
        _fullDelivery = false;
        _advanceCtrl.text = _cleanNum(roundMoney((_soldPrice * pct) / 100));
      });
    }
  }

  Future<void> _handleSubmit() async {
    setState(() => _error = null);
    if (_customerNameCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Customer name is required.');
      return;
    }
    if (_customerPhoneCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Customer contact number is required.');
      return;
    }
    final soldParsed = double.tryParse(_soldPriceCtrl.text.trim());
    if (soldParsed == null || soldParsed < 0) {
      setState(() => _error = 'Enter a valid sold price.');
      return;
    }

    setState(() => _submitting = true);
    try {
      final sale = await widget.onConfirmSale(
        product: widget.product,
        quantity: _quantity,
        soldPrice: _soldPrice,
        customerName: _customerNameCtrl.text.trim(),
        customerPhone: _customerPhoneCtrl.text.trim(),
        customerAddress: _customerAddressCtrl.text.trim(),
        advancePaid: _advancePaid,
        paymentMode: _paymentMode,
        paymentDescription: _descCtrl.text.trim(),
        deliveredImmediately: _fullDelivery,
      );
      if (mounted) Navigator.of(context).pop(sale);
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
    final disc = _discount;

    return Container(
      margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 16),
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Sticky Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(
              children: [
                if (widget.product.imageDataUrl != null &&
                    widget.product.imageDataUrl!.isNotEmpty) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 48,
                      height: 48,
                      child: StoredImageView(source: widget.product.imageDataUrl),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${widget.product.productCode} · Unit Price ${formatCurrency(widget.product.originalPrice, cur)}',
                        style: AppTypography.mono(size: 11.5, color: context.textMuted),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.product.name,
                        style: AppTypography.display(
                          size: 17,
                          weight: FontWeight.w700,
                          color: context.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
          ),
          Divider(color: context.borderColor),

          // Scrollable body
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Customer Details',
                      style: AppTypography.sans(
                          size: 14, weight: FontWeight.w700, color: context.textPrimary)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label(context, 'Customer Name *'),
                            const SizedBox(height: 4),
                            TextField(
                              controller: _customerNameCtrl,
                              autofocus: true,
                              decoration: const InputDecoration(hintText: 'Full name'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label(context, 'Contact Number *'),
                            const SizedBox(height: 4),
                            TextField(
                              controller: _customerPhoneCtrl,
                              keyboardType: TextInputType.phone,
                              style: AppTypography.mono(size: 13.5, color: context.textPrimary),
                              decoration: const InputDecoration(hintText: 'Phone / WhatsApp'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _label(context, 'Delivery Address (Optional)'),
                  const SizedBox(height: 4),
                  TextField(
                    controller: _customerAddressCtrl,
                    decoration: const InputDecoration(hintText: 'Street, apartment, or city'),
                  ),

                  const SizedBox(height: 20),
                  Divider(color: context.borderColor),
                  const SizedBox(height: 16),

                  // Pricing & Auto Discount
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text('Pricing & Auto Discount',
                            style: AppTypography.sans(
                                size: 14, weight: FontWeight.w700, color: context.textPrimary)),
                      ),
                      Row(
                        children: [
                          Text('Qty', style: AppTypography.sans(size: 12, color: context.textMuted)),
                          const SizedBox(width: 8),
                          IconButton.outlined(
                            onPressed: () => _adjustQuantity(-1),
                            style: IconButton.styleFrom(
                              minimumSize: const Size(34, 34),
                              padding: EdgeInsets.zero,
                              side: BorderSide(color: context.borderStrongColor),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.remove, size: 16),
                          ),
                          SizedBox(
                            width: 32,
                            child: Text(
                              '$_quantity',
                              textAlign: TextAlign.center,
                              style: AppTypography.mono(
                                  size: 14, weight: FontWeight.w700, color: context.textPrimary),
                            ),
                          ),
                          IconButton.outlined(
                            onPressed: () => _adjustQuantity(1),
                            style: IconButton.styleFrom(
                              minimumSize: const Size(34, 34),
                              padding: EdgeInsets.zero,
                              side: BorderSide(color: context.borderStrongColor),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            icon: const Icon(Icons.add, size: 16),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label(context, 'Original Price (Auto)'),
                            const SizedBox(height: 4),
                            Container(
                              height: 46,
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              alignment: Alignment.centerLeft,
                              decoration: BoxDecoration(
                                color: context.surfaceAltColor,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: context.borderColor),
                              ),
                              child: Text(
                                formatCurrency(_origTotal, cur),
                                style: AppTypography.mono(size: 14, color: context.textSecondary),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label(context, 'Sold Price ($cur) *'),
                            const SizedBox(height: 4),
                            TextField(
                              controller: _soldPriceCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              style: AppTypography.mono(
                                  size: 14, weight: FontWeight.w700, color: context.textPrimary),
                              decoration: const InputDecoration(hintText: 'Agreed price'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                    decoration: BoxDecoration(
                      color: context.bgColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.borderColor),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          disc.discountAmount >= 0
                              ? 'Auto-Calculated Discount'
                              : 'Above Original Price',
                          style: AppTypography.sans(size: 13, color: context.textSecondary),
                        ),
                        Text(
                          disc.discountAmount >= 0
                              ? '${formatCurrency(disc.discountAmount, cur)} (${disc.discountPercent.toStringAsFixed(1)}% off)'
                              : '+${formatCurrency(disc.discountAmount.abs(), cur)} (+${disc.discountPercent.abs().toStringAsFixed(1)}%)',
                          style: AppTypography.mono(
                            size: 13,
                            weight: FontWeight.w700,
                            color: disc.discountAmount > 0
                                ? context.emeraldText
                                : disc.discountAmount < 0
                                    ? context.amberText
                                    : context.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),
                  Divider(color: context.borderColor),
                  const SizedBox(height: 16),

                  // Payment & Delivery Terms
                  Text('Payment & Delivery Terms',
                      style: AppTypography.sans(
                          size: 14, weight: FontWeight.w700, color: context.textPrimary)),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: context.surfaceAltColor,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        _segmentBtn(
                          context,
                          label: 'Advance Order',
                          active: !_fullDelivery,
                          onTap: () => setState(() => _fullDelivery = false),
                        ),
                        _segmentBtn(
                          context,
                          label: 'Paid & Delivered',
                          active: _fullDelivery,
                          onTap: () => setState(() => _fullDelivery = true),
                        ),
                      ],
                    ),
                  ),

                  if (!_fullDelivery) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label(context, 'Advance Received ($cur)'),
                              const SizedBox(height: 4),
                              TextField(
                                controller: _advanceCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                style: AppTypography.mono(
                                    size: 14, weight: FontWeight.w700, color: context.textPrimary),
                                decoration: const InputDecoration(hintText: '0.00'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label(context, 'Balance on Delivery'),
                              const SizedBox(height: 4),
                              Container(
                                height: 46,
                                padding: const EdgeInsets.symmetric(horizontal: 14),
                                alignment: Alignment.centerLeft,
                                decoration: BoxDecoration(
                                  color: context.isDark
                                      ? const Color(0xFF451A03).withValues(alpha: 0.45)
                                      : AppColors.amberBgLight,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: context.isDark
                                        ? const Color(0xFF92400E)
                                        : AppColors.amberBorderLight,
                                  ),
                                ),
                                child: Text(
                                  formatCurrency(_balanceDue, cur),
                                  style: AppTypography.mono(
                                      size: 14, weight: FontWeight.w700, color: context.amberText),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text('Quick set:',
                            style: AppTypography.sans(size: 12, color: context.textMuted)),
                        for (final pct in [0, 25, 50, 75, 100])
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => _applyAdvancePct(pct),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: context.borderStrongColor),
                              ),
                              child: Text(
                                pct == 100 ? 'Full' : '$pct%',
                                style: AppTypography.sans(
                                  size: 12,
                                  weight: FontWeight.w500,
                                  color: context.textSecondary,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 14),
                  _label(context, 'Payment Mode'),
                  const SizedBox(height: 4),
                  DropdownButtonFormField<String>(
                    value: _paymentMode,
                    items: kPaymentModes
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _paymentMode = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  _label(context, 'Payment Description / Reference'),
                  const SizedBox(height: 4),
                  TextField(
                    controller: _descCtrl,
                    decoration: const InputDecoration(
                      hintText: 'e.g. Ref #4821, balance on delivery',
                    ),
                  ),

                  const SizedBox(height: 10),
                  Text(
                    'Timestamp is recorded automatically when you tap Mark as Sold.',
                    style: AppTypography.sans(size: 12, color: context.textMuted),
                  ),

                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: context.isDark
                            ? const Color(0xFF450A0A)
                            : AppColors.redBgLight,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: context.isDark
                              ? const Color(0xFF7F1D1D)
                              : AppColors.redBorderLight,
                        ),
                      ),
                      child: Text(
                        _error!,
                        style: AppTypography.sans(
                            size: 13, weight: FontWeight.w500, color: context.redText),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // Sticky bottom bar
          Container(
            padding: EdgeInsets.fromLTRB(
              20,
              12,
              20,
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
                      Text(
                        _fullDelivery ? 'Paid in full' : 'Advance now',
                        style: AppTypography.sans(size: 11.5, color: context.textMuted),
                      ),
                      Text(
                        formatCurrency(_advancePaid, cur),
                        style: AppTypography.mono(
                          size: 17,
                          weight: FontWeight.w700,
                          color: context.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    side: BorderSide(color: context.borderStrongColor),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _submitting ? null : _handleSubmit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    _submitting ? 'Saving...' : 'Mark as Sold',
                    style: AppTypography.sans(weight: FontWeight.w600, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _label(BuildContext context, String text) {
    return Text(
      text,
      style: AppTypography.sans(
        size: 12,
        weight: FontWeight.w500,
        color: context.textSecondary,
      ),
    );
  }

  Widget _segmentBtn(
    BuildContext context, {
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Container(
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? context.surfaceColor : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: AppTypography.sans(
              size: 13,
              weight: FontWeight.w600,
              color: active ? context.textPrimary : context.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
