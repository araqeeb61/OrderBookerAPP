import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static const String dbName = 'ledgerflow_offline.db';
  static const int dbVersion = 1;

  static const String tableProducts = 'products';
  static const String tableSales = 'sales';
  static const String tableSettings = 'settings';
  static const String tableMeta = 'meta';

  static Database? _database;

  static Future<Database> get database async {
    if (_database != null && _database!.isOpen) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  static Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, dbName);

    return openDatabase(
      fullPath,
      version: dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE $tableProducts (
            id TEXT PRIMARY KEY,
            productCode TEXT NOT NULL UNIQUE,
            name TEXT NOT NULL,
            originalPrice REAL NOT NULL,
            imageDataUrl TEXT,
            category TEXT NOT NULL DEFAULT '',
            stockQty INTEGER,
            notes TEXT NOT NULL DEFAULT '',
            createdAt TEXT NOT NULL,
            updatedAt TEXT NOT NULL
          )
        ''');
        await db.execute(
            'CREATE INDEX idx_products_name ON $tableProducts (name)');
        await db.execute(
            'CREATE INDEX idx_products_updatedAt ON $tableProducts (updatedAt)');

        await db.execute('''
          CREATE TABLE $tableSales (
            id TEXT PRIMARY KEY,
            receiptNo TEXT NOT NULL UNIQUE,
            productId TEXT,
            productCode TEXT NOT NULL,
            productName TEXT NOT NULL,
            quantity INTEGER NOT NULL,
            unitOriginalPrice REAL NOT NULL,
            originalPrice REAL NOT NULL,
            soldPrice REAL NOT NULL,
            discountAmount REAL NOT NULL,
            discountPercent REAL NOT NULL,
            customerName TEXT NOT NULL,
            customerPhone TEXT NOT NULL,
            customerAddress TEXT NOT NULL DEFAULT '',
            advancePaid REAL NOT NULL,
            totalPaid REAL NOT NULL,
            balanceDue REAL NOT NULL,
            paymentMode TEXT NOT NULL,
            paymentDescription TEXT NOT NULL DEFAULT '',
            paymentStatus TEXT NOT NULL,
            deliveryStatus TEXT NOT NULL,
            deliveredAt TEXT,
            paymentsJson TEXT NOT NULL DEFAULT '[]',
            createdAt TEXT NOT NULL,
            updatedAt TEXT NOT NULL
          )
        ''');
        await db.execute(
            'CREATE INDEX idx_sales_createdAt ON $tableSales (createdAt)');
        await db.execute(
            'CREATE INDEX idx_sales_paymentStatus ON $tableSales (paymentStatus)');
        await db.execute(
            'CREATE INDEX idx_sales_productCode ON $tableSales (productCode)');

        await db.execute('''
          CREATE TABLE $tableSettings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE $tableMeta (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
      },
    );
  }
}
