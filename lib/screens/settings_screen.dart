import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/image_helper.dart';
import '../widgets/product_image.dart';
import '../widgets/toast_helper.dart';

const List<String> _kCurrencyPresets = [r'$', 'PKR', '₹', '£', '€', 'AED', 'SAR'];

class SettingsScreen extends StatefulWidget {
  final BusinessSettings settings;
  final Future<void> Function(BusinessSettings next) onSaveSettings;

  const SettingsScreen({
    super.key,
    required this.settings,
    required this.onSaveSettings,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late BusinessSettings _draft;
  late TextEditingController _nameCtrl;
  late TextEditingController _taglineCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _addressCtrl;
  late TextEditingController _footerCtrl;
  late TextEditingController _currencyCtrl;
  late TextEditingController _productPrefixCtrl;
  late TextEditingController _receiptPrefixCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _draft = widget.settings;
    _nameCtrl = TextEditingController(text: _draft.businessName);
    _taglineCtrl = TextEditingController(text: _draft.tagline);
    _phoneCtrl = TextEditingController(text: _draft.phone);
    _addressCtrl = TextEditingController(text: _draft.address);
    _footerCtrl = TextEditingController(text: _draft.receiptFooter);
    _currencyCtrl = TextEditingController(text: _draft.currencySymbol);
    _productPrefixCtrl = TextEditingController(text: _draft.productCodePrefix);
    _receiptPrefixCtrl = TextEditingController(text: _draft.receiptPrefix);

    _nameCtrl.addListener(() => setState(() {}));
    _currencyCtrl.addListener(() => setState(() {}));
    _receiptPrefixCtrl.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(covariant SettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings.theme != widget.settings.theme ||
        oldWidget.settings.logoDataUrl != widget.settings.logoDataUrl) {
      _draft = widget.settings;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _taglineCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _footerCtrl.dispose();
    _currencyCtrl.dispose();
    _productPrefixCtrl.dispose();
    _receiptPrefixCtrl.dispose();
    super.dispose();
  }

  Future<void> _uploadLogo() async {
    try {
      final dataUrl = await pickLogoDataUrl();
      if (dataUrl == null) return;
      final next = _draft.copyWith(logoDataUrl: dataUrl);
      setState(() => _draft = next);
      await widget.onSaveSettings(next);
      if (mounted) showAppToast(context, 'Business logo updated.');
    } catch (_) {
      if (mounted) showAppToast(context, 'Unable to upload logo.', isError: true);
    }
  }

  Future<void> _removeLogo() async {
    final next = _draft.copyWith(clearLogo: true);
    setState(() => _draft = next);
    await widget.onSaveSettings(next);
    if (mounted) showAppToast(context, 'Business logo removed.');
  }

  Future<void> _setTheme(String theme) async {
    final next = _draft.copyWith(theme: theme);
    setState(() => _draft = next);
    await widget.onSaveSettings(next);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final next = _draft.copyWith(
        businessName: _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : 'My Business',
        tagline: _taglineCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        address: _addressCtrl.text.trim(),
        receiptFooter: _footerCtrl.text.trim(),
        currencySymbol: _currencyCtrl.text.trim().isNotEmpty ? _currencyCtrl.text.trim() : r'$',
        productCodePrefix: _productPrefixCtrl.text.trim().isNotEmpty
            ? _productPrefixCtrl.text.trim().toUpperCase()
            : 'PRD-',
        receiptPrefix: _receiptPrefixCtrl.text.trim().isNotEmpty
            ? _receiptPrefixCtrl.text.trim().toUpperCase()
            : 'RCP-',
      );
      await widget.onSaveSettings(next);
      if (mounted) {
        setState(() => _draft = next);
        showAppToast(context, 'Business settings saved.');
      }
    } catch (_) {
      if (mounted) showAppToast(context, 'Could not save settings.', isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final previewName = _nameCtrl.text.trim().isNotEmpty ? _nameCtrl.text.trim() : 'My Business';
    final previewCur = _currencyCtrl.text.trim().isNotEmpty ? _currencyCtrl.text.trim() : r'$';
    final previewPrefix =
        _receiptPrefixCtrl.text.trim().isNotEmpty ? _receiptPrefixCtrl.text.trim().toUpperCase() : 'RCP-';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      children: [
        Text(
          'Business Settings',
          style: AppTypography.display(
            size: 26,
            weight: FontWeight.w700,
            color: context.textPrimary,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Configure your receipt title, logo watermark, currency, and automatic code prefixes.',
          style: AppTypography.sans(size: 13.5, color: context.textMuted),
        ),
        const SizedBox(height: 18),

        // Business Identity
        _card(
          context,
          title: 'Business Identity',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _label(context, 'Business Name (Receipt Title)'),
              const SizedBox(height: 6),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(hintText: 'e.g. Meridian Trade House'),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label(context, 'Tagline (Optional)'),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _taglineCtrl,
                          decoration: const InputDecoration(hintText: 'Quality Goods & Delivery'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label(context, 'Business Phone'),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          style: AppTypography.mono(size: 13, color: context.textPrimary),
                          decoration: const InputDecoration(hintText: '+1 555-000-0000'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _label(context, 'Business Address'),
              const SizedBox(height: 6),
              TextField(
                controller: _addressCtrl,
                decoration: const InputDecoration(
                    hintText: 'Shop / office address printed on receipts'),
              ),
              const SizedBox(height: 14),
              _label(context, 'Receipt Footer Message'),
              const SizedBox(height: 6),
              TextField(
                controller: _footerCtrl,
                maxLines: 2,
                decoration: const InputDecoration(hintText: 'Thank you for your business...'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Currency & Auto Code Format
        _card(
          context,
          title: 'Currency & Auto-Code Format',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _label(context, 'Currency Symbol'),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 84,
                    child: TextField(
                      controller: _currencyCtrl,
                      maxLength: 6,
                      style: AppTypography.mono(
                          size: 14, weight: FontWeight.w700, color: context.textPrimary),
                      decoration: const InputDecoration(counterText: ''),
                    ),
                  ),
                  for (final sym in _kCurrencyPresets)
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => setState(() => _currencyCtrl.text = sym),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
                        decoration: BoxDecoration(
                          color: _currencyCtrl.text == sym
                              ? AppColors.primary
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: _currencyCtrl.text == sym
                              ? null
                              : Border.all(color: context.borderStrongColor),
                        ),
                        child: Text(
                          sym,
                          style: AppTypography.mono(
                            size: 12,
                            weight: FontWeight.w600,
                            color: _currencyCtrl.text == sym
                                ? Colors.white
                                : context.textSecondary,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label(context, 'Product Code Prefix'),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _productPrefixCtrl,
                          textCapitalization: TextCapitalization.characters,
                          style: AppTypography.mono(size: 13.5, color: context.textPrimary),
                          decoration: const InputDecoration(hintText: 'PRD-'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _label(context, 'Receipt Prefix'),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _receiptPrefixCtrl,
                          textCapitalization: TextCapitalization.characters,
                          style: AppTypography.mono(size: 13.5, color: context.textPrimary),
                          decoration: const InputDecoration(hintText: 'RCP-'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Divider(color: context.borderColor),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Appearance',
                      style: AppTypography.sans(
                          size: 14, weight: FontWeight.w500, color: context.textPrimary)),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: context.surfaceAltColor,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        _themeBtn(context, 'light', Icons.light_mode_outlined, 'Light'),
                        _themeBtn(context, 'dark', Icons.dark_mode_outlined, 'Dark'),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(140, 46),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    _saving ? 'Saving...' : 'Save Settings',
                    style: AppTypography.sans(weight: FontWeight.w600, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Receipt Logo Watermark + Live Preview
        _card(
          context,
          title: 'Receipt Logo Watermark',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Upload your business logo (PNG, JPG, or WebP). It is stored offline and placed behind every receipt.',
                style: AppTypography.sans(size: 12.5, color: context.textMuted),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _uploadLogo,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.upload_outlined, size: 18),
                    label: Text(_draft.logoDataUrl != null ? 'Replace Logo' : 'Upload Logo'),
                  ),
                  if (_draft.logoDataUrl != null)
                    OutlinedButton.icon(
                      onPressed: _removeLogo,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        side: BorderSide(color: context.borderStrongColor),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: Icon(Icons.delete_outline, size: 16, color: context.redText),
                      label: Text('Remove', style: TextStyle(color: context.redText)),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Watermark Opacity',
                      style: AppTypography.sans(size: 12.5, color: context.textSecondary)),
                  Text(
                    '${(_draft.watermarkOpacity * 100).round()}%',
                    style: AppTypography.mono(
                        size: 12.5, weight: FontWeight.w600, color: context.textPrimary),
                  ),
                ],
              ),
              Slider(
                value: _draft.watermarkOpacity.clamp(0.03, 0.22),
                min: 0.03,
                max: 0.22,
                divisions: 19,
                activeColor: AppColors.primary,
                onChanged: (v) => setState(() => _draft = _draft.copyWith(watermarkOpacity: v)),
              ),
              const SizedBox(height: 6),

              // Live Receipt Preview Card
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.lightBorder),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: Center(
                          child: _draft.logoDataUrl != null && _draft.logoDataUrl!.isNotEmpty
                              ? Opacity(
                                  opacity: _draft.watermarkOpacity.clamp(0.03, 0.22),
                                  child: SizedBox(
                                    width: 140,
                                    height: 140,
                                    child: StoredImageView(
                                      source: _draft.logoDataUrl,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                )
                              : Transform.rotate(
                                  angle: -math.pi / 10,
                                  child: Text(
                                    previewName.toUpperCase(),
                                    textAlign: TextAlign.center,
                                    style: AppTypography.display(
                                      size: 24,
                                      weight: FontWeight.w700,
                                      color: AppColors.primary.withValues(
                                        alpha: _draft.watermarkOpacity.clamp(0.03, 0.22),
                                      ),
                                      letterSpacing: 2,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                    ),
                    Column(
                      children: [
                        Container(height: 6, color: AppColors.primary),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  if (_draft.logoDataUrl != null &&
                                      _draft.logoDataUrl!.isNotEmpty) ...[
                                    SizedBox(
                                      width: 30,
                                      height: 30,
                                      child: StoredImageView(
                                        source: _draft.logoDataUrl,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Expanded(
                                    child: Text(
                                      previewName,
                                      style: AppTypography.display(
                                        size: 14.5,
                                        weight: FontWeight.w700,
                                        color: AppColors.lightText,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Text(
                                    '$previewPrefix${DateTime.now().year}-0001',
                                    style: AppTypography.mono(
                                        size: 11, color: AppColors.primary),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              const Divider(color: AppColors.lightBorder),
                              const SizedBox(height: 12),
                              _previewRow('Original Price', '${previewCur}500',
                                  AppColors.lightTextSecondary),
                              const SizedBox(height: 4),
                              _previewRow('Discount (10.0%)', '- ${previewCur}50',
                                  AppColors.emerald),
                              const SizedBox(height: 6),
                              const Divider(color: AppColors.lightBorder),
                              const SizedBox(height: 6),
                              _previewRow('Advance Paid', '${previewCur}225',
                                  AppColors.lightText,
                                  bold: true),
                              const SizedBox(height: 12),
                              Text('Live receipt preview',
                                  style: AppTypography.sans(
                                      size: 10.5, color: AppColors.lightTextMuted)),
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
        ),
      ],
    );
  }

  Widget _previewRow(String label, String value, Color color, {bool bold = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: AppTypography.sans(
                size: 12,
                weight: bold ? FontWeight.w700 : FontWeight.w400,
                color: color)),
        Text(value,
            style: AppTypography.mono(
                size: 12,
                weight: bold ? FontWeight.w700 : FontWeight.w500,
                color: color)),
      ],
    );
  }

  Widget _themeBtn(BuildContext context, String value, IconData icon, String label) {
    final active = _draft.theme == value;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => _setTheme(value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? context.surfaceColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: active ? context.textPrimary : context.textMuted),
            const SizedBox(width: 5),
            Text(label,
                style: AppTypography.sans(
                  size: 12.5,
                  weight: FontWeight.w600,
                  color: active ? context.textPrimary : context.textMuted,
                )),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, {required String title, required Widget child}) {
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
          Text(
            title,
            style: AppTypography.display(
              size: 17,
              weight: FontWeight.w700,
              color: context.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _label(BuildContext context, String text) {
    return Text(
      text,
      style: AppTypography.sans(
        size: 12.5,
        weight: FontWeight.w500,
        color: context.textSecondary,
      ),
    );
  }
}
