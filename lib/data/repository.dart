import 'dart:convert';
import 'package:csv/csv.dart';
import 'package:sqflite/sqflite.dart';
import '../models/models.dart';
import '../utils/format.dart';
import 'database_helper.dart';
import 'seed_data.dart';

const String _settingsKey = 'business_settings';
const String _metaKey = 'db_meta';
const int _backupSchemaVersion = 1;

class AppDataBundle {
  final List<Product> products;
  final List<SaleRecord> sales;
  final BusinessSettings settings;
  final DatabaseMeta meta;

  const AppDataBundle({
    required this.products,
    required this.sales,
    required this.settings,
    required this.meta,
  });
}

class LedgerRepository {
  LedgerRepository._();

  static Map<String, Object?> _productToRow(Product p) => {
        'id': p.id,
        'productCode': p.productCode,
        'name': p.name,
        'originalPrice': p.originalPrice,
        'imageDataUrl': p.imageDataUrl,
        'category': p.category,
        'stockQty': p.stockQty,
        'notes': p.notes,
        'createdAt': p.createdAt,
        'updatedAt': p.updatedAt,
      };

  static Product _productFromRow(Map<String, Object?> row) => Product(
        id: row['id'] as String,
        productCode: row['productCode'] as String,
        name: row['name'] as String,
        originalPrice: (row['originalPrice'] as num).toDouble(),
        imageDataUrl: row['imageDataUrl'] as String?,
        category: (row['category'] as String?) ?? '',
        stockQty: row['stockQty'] as int?,
        notes: (row['notes'] as String?) ?? '',
        createdAt: row['createdAt'] as String,
        updatedAt: row['updatedAt'] as String,
      );

  static Map<String, Object?> _saleToRow(SaleRecord s) => {
        'id': s.id,
        'receiptNo': s.receiptNo,
        'productId': s.productId,
        'productCode': s.productCode,
        'productName': s.productName,
        'quantity': s.quantity,
        'unitOriginalPrice': s.unitOriginalPrice,
        'originalPrice': s.originalPrice,
        'soldPrice': s.soldPrice,
        'discountAmount': s.discountAmount,
        'discountPercent': s.discountPercent,
        'customerName': s.customerName,
        'customerPhone': s.customerPhone,
        'customerAddress': s.customerAddress,
        'advancePaid': s.advancePaid,
        'totalPaid': s.totalPaid,
        'balanceDue': s.balanceDue,
        'paymentMode': s.paymentMode,
        'paymentDescription': s.paymentDescription,
        'paymentStatus': s.paymentStatus,
        'deliveryStatus': s.deliveryStatus,
        'deliveredAt': s.deliveredAt,
        'paymentsJson': jsonEncode(s.payments.map((p) => p.toJson()).toList()),
        'createdAt': s.createdAt,
        'updatedAt': s.updatedAt,
      };

  static SaleRecord _saleFromRow(Map<String, Object?> row) {
    final paymentsRaw = (row['paymentsJson'] as String?) ?? '[]';
    List<PaymentEntry> payments = const [];
    try {
      final decoded = jsonDecode(paymentsRaw);
      if (decoded is List) {
        payments = decoded
            .whereType<Map<String, dynamic>>()
            .map(PaymentEntry.fromJson)
            .toList();
      }
    } catch (_) {
      payments = const [];
    }

    return SaleRecord(
      id: row['id'] as String,
      receiptNo: row['receiptNo'] as String,
      productId: row['productId'] as String?,
      productCode: row['productCode'] as String,
      productName: row['productName'] as String,
      quantity: (row['quantity'] as num).toInt(),
      unitOriginalPrice: (row['unitOriginalPrice'] as num).toDouble(),
      originalPrice: (row['originalPrice'] as num).toDouble(),
      soldPrice: (row['soldPrice'] as num).toDouble(),
      discountAmount: (row['discountAmount'] as num).toDouble(),
      discountPercent: (row['discountPercent'] as num).toDouble(),
      customerName: row['customerName'] as String,
      customerPhone: row['customerPhone'] as String,
      customerAddress: (row['customerAddress'] as String?) ?? '',
      advancePaid: (row['advancePaid'] as num).toDouble(),
      totalPaid: (row['totalPaid'] as num).toDouble(),
      balanceDue: (row['balanceDue'] as num).toDouble(),
      paymentMode: row['paymentMode'] as String,
      paymentDescription: (row['paymentDescription'] as String?) ?? '',
      paymentStatus: row['paymentStatus'] as String,
      deliveryStatus: row['deliveryStatus'] as String,
      deliveredAt: row['deliveredAt'] as String?,
      payments: payments,
      createdAt: row['createdAt'] as String,
      updatedAt: row['updatedAt'] as String,
    );
  }

