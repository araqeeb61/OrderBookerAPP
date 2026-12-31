import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/repository.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/image_helper.dart';
import '../widgets/product_image.dart';

class ProductFormSheet extends StatefulWidget {
  final Product? editingProduct;
  final String currencySymbol;
  final Future<void> Function({
    required String name,
    required double originalPrice,
    required String productCode,
    required String imageDataUrl,
    required String category,
    required int? stockQty,
    required String notes,
  }) onSave;

  const ProductFormSheet({
    super.key,
    this.editingProduct,
    required this.currencySymbol,
    required this.onSave,
  });

  static Future<void> show(
    BuildContext context, {
    Product? editingProduct,
    required String currencySymbol,
    required Future<void> Function({
      required String name,
      required double originalPrice,
      required String productCode,
      required String imageDataUrl,
      required String category,
      required int? stockQty,
      required String notes,
    }) onSave,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ProductFormSheet(
        editingProduct: editingProduct,
        currencySymbol: currencySymbol,
        onSave: onSave,
      ),
    );
  }

  @override
  State<ProductFormSheet> createState() => _ProductFormSheetState();
}

class _ProductFormSheetState extends State<ProductFormSheet> {
  final _nameCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _categoryCtrl = TextEditingController();
  final _stockCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String? _imageDataUrl;
  bool _processingImage = false;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final editing = widget.editingProduct;
    if (editing != null) {
      _nameCtrl.text = editing.name;
      _priceCtrl.text = editing.originalPrice == editing.originalPrice.roundToDouble()
          ? editing.originalPrice.toInt().toString()
          : editing.originalPrice.toString();
      _codeCtrl.text = editing.productCode;
      _imageDataUrl = editing.imageDataUrl;
      _categoryCtrl.text = editing.category;
      _stockCtrl.text = editing.stockQty?.toString() ?? '';
      _notesCtrl.text = editing.notes;
    } else {
      _regenerateCode();
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _codeCtrl.dispose();
    _categoryCtrl.dispose();
    _stockCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _regenerateCode() async {
    try {
      final code = await LedgerRepository.previewNextProductCode();
      if (mounted) {
        setState(() => _codeCtrl.text = code);
      }
    } catch (_) {}
  }

  Future<void> _pickImage({required bool fromCamera}) async {
    setState(() {
      _error = null;
      _processingImage = true;
    });
    try {
      final dataUrl = await pickProductImageDataUrl(fromCamera: fromCamera);
      if (dataUrl != null && mounted) {
        setState(() => _imageDataUrl = dataUrl);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = 'Unable to pick image: ${e.toString()}');
      }
    } finally {
      if (mounted) setState(() => _processingImage = false);
    }
  }

  Future<void> _handleSubmit() async {
    setState(() => _error = null);
    if (_imageDataUrl == null || _imageDataUrl!.trim().isEmpty) {
      setState(() => _error = 'Product picture is required. Please take or upload a photo.');
      return;
    }
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a product name.');
      return;
    }
    final price = double.tryParse(_priceCtrl.text.trim());
    if (price == null || price < 0) {
      setState(() => _error = 'Enter a valid non-negative price.');
      return;
    }

    int? stockQty;
    final stockText = _stockCtrl.text.trim();
    if (stockText.isNotEmpty) {
      final parsed = int.tryParse(stockText);
      if (parsed == null || parsed < 0) {
        setState(() => _error = 'Stock quantity must be a whole number or left blank.');
        return;
      }
      stockQty = parsed;
    }

