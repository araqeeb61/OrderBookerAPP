import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'modals/product_form_sheet.dart';
import 'modals/receipt_modal.dart';
import 'modals/sell_product_sheet.dart';
import 'modals/settle_payment_modal.dart';
import 'models/models.dart';
import 'providers/app_data_provider.dart';
import 'screens/backup_import_screen.dart';
import 'screens/insights_screen.dart';
import 'screens/products_screen.dart';
import 'screens/sales_screen.dart';
import 'screens/settings_screen.dart';
import 'theme/app_theme.dart';
import 'utils/format.dart';
import 'widgets/app_shell.dart';
import 'widgets/toast_helper.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppDataProvider()..reload(),
      child: const LedgerFlowApp(),
    ),
  );
}

class LedgerFlowApp extends StatelessWidget {
  const LedgerFlowApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeStr = context.select<AppDataProvider, String>((p) => p.settings.theme);
    return MaterialApp(
      title: 'LedgerFlow',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeStr == 'dark' ? ThemeMode.dark : ThemeMode.light,
      home: const _HomeController(),
    );
  }
}

class _HomeController extends StatefulWidget {
  const _HomeController();

  @override
  State<_HomeController> createState() => _HomeControllerState();
}

class _HomeControllerState extends State<_HomeController> {
  AppTab _activeTab = AppTab.products;
  SalesStatusFilter? _pendingSalesFilter;

  void _jumpToSales(SalesStatusFilter filter) {
    setState(() {
      _pendingSalesFilter = filter;
      _activeTab = AppTab.sales;
    });
  }

  Future<void> _openProductForm(AppDataProvider data, [Product? editing]) async {
    await ProductFormSheet.show(
      context,
      editingProduct: editing,
      currencySymbol: data.settings.currencySymbol,
      onSave: ({
        required String name,
        required double originalPrice,
        required String productCode,
        required String imageDataUrl,
        required String category,
        required int? stockQty,
        required String notes,
      }) async {
        if (editing != null) {
          await data.updateProduct(
            editing.id,
            name: name,
            originalPrice: originalPrice,
            productCode: productCode,
            imageDataUrl: imageDataUrl,
            category: category,
            stockQty: stockQty,
            notes: notes,
          );
          if (mounted) showAppToast(context, 'Updated $name');
        } else {
          final created = await data.createProduct(
            name: name,
            originalPrice: originalPrice,
            productCode: productCode,
            imageDataUrl: imageDataUrl,
            category: category,
            stockQty: stockQty,
            notes: notes,
          );
          if (mounted) {
            showAppToast(context, 'Added ${created.name} (${created.productCode})');
          }
        }
      },
    );
  }

  Future<void> _openSellSheet(
    AppDataProvider data,
    Product product, {
    SaleRecord? repeatFromSale,
  }) async {
    final sale = await SellProductSheet.show(
      context,
      product: product,
      repeatFromSale: repeatFromSale,
      settings: data.settings,
      onConfirmSale: ({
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
      }) {
        return data.createSale(
          product: product,
          quantity: quantity,
          soldPrice: soldPrice,
          customerName: customerName,
          customerPhone: customerPhone,
          customerAddress: customerAddress,
          advancePaid: advancePaid,
          paymentMode: paymentMode,
          paymentDescription: paymentDescription,
          deliveredImmediately: deliveredImmediately,
        );
      },
    );

    if (sale != null && mounted) {
      showAppToast(context, 'Saved sale ${sale.receiptNo}');
      await _openReceipt(data, sale);
    }
  }

  Future<SaleRecord?> _openSettlePayment(AppDataProvider data, SaleRecord sale) {
    return SettlePaymentModal.show(
      context,
      sale: sale,
      settings: data.settings,
      onConfirm: ({
        required String saleId,
        required double amount,
        required String mode,
        required String note,
        required bool markDelivered,
      }) async {
        final updated = await data.recordPayment(
          saleId,
          amount: amount,
          mode: mode,
          note: note,
          markDelivered: markDelivered,
        );
        if (mounted) {
          showAppToast(
            context,
            updated.balanceDue <= 0
                ? '${updated.receiptNo} marked Paid & Delivered.'
                : 'Payment saved for ${updated.receiptNo}.',
          );
        }
        return updated;
      },
    );
  }