  static Future<AppDataBundle> initAndLoadAll() async {
    final db = await DatabaseHelper.database;
    final meta = await getMeta();

    if (!meta.seeded) {
      final count = Sqflite.firstIntValue(
            await db.rawQuery('SELECT COUNT(*) FROM ${DatabaseHelper.tableProducts}'),
          ) ??
          0;
      if (count == 0) {
        final seed = buildInitialSeed();
        await db.transaction((txn) async {
          for (final p in seed.products) {
            await txn.insert(
              DatabaseHelper.tableProducts,
              _productToRow(p),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
          for (final s in seed.sales) {
            await txn.insert(
              DatabaseHelper.tableSales,
              _saleToRow(s),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
          await txn.insert(
            DatabaseHelper.tableSettings,
            {'key': _settingsKey, 'value': jsonEncode(kDefaultSettings.toJson())},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          await txn.insert(
            DatabaseHelper.tableMeta,
            {'key': _metaKey, 'value': jsonEncode(seed.meta.toJson())},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        });
      } else {
        await saveMeta(meta.copyWith(seeded: true));
      }
    }

    final results = await Future.wait([
      getProducts(),
      getSales(),
      getSettings(),
      getMeta(),
    ]);

    return AppDataBundle(
      products: results[0] as List<Product>,
      sales: results[1] as List<SaleRecord>,
      settings: results[2] as BusinessSettings,
      meta: results[3] as DatabaseMeta,
    );
  }

  static Future<List<Product>> getProducts() async {
    final db = await DatabaseHelper.database;
    final rows = await db.query(
      DatabaseHelper.tableProducts,
      orderBy: 'updatedAt DESC',
    );
    return rows.map(_productFromRow).map((p) {
      if ((p.imageDataUrl == null || p.imageDataUrl!.isEmpty) &&
          kSeedProductImages.containsKey(p.id)) {
        return p.copyWith(imageDataUrl: kSeedProductImages[p.id]);
      }
      return p;
    }).toList();
  }

  static Future<List<SaleRecord>> getSales() async {
    final db = await DatabaseHelper.database;
    final rows = await db.query(
      DatabaseHelper.tableSales,
      orderBy: 'createdAt DESC',
    );
    return rows.map(_saleFromRow).toList();
  }

  static Future<BusinessSettings> getSettings() async {
    final db = await DatabaseHelper.database;
    final rows = await db.query(
      DatabaseHelper.tableSettings,
      where: 'key = ?',
      whereArgs: [_settingsKey],
      limit: 1,
    );
    if (rows.isEmpty) return kDefaultSettings;
    try {
      final decoded = jsonDecode(rows.first['value'] as String);
      if (decoded is Map<String, dynamic>) {
        return BusinessSettings.fromJson(decoded, kDefaultSettings);
      }
    } catch (_) {}
    return kDefaultSettings;
  }

  static Future<DatabaseMeta> getMeta() async {
    final db = await DatabaseHelper.database;
    final rows = await db.query(
      DatabaseHelper.tableMeta,
      where: 'key = ?',
      whereArgs: [_metaKey],
      limit: 1,
    );
    if (rows.isEmpty) return kDefaultMeta;
    try {
      final decoded = jsonDecode(rows.first['value'] as String);
      if (decoded is Map<String, dynamic>) {
        return DatabaseMeta.fromJson(decoded, kDefaultMeta);
      }
    } catch (_) {}
    return kDefaultMeta;
  }

  static Future<BusinessSettings> saveSettings(BusinessSettings settings) async {
    final db = await DatabaseHelper.database;
    await db.insert(
      DatabaseHelper.tableSettings,
      {'key': _settingsKey, 'value': jsonEncode(settings.toJson())},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return settings;
  }

  static Future<DatabaseMeta> saveMeta(DatabaseMeta meta) async {
    final db = await DatabaseHelper.database;
    await db.insert(
      DatabaseHelper.tableMeta,
      {'key': _metaKey, 'value': jsonEncode(meta.toJson())},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return meta;
  }

  static String _ensureUniqueCode(
    String desired,
    String prefix,
    Set<String> usedCodes,
    List<int> seqRef,
  ) {
    final trimmed = desired.trim().toUpperCase();
    if (trimmed.isNotEmpty && !usedCodes.contains(trimmed)) {
      usedCodes.add(trimmed);
      return trimmed;
    }
    var candidate = formatProductCode(prefix, seqRef[0]++);
    while (usedCodes.contains(candidate)) {
      candidate = formatProductCode(prefix, seqRef[0]++);
    }
    usedCodes.add(candidate);
    return candidate;
  }

  static Future<String> previewNextProductCode() async {
    final products = await getProducts();
    final settings = await getSettings();
    final meta = await getMeta();
    final used = products.map((p) => p.productCode.toUpperCase()).toSet();
    var seq = meta.nextProductSeq;
    var candidate = formatProductCode(settings.productCodePrefix, seq);
    while (used.contains(candidate)) {
      seq += 1;
      candidate = formatProductCode(settings.productCodePrefix, seq);
    }
    return candidate;
  }

  static Future<Product> createProduct({
    required String name,
    required double originalPrice,
    required String imageDataUrl,
    String productCode = '',
    String category = '',
    int? stockQty,
    String notes = '',
  }) async {
    if (imageDataUrl.trim().isEmpty) {
      throw Exception('Product picture is required.');
    }

    final now = DateTime.now().toIso8601String();
    final existing = await getProducts();
    final settings = await getSettings();
    final meta = await getMeta();
    final usedCodes = existing.map((p) => p.productCode.toUpperCase()).toSet();
    final seqRef = [meta.nextProductSeq];
    final code = _ensureUniqueCode(
      productCode,
      settings.productCodePrefix,
      usedCodes,
      seqRef,
    );

    final product = Product(
      id: generateId('prd'),
      productCode: code,
      name: name.trim(),
      originalPrice: roundMoney(originalPrice < 0 ? 0 : originalPrice),
      imageDataUrl: imageDataUrl,
      category: category.trim(),
      stockQty: stockQty == null ? null : (stockQty < 0 ? 0 : stockQty),
      notes: notes.trim(),
      createdAt: now,
      updatedAt: now,
    );

    final db = await DatabaseHelper.database;
    await db.transaction((txn) async {
      await txn.insert(
        DatabaseHelper.tableProducts,
        _productToRow(product),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        DatabaseHelper.tableMeta,
        {
          'key': _metaKey,
          'value': jsonEncode(meta.copyWith(nextProductSeq: seqRef[0]).toJson()),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
    return product;
  }

  static Future<Product> updateProduct(
    String id, {
    required String name,
    required double originalPrice,
    required String productCode,
    required String imageDataUrl,
    String category = '',
    int? stockQty,
    String notes = '',
  }) async {
    if (imageDataUrl.trim().isEmpty) {
      throw Exception('Product picture is required.');
    }

    final existingList = await getProducts();
    Product? current;
    for (final p in existingList) {
      if (p.id == id) {
        current = p;
        break;
      }
    }
    if (current == null) throw Exception('Product not found.');

    final cleanCode = productCode.trim().toUpperCase();
    if (cleanCode.isEmpty) throw Exception('Product code is required.');

    Product? conflict;
    for (final p in existingList) {
      if (p.id != id && p.productCode.toUpperCase() == cleanCode) {
        conflict = p;
        break;
      }
    }
    if (conflict != null) {
      throw Exception('Product code "$cleanCode" is already used by ${conflict.name}.');
    }

    final updated = current.copyWith(
      productCode: cleanCode,
      name: name.trim(),
      originalPrice: roundMoney(originalPrice < 0 ? 0 : originalPrice),
      imageDataUrl: imageDataUrl,
      category: category.trim(),
      stockQty: stockQty == null ? null : (stockQty < 0 ? 0 : stockQty),
      clearStock: stockQty == null,
      notes: notes.trim(),
      updatedAt: DateTime.now().toIso8601String(),
    );

    final db = await DatabaseHelper.database;
    await db.update(
      DatabaseHelper.tableProducts,
      _productToRow(updated),
      where: 'id = ?',
      whereArgs: [id],
    );
    return updated;
  }

  static Future<void> deleteProduct(String id) async {
    final db = await DatabaseHelper.database;
    await db.delete(
      DatabaseHelper.tableProducts,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<SaleRecord> createSale({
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
    final now = DateTime.now().toIso8601String();
    final settings = await getSettings();
    final meta = await getMeta();
    final existingSales = await getSales();
    final usedReceipts = existingSales.map((s) => s.receiptNo.toUpperCase()).toSet();

    var seq = meta.nextReceiptSeq;
    var receiptNo = formatReceiptNo(settings.receiptPrefix, seq++);
    while (usedReceipts.contains(receiptNo.toUpperCase())) {
      receiptNo = formatReceiptNo(settings.receiptPrefix, seq++);
    }

    final qty = quantity < 1 ? 1 : quantity;
    final unitOriginalPrice = roundMoney(product.originalPrice);
    final originalPrice = roundMoney(unitOriginalPrice * qty);
    final finalSold = roundMoney(soldPrice < 0 ? 0 : soldPrice);
    final discount = calculateDiscount(originalPrice, finalSold);

    final rawPaid = deliveredImmediately
        ? finalSold
        : roundMoney(advancePaid < 0 ? 0 : advancePaid);
    final totalPaid = rawPaid > finalSold ? finalSold : rawPaid;
    final balanceDue = roundMoney(finalSold - totalPaid < 0 ? 0 : finalSold - totalPaid);
    final paymentStatus = derivePaymentStatus(totalPaid, finalSold);
    final isDelivered = deliveredImmediately || (finalSold > 0 && balanceDue == 0);

    final payments = <PaymentEntry>[];
    if (totalPaid > 0) {
      payments.add(
        PaymentEntry(
          id: generateId('pay'),
          amount: totalPaid,
          mode: paymentMode,
          note: paymentDescription.trim().isNotEmpty
              ? paymentDescription.trim()
              : (isDelivered ? 'Full payment received' : 'Advance deposit'),
          kind: isDelivered && balanceDue == 0 ? 'full' : 'advance',
          timestamp: now,
        ),
      );
    }

    final sale = SaleRecord(
      id: generateId('sale'),
      receiptNo: receiptNo,
      productId: product.id,
      productCode: product.productCode,
      productName: product.name,
      quantity: qty,
      unitOriginalPrice: unitOriginalPrice,
      originalPrice: originalPrice,
      soldPrice: finalSold,
      discountAmount: discount.discountAmount,
      discountPercent: discount.discountPercent,
      customerName: customerName.trim(),
      customerPhone: customerPhone.trim(),
      customerAddress: customerAddress.trim(),
      advancePaid: totalPaid,
      totalPaid: totalPaid,
      balanceDue: balanceDue,
      paymentMode: paymentMode,
      paymentDescription: paymentDescription.trim(),
      paymentStatus: paymentStatus,
      deliveryStatus: isDelivered ? 'delivered' : 'pending',
      deliveredAt: isDelivered ? now : null,
      payments: payments,
      createdAt: now,
      updatedAt: now,
    );

    final db = await DatabaseHelper.database;
    await db.transaction((txn) async {
      await txn.insert(
        DatabaseHelper.tableSales,
        _saleToRow(sale),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        DatabaseHelper.tableMeta,
        {
          'key': _metaKey,
          'value': jsonEncode(meta.copyWith(nextReceiptSeq: seq).toJson()),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      if (product.stockQty != null) {
        final nextStock = (product.stockQty! - qty) < 0 ? 0 : (product.stockQty! - qty);
        await txn.update(
          DatabaseHelper.tableProducts,
          {'stockQty': nextStock, 'updatedAt': now},
          where: 'id = ?',
          whereArgs: [product.id],
        );
      }
    });

    return sale;
  }

  static Future<SaleRecord> recordSalePayment(
    String saleId, {
    required double amount,
    required String mode,
    required String note,
    required bool markDelivered,
  }) async {
    final db = await DatabaseHelper.database;
    final rows = await db.query(
      DatabaseHelper.tableSales,
      where: 'id = ?',
      whereArgs: [saleId],
      limit: 1,
    );
    if (rows.isEmpty) throw Exception('Sale record not found.');
    final sale = _saleFromRow(rows.first);

    final paymentAmount = roundMoney(amount < 0 ? 0 : amount);
    if (paymentAmount <= 0 && !markDelivered) {
      throw Exception('Enter a valid payment amount.');
    }

    final now = DateTime.now().toIso8601String();
    final nextPayments = List<PaymentEntry>.from(sale.payments);
    if (paymentAmount > 0) {
      nextPayments.add(
        PaymentEntry(
          id: generateId('pay'),
          amount: paymentAmount,
          mode: mode,
          note: note.trim().isNotEmpty
              ? note.trim()
              : (markDelivered ? 'Final balance paid on delivery' : 'Partial payment received'),
          kind: markDelivered ? 'delivery' : 'installment',
          timestamp: now,
        ),
      );
    }

    final totalPaid = roundMoney(nextPayments.fold<double>(0, (s, p) => s + p.amount));
    final clampedPaid = totalPaid > sale.soldPrice ? sale.soldPrice : totalPaid;
    final balanceDue = roundMoney(
      sale.soldPrice - clampedPaid < 0 ? 0 : sale.soldPrice - clampedPaid,
    );
    final paymentStatus = derivePaymentStatus(clampedPaid, sale.soldPrice);
    final delivered = markDelivered || sale.deliveryStatus == 'delivered' || balanceDue == 0;

    final updated = sale.copyWith(
      payments: nextPayments,
      totalPaid: clampedPaid,
      balanceDue: balanceDue,
      paymentStatus: paymentStatus,
      deliveryStatus: delivered ? 'delivered' : 'pending',
      deliveredAt: delivered ? (sale.deliveredAt ?? now) : null,
      updatedAt: now,
    );

    await db.update(
      DatabaseHelper.tableSales,
      _saleToRow(updated),
      where: 'id = ?',
      whereArgs: [saleId],
    );
    return updated;
  }

  static Future<void> deleteSale(String id) async {
    final db = await DatabaseHelper.database;
    await db.delete(
      DatabaseHelper.tableSales,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<BackupPayload> exportBackupPayload() async {
    final products = await getProducts();
    final sales = await getSales();
    final settings = await getSettings();
    final meta = await getMeta();
    final exportedAt = DateTime.now().toIso8601String();
    final updatedMeta = meta.copyWith(lastBackupAt: exportedAt);
    await saveMeta(updatedMeta);

    return BackupPayload(
      app: 'LedgerFlow',
      schemaVersion: _backupSchemaVersion,
      exportedAt: exportedAt,
      products: products,
      sales: sales,
      settings: settings,
      meta: updatedMeta,
    );
  }

  static BackupPayload validateBackupJson(String rawText) {
    dynamic parsed;
    try {
      parsed = jsonDecode(rawText);
    } catch (_) {
      throw Exception('The selected file is not valid JSON.');
    }
    if (parsed is! Map<String, dynamic>) {
      throw Exception('Invalid backup structure.');
    }
    final rawProducts = parsed['products'];
    final rawSales = parsed['sales'];
    if (rawProducts is! List || rawSales is! List) {
      throw Exception('Backup file must contain "products" and "sales" arrays.');
    }

    final products = rawProducts
        .whereType<Map<String, dynamic>>()
        .map(Product.fromJson)
        .toList();
    final sales = rawSales
        .whereType<Map<String, dynamic>>()
        .map(SaleRecord.fromJson)
        .toList();

    final settingsMap = parsed['settings'] is Map<String, dynamic>
        ? parsed['settings'] as Map<String, dynamic>
        : <String, dynamic>{};
    final metaMap = parsed['meta'] is Map<String, dynamic>
        ? parsed['meta'] as Map<String, dynamic>
        : <String, dynamic>{};

    return BackupPayload(
      app: 'LedgerFlow',
      schemaVersion: (parsed['schemaVersion'] as num?)?.toInt() ?? 1,
      exportedAt: parsed['exportedAt']?.toString() ?? DateTime.now().toIso8601String(),
      products: products,
      sales: sales,
      settings: BusinessSettings.fromJson(settingsMap, kDefaultSettings),
      meta: DatabaseMeta.fromJson(metaMap, kDefaultMeta).copyWith(seeded: true),
    );
  }

  static Future<RestoreResult> restoreBackupPayload(
    BackupPayload payload,
    String mode, // 'merge' | 'replace'
  ) async {
    final db = await DatabaseHelper.database;
    if (mode == 'replace') {
      await db.transaction((txn) async {
        await txn.delete(DatabaseHelper.tableProducts);
        await txn.delete(DatabaseHelper.tableSales);
        for (final p in payload.products) {
          if (p.id.isNotEmpty && p.name.isNotEmpty) {
            await txn.insert(
              DatabaseHelper.tableProducts,
              _productToRow(p),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
        for (final s in payload.sales) {
          if (s.id.isNotEmpty && s.receiptNo.isNotEmpty) {
            await txn.insert(
              DatabaseHelper.tableSales,
              _saleToRow(s),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
        await txn.insert(
          DatabaseHelper.tableSettings,
          {'key': _settingsKey, 'value': jsonEncode(payload.settings.toJson())},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        await txn.insert(
          DatabaseHelper.tableMeta,
          {'key': _metaKey, 'value': jsonEncode(payload.meta.copyWith(seeded: true).toJson())},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      });
      return RestoreResult(
        productsCount: payload.products.length,
        salesCount: payload.sales.length,
      );
    }

    final existingProducts = await getProducts();
    final existingSales = await getSales();
    final currentMeta = await getMeta();

    final existingProductIds = existingProducts.map((p) => p.id).toSet();
    final existingProductCodes = existingProducts.map((p) => p.productCode.toUpperCase()).toSet();
    final existingSaleIds = existingSales.map((s) => s.id).toSet();
    final existingReceiptNos = existingSales.map((s) => s.receiptNo.toUpperCase()).toSet();

    var mergedProducts = 0;
    var mergedSales = 0;

    await db.transaction((txn) async {
      for (final p in payload.products) {
        if (p.id.isEmpty || p.name.isEmpty || p.productCode.isEmpty) continue;
        if (existingProductIds.contains(p.id) ||
            existingProductCodes.contains(p.productCode.toUpperCase())) {
          continue;
        }
        await txn.insert(DatabaseHelper.tableProducts, _productToRow(p));
        existingProductIds.add(p.id);
        existingProductCodes.add(p.productCode.toUpperCase());
        mergedProducts += 1;
      }

      for (final s in payload.sales) {
        if (s.id.isEmpty || s.receiptNo.isEmpty) continue;
        if (existingSaleIds.contains(s.id) ||
            existingReceiptNos.contains(s.receiptNo.toUpperCase())) {
          continue;
        }
        await txn.insert(DatabaseHelper.tableSales, _saleToRow(s));
        existingSaleIds.add(s.id);
        existingReceiptNos.add(s.receiptNo.toUpperCase());
        mergedSales += 1;
      }

      final nextMeta = currentMeta.copyWith(
        nextProductSeq: currentMeta.nextProductSeq > payload.meta.nextProductSeq
            ? currentMeta.nextProductSeq
            : payload.meta.nextProductSeq,
        nextReceiptSeq: currentMeta.nextReceiptSeq > payload.meta.nextReceiptSeq
            ? currentMeta.nextReceiptSeq
            : payload.meta.nextReceiptSeq,
        seeded: true,
      );
      await txn.insert(
        DatabaseHelper.tableMeta,
        {'key': _metaKey, 'value': jsonEncode(nextMeta.toJson())},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });

    return RestoreResult(productsCount: mergedProducts, salesCount: mergedSales);
  }

  static Future<void> clearAllBusinessData() async {
    final db = await DatabaseHelper.database;
    await db.transaction((txn) async {
      await txn.delete(DatabaseHelper.tableProducts);
      await txn.delete(DatabaseHelper.tableSales);
      await txn.insert(
        DatabaseHelper.tableMeta,
        {'key': _metaKey, 'value': jsonEncode(kDefaultMeta.copyWith(seeded: true).toJson())},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  static Future<void> loadSampleCatalog() async {
    final seed = buildInitialSeed();
    final db = await DatabaseHelper.database;
    await db.transaction((txn) async {
      for (final p in seed.products) {
        await txn.insert(
          DatabaseHelper.tableProducts,
          _productToRow(p),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final s in seed.sales) {
        await txn.insert(
          DatabaseHelper.tableSales,
          _saleToRow(s),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await txn.insert(
        DatabaseHelper.tableMeta,
        {'key': _metaKey, 'value': jsonEncode(seed.meta.toJson())},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });
  }

  static String _normalizeHeader(String h) =>
      h.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  static List<ParsedProductImportRow> parseProductImportText(String rawText) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) return const [];

    if (trimmed.startsWith('[') || trimmed.startsWith('{')) {
      final parsed = jsonDecode(trimmed);
      List<dynamic> items = const [];
      if (parsed is List) {
        items = parsed;
      } else if (parsed is Map<String, dynamic> && parsed['products'] is List) {
        items = parsed['products'] as List;
      }
      if (items.isEmpty) {
        throw Exception('JSON must be an array of products or contain a "products" array.');
      }

      return List<ParsedProductImportRow>.generate(items.length, (idx) {
        final obj = items[idx] is Map<String, dynamic>
            ? items[idx] as Map<String, dynamic>
            : <String, dynamic>{};
        final name = (obj['name'] ?? obj['productName'] ?? obj['title'] ?? '').toString().trim();
        final rawPrice = double.tryParse(
            (obj['originalPrice'] ?? obj['price'] ?? obj['rate'] ?? '').toString());
        final code = (obj['productCode'] ?? obj['code'] ?? obj['sku'] ?? '')
            .toString()
            .trim()
            .toUpperCase();
        final category = (obj['category'] ?? '').toString().trim();
        final rawStock = obj['stockQty'] ?? obj['stock'] ?? obj['qty'] ?? obj['quantity'];
        final stockNum = rawStock == null || rawStock.toString().trim().isEmpty
            ? null
            : double.tryParse(rawStock.toString().trim());
        final stockQty = stockNum == null ? null : (stockNum < 0 ? 0 : stockNum.floor());
        final notes = (obj['notes'] ?? obj['description'] ?? '').toString().trim();

        String? error;
        if (name.isEmpty) {
          error = 'Missing product name';
        } else if (rawPrice == null || rawPrice < 0) {
          error = 'Invalid price';
        }

        return ParsedProductImportRow(
          rowIndex: idx + 1,
          name: name,
          originalPrice: rawPrice != null ? roundMoney(rawPrice) : 0,
          productCode: code,
          category: category,
          stockQty: stockQty,
          notes: notes,
          error: error,
        );
      });
    }

    // CSV parsing
    final normalized = trimmed.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final matrix = const CsvToListConverter(eol: '\n', shouldParseNumbers: false)
        .convert(normalized)
        .map((r) => r.map((c) => c.toString().trim()).toList())
        .where((r) => r.any((c) => c.isNotEmpty))
        .toList();

    if (matrix.isEmpty) return const [];

    final firstRowNorm = matrix[0].map(_normalizeHeader).toList();
    const headerKeys = {
      'name', 'productname', 'title', 'item',
      'price', 'originalprice', 'rate',
      'code', 'productcode', 'sku',
    };
    final looksLikeHeader = firstRowNorm.any(headerKeys.contains);
    final dataRows = looksLikeHeader ? matrix.sublist(1) : matrix;

    int findCol(List<String> aliases, int fallback) {
      if (!looksLikeHeader) return fallback;
      return firstRowNorm.indexWhere((h) => aliases.contains(h));
    }

    final nameIdx = findCol(['name', 'productname', 'title', 'item'], 0);
    final priceIdx = findCol(['price', 'originalprice', 'rate', 'amount', 'unitprice'], 1);
    final codeIdx = findCol(['productcode', 'code', 'sku', 'itemcode'], 2);
    final categoryIdx = findCol(['category', 'group', 'type'], 3);
    final stockIdx = findCol(['stockqty', 'stock', 'qty', 'quantity'], 4);
    final notesIdx = findCol(['notes', 'description', 'note', 'desc'], 5);

    return List<ParsedProductImportRow>.generate(dataRows.length, (idx) {
      final row = dataRows[idx];
      String cell(int i) => (i >= 0 && i < row.length) ? row[i].trim() : '';

      final name = cell(nameIdx);
      final rawPriceStr = cell(priceIdx).replaceAll(RegExp(r'[^0-9.-]'), '');
      final price = rawPriceStr.isEmpty ? null : double.tryParse(rawPriceStr);
      final code = cell(codeIdx).toUpperCase();
      final category = cell(categoryIdx);
      final rawStockStr = cell(stockIdx);
      final stockNum = rawStockStr.isEmpty ? null : double.tryParse(rawStockStr);
      final stockQty = stockNum == null ? null : (stockNum < 0 ? 0 : stockNum.floor());
      final notes = cell(notesIdx);

      String? error;
      if (name.isEmpty) {
        error = 'Missing product name';
      } else if (price == null || price < 0) {
        error = 'Invalid price';
      }

      return ParsedProductImportRow(
        rowIndex: looksLikeHeader ? idx + 2 : idx + 1,
        name: name,
        originalPrice: price != null ? roundMoney(price) : 0,
        productCode: code,
        category: category,
        stockQty: stockQty,
        notes: notes,
        error: error,
      );
    });
  }

  static Future<ImportResult> commitProductImport(
    List<ParsedProductImportRow> rows,
    bool updateExistingByCode,
  ) async {
    final validRows = rows.where((r) => r.error == null).toList();
    final existing = await getProducts();
    final settings = await getSettings();
    final meta = await getMeta();

    final byCode = <String, Product>{
      for (final p in existing) p.productCode.toUpperCase(): p,
    };
    final usedCodes = byCode.keys.toSet();
    final seqRef = [meta.nextProductSeq];
    final now = DateTime.now().toIso8601String();

    var added = 0;
    var updated = 0;
    var skipped = rows.length - validRows.length;

    final db = await DatabaseHelper.database;
    await db.transaction((txn) async {
      for (final row in validRows) {
        final providedCode = row.productCode.trim().toUpperCase();
        if (providedCode.isNotEmpty && byCode.containsKey(providedCode)) {
          if (updateExistingByCode) {
            final prev = byCode[providedCode]!;
            final next = prev.copyWith(
              name: row.name,
              originalPrice: row.originalPrice,
              category: row.category.isNotEmpty ? row.category : prev.category,
              stockQty: row.stockQty ?? prev.stockQty,
              notes: row.notes.isNotEmpty ? row.notes : prev.notes,
              updatedAt: now,
            );
            await txn.insert(
              DatabaseHelper.tableProducts,
              _productToRow(next),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
            byCode[providedCode] = next;
            updated += 1;
          } else {
            skipped += 1;
          }
          continue;
        }

        final finalCode = _ensureUniqueCode(
          providedCode,
          settings.productCodePrefix,
          usedCodes,
          seqRef,
        );
        final product = Product(
          id: generateId('prd'),
          productCode: finalCode,
          name: row.name,
          originalPrice: row.originalPrice,
          imageDataUrl: null,
          category: row.category,
          stockQty: row.stockQty,
          notes: row.notes,
          createdAt: now,
          updatedAt: now,
        );
        await txn.insert(
          DatabaseHelper.tableProducts,
          _productToRow(product),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        byCode[finalCode] = product;
        added += 1;
      }

      await txn.insert(
        DatabaseHelper.tableMeta,
        {
          'key': _metaKey,
          'value': jsonEncode(meta.copyWith(nextProductSeq: seqRef[0]).toJson()),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });

    return ImportResult(added: added, updated: updated, skipped: skipped);
  }

  static String buildProductsCsv(List<Product> products) {
    final header = ['name', 'price', 'productCode', 'category', 'stock', 'notes'].join(',');
    final lines = products.map((p) => [
          p.name,
          p.originalPrice,
          p.productCode,
          p.category,
          p.stockQty ?? '',
          p.notes,
        ].map(csvEscape).join(','));
    return [header, ...lines].join('\n');
  }

  static String buildSalesCsv(List<SaleRecord> sales) {
    final header = [
      'receiptNo',
      'date',
      'customerName',
      'customerPhone',
      'customerAddress',
      'productCode',
      'productName',
      'quantity',
      'originalPrice',
      'soldPrice',
      'discountAmount',
      'discountPercent',
      'totalPaid',
      'balanceDue',
      'paymentMode',
      'paymentDescription',
      'paymentStatus',
      'deliveryStatus',
      'deliveredAt',
    ].join(',');
    final lines = sales.map((s) => [
          s.receiptNo,
          s.createdAt,
          s.customerName,
          s.customerPhone,
          s.customerAddress,
          s.productCode,
          s.productName,
          s.quantity,
          s.originalPrice,
          s.soldPrice,
          s.discountAmount,
          s.discountPercent,
          s.totalPaid,
          s.balanceDue,
          s.paymentMode,
          s.paymentDescription,
          s.paymentStatus,
          s.deliveryStatus,
          s.deliveredAt ?? '',
        ].map(csvEscape).join(','));
    return [header, ...lines].join('\n');
  }
}
