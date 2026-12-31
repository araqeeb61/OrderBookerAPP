import 'package:flutter/foundation.dart';
import '../data/repository.dart';
import '../data/seed_data.dart';
import '../models/models.dart';

class AppDataProvider extends ChangeNotifier {
  List<Product> _products = const [];
  List<SaleRecord> _sales = const [];
  BusinessSettings _settings = kDefaultSettings;
  DatabaseMeta _meta = kDefaultMeta;
  bool _loading = true;
  String? _error;

  List<Product> get products => _products;
  List<SaleRecord> get sales => _sales;
  BusinessSettings get settings => _settings;
  DatabaseMeta get meta => _meta;
  bool get loading => _loading;
  String? get error => _error;

  int get pendingBalanceCount =>
      _sales.where((s) => s.balanceDue > 0).length;

  Future<void> reload() async {
    try {
      final data = await LedgerRepository.initAndLoadAll();
      _products = data.products;
      _sales = data.sales;
      _settings = data.settings;
      _meta = data.meta;
      _error = null;
    } catch (e) {
      _error = e.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<Product> createProduct({
    required String name,
    required double originalPrice,
    required String imageDataUrl,
    String productCode = '',
    String category = '',
    int? stockQty,
    String notes = '',
  }) async {
    final created = await LedgerRepository.createProduct(
      name: name,
      originalPrice: originalPrice,
      imageDataUrl: imageDataUrl,
      productCode: productCode,
      category: category,
      stockQty: stockQty,
      notes: notes,
    );
    await reload();
    return created;
  }

  Future<Product> updateProduct(
    String id, {
    required String name,
    required double originalPrice,
    required String productCode,
    required String imageDataUrl,
    String category = '',
    int? stockQty,
    String notes = '',
  }) async {
    final updated = await LedgerRepository.updateProduct(
      id,
      name: name,
      originalPrice: originalPrice,
      productCode: productCode,
      imageDataUrl: imageDataUrl,
      category: category,
      stockQty: stockQty,
      notes: notes,
    );
    await reload();
    return updated;
  }

  Future<void> deleteProduct(String id) async {
    await LedgerRepository.deleteProduct(id);
    await reload();
  }

  Future<SaleRecord> createSale({
    required Product product,
    required int quantity,
    required double soldPrice,
    required String customerName,
    required String customerPhone,
    String customerAddress = '',
    required double advancePaid,
    required String paymentMode,
    String paymentDescription = '',
    required bool deliveredImmediately,
  }) async {
    final sale = await LedgerRepository.createSale(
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
    await reload();
    return sale;
  }

  Future<SaleRecord> recordPayment(
    String saleId, {
    required double amount,
    required String mode,
    required String note,
    required bool markDelivered,
  }) async {
    final updated = await LedgerRepository.recordSalePayment(
      saleId,
      amount: amount,
      mode: mode,
      note: note,
      markDelivered: markDelivered,
    );
    await reload();
    return updated;
  }

  Future<void> deleteSale(String id) async {
    await LedgerRepository.deleteSale(id);
    await reload();
  }

  Future<void> saveSettings(BusinessSettings next) async {
    await LedgerRepository.saveSettings(next);
    _settings = next;
    notifyListeners();
  }

  Future<RestoreResult> restoreBackup(BackupPayload payload, String mode) async {
    final result = await LedgerRepository.restoreBackupPayload(payload, mode);
    await reload();
    return result;
  }

  Future<ImportResult> importProducts(
    List<ParsedProductImportRow> rows,
    bool updateExistingByCode,
  ) async {
    final result = await LedgerRepository.commitProductImport(
      rows,
      updateExistingByCode,
    );
    await reload();
    return result;
  }

  Future<void> clearAll() async {
    await LedgerRepository.clearAllBusinessData();
    await reload();
  }

  Future<void> loadSamples() async {
    await LedgerRepository.loadSampleCatalog();
    await reload();
  }
}