    setState(() => _submitting = true);
    try {
      await widget.onSave(
        name: name,
        originalPrice: price,
        productCode: _codeCtrl.text.trim().toUpperCase(),
        imageDataUrl: _imageDataUrl!,
        category: _categoryCtrl.text.trim(),
        stockQty: stockQty,
        notes: _notesCtrl.text.trim(),
      );
      if (mounted) Navigator.of(context).pop();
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
    final isEditing = widget.editingProduct != null;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      margin: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 24),
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    isEditing ? 'Edit Product' : 'Add New Product',
                    style: AppTypography.display(
                      size: 18,
                      weight: FontWeight.w700,
                      color: context.textPrimary,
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
          Divider(color: context.borderColor),

          // Scrollable Form
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _fieldLabel(context, 'Product Picture *'),
                  const SizedBox(height: 6),
                  if (_imageDataUrl != null && _imageDataUrl!.isNotEmpty)
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: context.borderStrongColor),
                        color: context.surfaceAltColor,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          AspectRatio(
                            aspectRatio: 16 / 10,
                            child: StoredImageView(source: _imageDataUrl),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              border: Border(top: BorderSide(color: context.borderColor)),
                              color: context.surfaceColor,
                            ),
                            child: Row(
                              children: [
                                _smallBtn(
                                  context,
                                  icon: Icons.camera_alt_outlined,
                                  label: 'Retake',
                                  onTap: _processingImage
                                      ? null
                                      : () => _pickImage(fromCamera: true),
                                ),
                                const SizedBox(width: 8),
                                _smallBtn(
                                  context,
                                  icon: Icons.upload_outlined,
                                  label: 'Replace',
                                  onTap: _processingImage
                                      ? null
                                      : () => _pickImage(fromCamera: false),
                                ),
                                const Spacer(),
                                TextButton.icon(
                                  onPressed: () => setState(() => _imageDataUrl = null),
                                  icon: Icon(Icons.delete_outline, size: 16, color: context.redText),
                                  label: Text(
                                    'Remove',
                                    style: AppTypography.sans(
                                      size: 12,
                                      weight: FontWeight.w600,
                                      color: context.redText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: context.borderStrongColor,
                          style: BorderStyle.solid,
                        ),
                        color: context.bgColor,
                      ),
                      child: Column(
                        children: [
                          Text(
                            _processingImage
                                ? 'Preparing photo...'
                                : 'A product picture is required before saving.',
                            style: AppTypography.sans(size: 12.5, color: context.textMuted),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              FilledButton.icon(
                                onPressed: _processingImage
                                    ? null
                                    : () => _pickImage(fromCamera: true),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(0, 42),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: const Icon(Icons.camera_alt_outlined, size: 18),
                                label: const Text('Take Photo'),
                              ),
                              OutlinedButton.icon(
                                onPressed: _processingImage
                                    ? null
                                    : () => _pickImage(fromCamera: false),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 42),
                                  side: BorderSide(color: context.borderStrongColor),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: const Icon(Icons.photo_library_outlined, size: 18),
                                label: const Text('Upload Photo'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 18),
                  _fieldLabel(context, 'Product Name *'),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(hintText: 'e.g. Solid Oak Dining Table'),
                  ),

                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _fieldLabel(context, 'Original Price (${widget.currencySymbol}) *'),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _priceCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              style: AppTypography.mono(size: 14, color: context.textPrimary),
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
                            _fieldLabel(context, 'Product Code (Auto)'),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _codeCtrl,
                                    textCapitalization: TextCapitalization.characters,
                                    style: AppTypography.mono(size: 13.5, color: context.textPrimary),
                                    decoration: const InputDecoration(hintText: 'PRD-1001'),
                                  ),
                                ),
                                if (!isEditing) ...[
                                  const SizedBox(width: 6),
                                  IconButton.outlined(
                                    onPressed: _regenerateCode,
                                    tooltip: 'Auto-generate next code',
                                    style: IconButton.styleFrom(
                                      minimumSize: const Size(44, 44),
                                      side: BorderSide(color: context.borderStrongColor),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    icon: const Icon(Icons.refresh_rounded, size: 18),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _fieldLabel(context, 'Category (Optional)'),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _categoryCtrl,
                              decoration: const InputDecoration(hintText: 'e.g. Furniture'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _fieldLabel(context, 'Stock Qty (Optional)'),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _stockCtrl,
                              keyboardType: TextInputType.number,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                              style: AppTypography.mono(size: 14, color: context.textPrimary),
                              decoration: const InputDecoration(hintText: 'Blank = untracked'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),
                  _fieldLabel(context, 'Notes (Optional)'),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'Model details, warranty, or supplier note',
                    ),
                  ),

                  if (_error != null) ...[
                    const SizedBox(height: 14),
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
                          size: 13,
                          color: context.redText,
                          weight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          side: BorderSide(color: context.borderStrongColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 10),
                      FilledButton(
                        onPressed: (_submitting || _processingImage) ? null : _handleSubmit,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(128, 44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          _submitting
                              ? 'Saving...'
                              : (isEditing ? 'Save Changes' : 'Save Product'),
                          style: AppTypography.sans(weight: FontWeight.w600, color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fieldLabel(BuildContext context, String text) {
    return Text(
      text,
      style: AppTypography.sans(
        size: 13,
        weight: FontWeight.w500,
        color: context.textSecondary,
      ),
    );
  }

  Widget _smallBtn(
    BuildContext context, {
    required IconData icon,
    required String label,
    VoidCallback? onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 36),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        side: BorderSide(color: context.borderStrongColor),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      icon: Icon(icon, size: 15),
      label: Text(label, style: AppTypography.sans(size: 12, weight: FontWeight.w500)),
    );
  }
}
