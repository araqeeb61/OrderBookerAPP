import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/product_image.dart';

class ProductsScreen extends StatefulWidget {
  final List<Product> products;
  final List<SaleRecord> sales;
  final BusinessSettings settings;
  final VoidCallback onAddProduct;
  final void Function(Product product) onEditProduct;
  final Future<void> Function(String id) onDeleteProduct;
  final void Function(Product product) onSelectToSell;
  final VoidCallback onGoToImport;

  const ProductsScreen({
    super.key,
    required this.products,
    required this.sales,
    required this.settings,
    required this.onAddProduct,
    required this.onEditProduct,
    required this.onDeleteProduct,
    required this.onSelectToSell,
    required this.onGoToImport,
  });

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final _searchCtrl = TextEditingController();
  String _selectedCategory = 'All';
  String? _confirmDeleteId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<String> get _categories {
    final set = <String>{};
    for (final p in widget.products) {
      if (p.category.trim().isNotEmpty) set.add(p.category.trim());
    }
    final sorted = set.toList()..sort();
    return ['All', ...sorted];
  }

  List<Product> get _filtered {
    final q = _searchCtrl.text.trim().toLowerCase();
    return widget.products.where((p) {
      if (_selectedCategory != 'All' && p.category.trim() != _selectedCategory) {
        return false;
      }
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          p.productCode.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final cur = widget.settings.currencySymbol;
    final totalCollected = widget.sales.fold<double>(0, (s, r) => s + r.totalPaid);
    final balanceDue = widget.sales.fold<double>(0, (s, r) => s + r.balanceDue);
    final openOrders = widget.sales.where((s) => s.balanceDue > 0).length;
    final filtered = _filtered;
    final categories = _categories;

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
                    'Products',
                    style: AppTypography.display(
                      size: 26,
                      weight: FontWeight.w700,
                      color: context.textPrimary,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Search by name or code, then tap any product to record a sale and issue a receipt.',
                    style: AppTypography.sans(size: 13.5, color: context.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed: widget.onGoToImport,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 40),
                side: BorderSide(color: context.borderStrongColor),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              child: Text(
                'Import CSV',
                style: AppTypography.sans(
                  size: 12.5,
                  weight: FontWeight.w600,
                  color: context.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // 4 KPI Cards (2x2 on phone, 4 across on wide)
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 700;
            final cards = [
              _kpiCard(context, 'Catalog Items', '${widget.products.length}', context.textPrimary),
              _kpiCard(context, 'Total Collected', formatCurrency(totalCollected, cur), context.textPrimary),
              _kpiCard(context, 'Balance on Delivery', formatCurrency(balanceDue, cur), context.amberText),
              _kpiCard(context, 'Open Orders', '$openOrders', context.textPrimary),
            ];
            if (isWide) {
              return Row(
                children: [
                  for (int i = 0; i < cards.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Expanded(child: cards[i]),
                  ],
                ],
              );
            }
            return Column(
              children: [
                Row(
                  children: [
                    Expanded(child: cards[0]),
                    const SizedBox(width: 10),
                    Expanded(child: cards[1]),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: cards[2]),
                    const SizedBox(width: 10),
                    Expanded(child: cards[3]),
                  ],
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 18),

        // Search
        TextField(
          controller: _searchCtrl,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search products by name or code (e.g. PRD-1001)...',
            prefixIcon: Icon(Icons.search_rounded, color: context.textMuted),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.close_rounded, color: context.textMuted, size: 18),
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() {});
                    },
                  )
                : null,
          ),
        ),

        if (categories.length > 1) ...[
          const SizedBox(height: 12),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final cat = categories[idx];
                final active = _selectedCategory == cat;
                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => setState(() => _selectedCategory = cat),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: active ? AppColors.primary : context.surfaceColor,
                      borderRadius: BorderRadius.circular(10),
                      border: active ? null : Border.all(color: context.borderColor),
                    ),
                    child: Text(
                      cat,
                      style: AppTypography.sans(
                        size: 12.5,
                        weight: FontWeight.w500,
                        color: active ? Colors.white : context.textSecondary,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 18),

        // Empty state or responsive product grid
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
                Icon(Icons.inventory_2_outlined, size: 40, color: context.textMuted),
                const SizedBox(height: 12),
                Text(
                  widget.products.isEmpty ? 'Your catalog is empty' : 'No matching products',
                  style: AppTypography.display(
                    size: 18,
                    weight: FontWeight.w600,
                    color: context.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.products.isEmpty
                      ? 'Add your first product with an auto-generated code, or import your inventory from CSV.'
                      : 'Try a different product name, code, or category filter.',
                  style: AppTypography.sans(size: 13.5, color: context.textMuted),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 18),
                if (widget.products.isEmpty)
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      FilledButton(
                        onPressed: widget.onAddProduct,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 44),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Add First Product'),
                      ),
                      OutlinedButton(
                        onPressed: widget.onGoToImport,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 44),
                          side: BorderSide(color: context.borderStrongColor),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Text('Import CSV'),
                      ),
                    ],
                  )
                else
                  OutlinedButton(
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _selectedCategory = 'All');
                    },
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      side: BorderSide(color: context.borderStrongColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Reset Search'),
                  ),
              ],
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 980
                  ? 3
                  : constraints.maxWidth >= 600
                      ? 2
                      : 1;
              const spacing = 14.0;
              final cardWidth = (constraints.maxWidth - spacing * (cols - 1)) / cols;
              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: filtered
                    .map((p) => SizedBox(
                          width: cardWidth,
                          child: _buildProductCard(context, p, cur),
                        ))
                    .toList(),
              );
            },
          ),
      ],
    );
  }

  Widget _kpiCard(BuildContext context, String label, String value, Color valueColor) {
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
            style: AppTypography.mono(
              size: 20,
              weight: FontWeight.w700,
              color: valueColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  Widget _buildProductCard(BuildContext context, Product product, String cur) {
    final confirmingDelete = _confirmDeleteId == product.id;

    return Container(
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => widget.onSelectToSell(product),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: StoredImageView(source: product.imageDataUrl),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: product.productCode,
                                    style: AppTypography.mono(
                                        size: 11.5, color: context.textMuted),
                                  ),
                                  if (product.category.isNotEmpty)
                                    TextSpan(
                                      text: ' · ${product.category}',
                                      style: AppTypography.sans(
                                          size: 11.5, color: context.textMuted),
                                    ),
                                  if (product.stockQty != null)
                                    TextSpan(
                                      text: ' · Qty ${product.stockQty}',
                                      style: AppTypography.sans(
                                        size: 11.5,
                                        weight: product.stockQty! <= 2
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                        color: product.stockQty! <= 2
                                            ? context.amberText
                                            : context.textMuted,
                                      ),
                                    ),
                                ],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Icon(Icons.north_east_rounded,
                              size: 16, color: context.textMuted),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        product.name,
                        style: AppTypography.display(
                          size: 17,
                          weight: FontWeight.w600,
                          color: context.textPrimary,
                          height: 1.25,
                        ),
                      ),
                      if (product.notes.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          product.notes,
                          style: AppTypography.sans(size: 12.5, color: context.textMuted),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            formatCurrency(product.originalPrice, cur),
                            style: AppTypography.mono(
                              size: 19,
                              weight: FontWeight.w700,
                              color: context.textPrimary,
                            ),
                          ),
                          Text(
                            'Tap to sell',
                            style: AppTypography.sans(
                              size: 12.5,
                              weight: FontWeight.w600,
                              color: context.primaryAccent,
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: context.isDark
                  ? const Color(0xFF020617).withValues(alpha: 0.45)
                  : const Color(0xFFF8FAFC),
              border: Border(top: BorderSide(color: context.borderColor)),
            ),
            child: confirmingDelete
                ? Row(
                    children: [
                      Text(
                        'Delete product?',
                        style: AppTypography.sans(
                          size: 12,
                          weight: FontWeight.w600,
                          color: context.redText,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => setState(() => _confirmDeleteId = null),
                        child: Text('Cancel',
                            style: AppTypography.sans(
                                size: 12, color: context.textSecondary)),
                      ),
                      const SizedBox(width: 4),
                      FilledButton(
                        onPressed: () async {
                          await widget.onDeleteProduct(product.id);
                          if (mounted) setState(() => _confirmDeleteId = null);
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.red,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 32),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: const Text('Delete', style: TextStyle(fontSize: 12)),
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton.icon(
                        onPressed: () => widget.onEditProduct(product),
                        icon: Icon(Icons.edit_outlined, size: 15, color: context.textSecondary),
                        label: Text('Edit',
                            style: AppTypography.sans(
                                size: 12.5,
                                weight: FontWeight.w500,
                                color: context.textSecondary)),
                      ),
                      TextButton.icon(
                        onPressed: () => setState(() => _confirmDeleteId = product.id),
                        icon: Icon(Icons.delete_outline_rounded, size: 15, color: context.textMuted),
                        label: Text('Delete',
                            style: AppTypography.sans(
                                size: 12.5,
                                weight: FontWeight.w500,
                                color: context.textMuted)),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