  Future<void> _openReceipt(AppDataProvider data, SaleRecord sale) {
    return ReceiptModal.show(
      context,
      sale: sale,
      settings: data.settings,
      onCollectPayment: (current) => _openSettlePayment(data, current),
    );
  }

  void _repeatSale(AppDataProvider data, SaleRecord sale) {
    Product? existing;
    for (final p in data.products) {
      if (p.id == sale.productId || p.productCode == sale.productCode) {
        existing = p;
        break;
      }
    }
    final target = existing ??
        Product(
          id: sale.productId ?? generateId('prd'),
          productCode: sale.productCode,
          name: sale.productName,
          originalPrice: sale.unitOriginalPrice,
          imageDataUrl: null,
          createdAt: sale.createdAt,
          updatedAt: sale.updatedAt,
        );
    _openSellSheet(data, target, repeatFromSale: sale);
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AppDataProvider>();

    if (data.loading) {
      return Scaffold(
        backgroundColor: context.bgColor,
        body: Center(
          child: Text(
            'Loading offline ledger...',
            style: AppTypography.sans(
              size: 14,
              weight: FontWeight.w500,
              color: context.textMuted,
            ),
          ),
        ),
      );
    }

    if (data.error != null) {
      return Scaffold(
        backgroundColor: context.bgColor,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 400),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: context.surfaceColor,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.borderColor),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Offline database unavailable',
                    style: AppTypography.display(
                      size: 19,
                      weight: FontWeight.w700,
                      color: context.textPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    data.error!,
                    style: AppTypography.sans(size: 13.5, color: context.textMuted),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: data.reload,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(120, 44),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Try Again'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    Widget body;
    switch (_activeTab) {
      case AppTab.products:
        body = ProductsScreen(
          products: data.products,
          sales: data.sales,
          settings: data.settings,
          onAddProduct: () => _openProductForm(data),
          onEditProduct: (p) => _openProductForm(data, p),
          onDeleteProduct: (id) async {
            await data.deleteProduct(id);
            if (mounted) showAppToast(context, 'Product deleted.');
          },
          onSelectToSell: (p) => _openSellSheet(data, p),
          onGoToImport: () => setState(() => _activeTab = AppTab.backup),
        );
        break;
      case AppTab.sales:
        body = SalesScreen(
          sales: data.sales,
          settings: data.settings,
          initialStatusFilter: _pendingSalesFilter,
          onStatusFilterApplied: () => setState(() => _pendingSalesFilter = null),
          onViewReceipt: (s) => _openReceipt(data, s),
          onSettlePayment: (s) => _openSettlePayment(data, s),
          onRepeatSale: (s) => _repeatSale(data, s),
          onDeleteSale: (id) async {
            await data.deleteSale(id);
            if (mounted) showAppToast(context, 'Sale record deleted.');
          },
        );
        break;
      case AppTab.insights:
        body = InsightsScreen(
          sales: data.sales,
          products: data.products,
          settings: data.settings,
          onViewReceipt: (s) => _openReceipt(data, s),
          onJumpToSales: _jumpToSales,
        );
        break;
      case AppTab.backup:
        body = BackupImportScreen(
          products: data.products,
          sales: data.sales,
          settings: data.settings,
          meta: data.meta,
          onRestoreBackup: data.restoreBackup,
          onImportProducts: data.importProducts,
          onClearAll: data.clearAll,
          onLoadSamples: data.loadSamples,
          onBackupCompleted: data.reload,
        );
        break;
      case AppTab.settings:
        body = SettingsScreen(
          settings: data.settings,
          onSaveSettings: data.saveSettings,
        );
        break;
    }

    return AppShell(
      activeTab: _activeTab,
      onSelectTab: (tab) => setState(() => _activeTab = tab),
      settings: data.settings,
      pendingBalanceCount: data.pendingBalanceCount,
      onAddProduct: () => _openProductForm(data),
      child: body,
    );
  }
}
