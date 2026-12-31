enum AppTab { products, sales, insights, backup, settings }

enum SalesStatusFilter { all, paid, advance, unpaid, due }

const List<String> kPaymentModes = [
  'Cash',
  'Bank Transfer',
  'UPI / Mobile Pay',
  'Card',
  'Cheque',
  'Other',
];

class Product {
  final String id;
  final String productCode;
  final String name;
  final double originalPrice;
  final String? imageDataUrl; // asset path ("assets/images/...") or base64 data URL
  final String category;
  final int? stockQty;
  final String notes;
  final String createdAt;
  final String updatedAt;

  const Product({
    required this.id,
    required this.productCode,
    required this.name,
    required this.originalPrice,
    this.imageDataUrl,
    this.category = '',
    this.stockQty,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  Product copyWith({
    String? id,
    String? productCode,
    String? name,
    double? originalPrice,
    String? imageDataUrl,
    bool clearImage = false,
    String? category,
    int? stockQty,
    bool clearStock = false,
    String? notes,
    String? createdAt,
    String? updatedAt,
  }) {
    return Product(
      id: id ?? this.id,
      productCode: productCode ?? this.productCode,
      name: name ?? this.name,
      originalPrice: originalPrice ?? this.originalPrice,
      imageDataUrl: clearImage ? null : (imageDataUrl ?? this.imageDataUrl),
      category: category ?? this.category,
      stockQty: clearStock ? null : (stockQty ?? this.stockQty),
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'productCode': productCode,
        'name': name,
        'originalPrice': originalPrice,
        'imageDataUrl': imageDataUrl,
        'category': category,
        'stockQty': stockQty,
        'notes': notes,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  factory Product.fromJson(Map<String, dynamic> json) {
    final rawStock = json['stockQty'];
    return Product(
      id: (json['id'] ?? '').toString(),
      productCode: (json['productCode'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      originalPrice: (json['originalPrice'] as num?)?.toDouble() ?? 0.0,
      imageDataUrl: json['imageDataUrl']?.toString(),
      category: (json['category'] ?? '').toString(),
      stockQty: rawStock == null ? null : (rawStock as num).toInt(),
      notes: (json['notes'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? DateTime.now().toIso8601String()).toString(),
      updatedAt: (json['updatedAt'] ?? DateTime.now().toIso8601String()).toString(),
    );
  }
}

class PaymentEntry {
  final String id;
  final double amount;
  final String mode;
  final String note;
  final String kind; // 'advance' | 'delivery' | 'full' | 'installment'
  final String timestamp;

  const PaymentEntry({
    required this.id,
    required this.amount,
    required this.mode,
    required this.note,
    required this.kind,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'mode': mode,
        'note': note,
        'kind': kind,
        'timestamp': timestamp,
      };

  factory PaymentEntry.fromJson(Map<String, dynamic> json) => PaymentEntry(
        id: (json['id'] ?? '').toString(),
        amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
        mode: (json['mode'] ?? 'Cash').toString(),
        note: (json['note'] ?? '').toString(),
        kind: (json['kind'] ?? 'advance').toString(),
        timestamp: (json['timestamp'] ?? DateTime.now().toIso8601String()).toString(),
      );
}

class SaleRecord {
  final String id;
  final String receiptNo;
  final String? productId;
  final String productCode;
  final String productName;
  final int quantity;
  final double unitOriginalPrice;
  final double originalPrice;
  final double soldPrice;
  final double discountAmount;
  final double discountPercent;
  final String customerName;
  final String customerPhone;
  final String customerAddress;
  final double advancePaid;
  final double totalPaid;
  final double balanceDue;
  final String paymentMode;
  final String paymentDescription;
  final String paymentStatus; // 'paid' | 'advance' | 'pending'
  final String deliveryStatus; // 'pending' | 'delivered'
  final String? deliveredAt;
  final List<PaymentEntry> payments;
  final String createdAt;
  final String updatedAt;

  const SaleRecord({
    required this.id,
    required this.receiptNo,
    this.productId,
    required this.productCode,
    required this.productName,
    required this.quantity,
    required this.unitOriginalPrice,
    required this.originalPrice,
    required this.soldPrice,
    required this.discountAmount,
    required this.discountPercent,
    required this.customerName,
    required this.customerPhone,
    this.customerAddress = '',
    required this.advancePaid,
    required this.totalPaid,
    required this.balanceDue,
    required this.paymentMode,
    this.paymentDescription = '',
    required this.paymentStatus,
    required this.deliveryStatus,
    this.deliveredAt,
    required this.payments,
    required this.createdAt,
    required this.updatedAt,
  });

  SaleRecord copyWith({
    List<PaymentEntry>? payments,
    double? totalPaid,
    double? balanceDue,
    String? paymentStatus,
    String? deliveryStatus,
    String? deliveredAt,
    String? updatedAt,
  }) {
    return SaleRecord(
      id: id,
      receiptNo: receiptNo,
      productId: productId,
      productCode: productCode,
      productName: productName,
      quantity: quantity,
      unitOriginalPrice: unitOriginalPrice,
      originalPrice: originalPrice,
      soldPrice: soldPrice,
      discountAmount: discountAmount,
      discountPercent: discountPercent,
      customerName: customerName,
      customerPhone: customerPhone,
      customerAddress: customerAddress,
      advancePaid: advancePaid,
      totalPaid: totalPaid ?? this.totalPaid,
      balanceDue: balanceDue ?? this.balanceDue,
      paymentMode: paymentMode,
      paymentDescription: paymentDescription,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
      deliveredAt: deliveredAt ?? this.deliveredAt,
      payments: payments ?? this.payments,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'receiptNo': receiptNo,
        'productId': productId,
        'productCode': productCode,
        'productName': productName,
        'quantity': quantity,
        'unitOriginalPrice': unitOriginalPrice,
        'originalPrice': originalPrice,
        'soldPrice': soldPrice,
        'discountAmount': discountAmount,
        'discountPercent': discountPercent,
        'customerName': customerName,
        'customerPhone': customerPhone,
        'customerAddress': customerAddress,
        'advancePaid': advancePaid,
        'totalPaid': totalPaid,
        'balanceDue': balanceDue,
        'paymentMode': paymentMode,
        'paymentDescription': paymentDescription,
        'paymentStatus': paymentStatus,
        'deliveryStatus': deliveryStatus,
        'deliveredAt': deliveredAt,
        'payments': payments.map((p) => p.toJson()).toList(),
        'createdAt': createdAt,
        'updatedAt': updatedAt,
      };

  factory SaleRecord.fromJson(Map<String, dynamic> json) {
    final rawPayments = json['payments'];
    final payments = rawPayments is List
        ? rawPayments
            .whereType<Map<String, dynamic>>()
            .map(PaymentEntry.fromJson)
            .toList()
        : <PaymentEntry>[];

    return SaleRecord(
      id: (json['id'] ?? '').toString(),
      receiptNo: (json['receiptNo'] ?? '').toString(),
      productId: json['productId']?.toString(),
      productCode: (json['productCode'] ?? '').toString(),
      productName: (json['productName'] ?? '').toString(),
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      unitOriginalPrice: (json['unitOriginalPrice'] as num?)?.toDouble() ?? 0.0,
      originalPrice: (json['originalPrice'] as num?)?.toDouble() ?? 0.0,
      soldPrice: (json['soldPrice'] as num?)?.toDouble() ?? 0.0,
      discountAmount: (json['discountAmount'] as num?)?.toDouble() ?? 0.0,
      discountPercent: (json['discountPercent'] as num?)?.toDouble() ?? 0.0,
      customerName: (json['customerName'] ?? '').toString(),
      customerPhone: (json['customerPhone'] ?? '').toString(),
      customerAddress: (json['customerAddress'] ?? '').toString(),
      advancePaid: (json['advancePaid'] as num?)?.toDouble() ?? 0.0,
      totalPaid: (json['totalPaid'] as num?)?.toDouble() ?? 0.0,
      balanceDue: (json['balanceDue'] as num?)?.toDouble() ?? 0.0,
      paymentMode: (json['paymentMode'] ?? 'Cash').toString(),
      paymentDescription: (json['paymentDescription'] ?? '').toString(),
      paymentStatus: (json['paymentStatus'] ?? 'pending').toString(),
      deliveryStatus: (json['deliveryStatus'] ?? 'pending').toString(),
      deliveredAt: json['deliveredAt']?.toString(),
      payments: payments,
      createdAt: (json['createdAt'] ?? DateTime.now().toIso8601String()).toString(),
      updatedAt: (json['updatedAt'] ?? DateTime.now().toIso8601String()).toString(),
    );
  }
}

class BusinessSettings {
  final String businessName;
  final String tagline;
  final String phone;
  final String address;
  final String currencySymbol;
  final String? logoDataUrl;
  final String productCodePrefix;
  final String receiptPrefix;
  final String receiptFooter;
  final double watermarkOpacity;
  final String theme; // 'light' | 'dark'

  const BusinessSettings({
    required this.businessName,
    required this.tagline,
    required this.phone,
    required this.address,
    required this.currencySymbol,
    this.logoDataUrl,
    required this.productCodePrefix,
    required this.receiptPrefix,
    required this.receiptFooter,
    required this.watermarkOpacity,
    required this.theme,
  });

  BusinessSettings copyWith({
    String? businessName,
    String? tagline,
    String? phone,
    String? address,
    String? currencySymbol,
    String? logoDataUrl,
    bool clearLogo = false,
    String? productCodePrefix,
    String? receiptPrefix,
    String? receiptFooter,
    double? watermarkOpacity,
    String? theme,
  }) {
    return BusinessSettings(
      businessName: businessName ?? this.businessName,
      tagline: tagline ?? this.tagline,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      currencySymbol: currencySymbol ?? this.currencySymbol,
      logoDataUrl: clearLogo ? null : (logoDataUrl ?? this.logoDataUrl),
      productCodePrefix: productCodePrefix ?? this.productCodePrefix,
      receiptPrefix: receiptPrefix ?? this.receiptPrefix,
      receiptFooter: receiptFooter ?? this.receiptFooter,
      watermarkOpacity: watermarkOpacity ?? this.watermarkOpacity,
      theme: theme ?? this.theme,
    );
  }

  Map<String, dynamic> toJson() => {
        'businessName': businessName,
        'tagline': tagline,
        'phone': phone,
        'address': address,
        'currencySymbol': currencySymbol,
        'logoDataUrl': logoDataUrl,
        'productCodePrefix': productCodePrefix,
        'receiptPrefix': receiptPrefix,
        'receiptFooter': receiptFooter,
        'watermarkOpacity': watermarkOpacity,
        'theme': theme,
      };

  factory BusinessSettings.fromJson(Map<String, dynamic> json, BusinessSettings fallback) {
    return BusinessSettings(
      businessName: (json['businessName'] ?? fallback.businessName).toString(),
      tagline: (json['tagline'] ?? fallback.tagline).toString(),
      phone: (json['phone'] ?? fallback.phone).toString(),
      address: (json['address'] ?? fallback.address).toString(),
      currencySymbol: (json['currencySymbol'] ?? fallback.currencySymbol).toString(),
      logoDataUrl: json.containsKey('logoDataUrl')
          ? json['logoDataUrl']?.toString()
          : fallback.logoDataUrl,
      productCodePrefix: (json['productCodePrefix'] ?? fallback.productCodePrefix).toString(),
      receiptPrefix: (json['receiptPrefix'] ?? fallback.receiptPrefix).toString(),
      receiptFooter: (json['receiptFooter'] ?? fallback.receiptFooter).toString(),
      watermarkOpacity: (json['watermarkOpacity'] as num?)?.toDouble() ?? fallback.watermarkOpacity,
      theme: (json['theme'] ?? fallback.theme).toString(),
    );
  }
}

class DatabaseMeta {
  final int nextProductSeq;
  final int nextReceiptSeq;
  final bool seeded;
  final String? lastBackupAt;

  const DatabaseMeta({
    required this.nextProductSeq,
    required this.nextReceiptSeq,
    required this.seeded,
    this.lastBackupAt,
  });

  DatabaseMeta copyWith({
    int? nextProductSeq,
    int? nextReceiptSeq,
    bool? seeded,
    String? lastBackupAt,
  }) {
    return DatabaseMeta(
      nextProductSeq: nextProductSeq ?? this.nextProductSeq,
      nextReceiptSeq: nextReceiptSeq ?? this.nextReceiptSeq,
      seeded: seeded ?? this.seeded,
      lastBackupAt: lastBackupAt ?? this.lastBackupAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'nextProductSeq': nextProductSeq,
        'nextReceiptSeq': nextReceiptSeq,
        'seeded': seeded,
        'lastBackupAt': lastBackupAt,
      };

  factory DatabaseMeta.fromJson(Map<String, dynamic> json, DatabaseMeta fallback) {
    return DatabaseMeta(
      nextProductSeq: (json['nextProductSeq'] as num?)?.toInt() ?? fallback.nextProductSeq,
      nextReceiptSeq: (json['nextReceiptSeq'] as num?)?.toInt() ?? fallback.nextReceiptSeq,
      seeded: json['seeded'] is bool ? json['seeded'] as bool : fallback.seeded,
      lastBackupAt: json['lastBackupAt']?.toString(),
    );
  }
}

class BackupPayload {
  final String app;
  final int schemaVersion;
  final String exportedAt;
  final List<Product> products;
  final List<SaleRecord> sales;
  final BusinessSettings settings;
  final DatabaseMeta meta;

  const BackupPayload({
    this.app = 'LedgerFlow',
    this.schemaVersion = 1,
    required this.exportedAt,
    required this.products,
    required this.sales,
    required this.settings,
    required this.meta,
  });

  Map<String, dynamic> toJson() => {
        'app': app,
        'schemaVersion': schemaVersion,
        'exportedAt': exportedAt,
        'products': products.map((p) => p.toJson()).toList(),
        'sales': sales.map((s) => s.toJson()).toList(),
        'settings': settings.toJson(),
        'meta': meta.toJson(),
      };
}

class ParsedProductImportRow {
  final int rowIndex;
  final String name;
  final double originalPrice;
  final String productCode;
  final String category;
  final int? stockQty;
  final String notes;
  final String? error;

  const ParsedProductImportRow({
    required this.rowIndex,
    required this.name,
    required this.originalPrice,
    required this.productCode,
    required this.category,
    required this.stockQty,
    required this.notes,
    this.error,
  });
}

class RestoreResult {
  final int productsCount;
  final int salesCount;
  const RestoreResult({required this.productsCount, required this.salesCount});
}

class ImportResult {
  final int added;
  final int updated;
  final int skipped;
  const ImportResult({required this.added, required this.updated, required this.skipped});
}
