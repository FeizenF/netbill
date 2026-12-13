import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Datasource SQLite tunggal untuk aplikasi NetBill.
/// - Mengaktifkan PRAGMA foreign_keys = ON.
/// - Mendukung migrasi aman v1 -> v2 -> v3 tanpa menghapus data lama.
/// - Mendukung path kustom (mis. inMemoryDatabasePath) untuk pengujian unit/integrasi.
class NetBillDatabase {
  NetBillDatabase({this.customPath});

  static final NetBillDatabase instance = NetBillDatabase();

  static const String databaseName = 'netbill.db';
  static const int databaseVersion = 3;

  final String? customPath;
  Database? _database;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = customPath ??
        p.join(await getDatabasesPath(), databaseName);

    return openDatabase(
      dbPath,
      version: databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        role TEXT NOT NULL DEFAULT 'customer',
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    await db.execute('''
      CREATE TABLE internet_packages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nama TEXT NOT NULL,
        kecepatan TEXT NOT NULL DEFAULT '',
        harga INTEGER NOT NULL,
        masa_berlaku_hari INTEGER NOT NULL DEFAULT 30,
        biaya_pasang INTEGER NOT NULL DEFAULT 0,
        urutan INTEGER NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL UNIQUE,
        nomor_pelanggan TEXT NOT NULL UNIQUE,
        nama TEXT NOT NULL,
        no_hp TEXT NOT NULL DEFAULT '',
        alamat_pemasangan TEXT NOT NULL DEFAULT '',
        nomor_router TEXT,
        status_layanan INTEGER NOT NULL DEFAULT 0,
        paket_id INTEGER,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (user_id) REFERENCES users(id),
        FOREIGN KEY (paket_id) REFERENCES internet_packages(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE invoices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        package_id INTEGER,
        periode TEXT NOT NULL,
        amount INTEGER NOT NULL,
        due_date TEXT NOT NULL,
        status INTEGER NOT NULL DEFAULT 0,
        proof_path TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP,
        UNIQUE(customer_id, periode),
        FOREIGN KEY (customer_id) REFERENCES customers(id),
        FOREIGN KEY (package_id) REFERENCES internet_packages(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL,
        amount INTEGER NOT NULL,
        proof_path TEXT,
        status INTEGER NOT NULL DEFAULT 0,
        verified_at TEXT,
        verification_reason TEXT,
        verified_by INTEGER,
        payment_method_name TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (invoice_id) REFERENCES invoices(id),
        FOREIGN KEY (verified_by) REFERENCES users(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE complaints (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        kategori TEXT NOT NULL,
        keterangan TEXT NOT NULL DEFAULT '',
        foto_path TEXT,
        status INTEGER NOT NULL DEFAULT 0,
        teknisi TEXT,
        jadwal_datang TEXT,
        admin_response TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (customer_id) REFERENCES customers(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE notifications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        type TEXT NOT NULL,
        title TEXT NOT NULL,
        message TEXT NOT NULL,
        read INTEGER NOT NULL DEFAULT 0,
        related_id INTEGER,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (user_id) REFERENCES users(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE package_change_requests (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER NOT NULL,
        from_package_id INTEGER,
        to_package_id INTEGER NOT NULL,
        status INTEGER NOT NULL DEFAULT 0,
        admin_fee INTEGER NOT NULL DEFAULT 0,
        admin_reason TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        processed_at TEXT,
        FOREIGN KEY (customer_id) REFERENCES customers(id),
        FOREIGN KEY (from_package_id) REFERENCES internet_packages(id),
        FOREIGN KEY (to_package_id) REFERENCES internet_packages(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE installation_requests (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customer_id INTEGER,
        nama_pemohon TEXT NOT NULL DEFAULT '',
        no_hp TEXT NOT NULL DEFAULT '',
        status INTEGER NOT NULL DEFAULT 0,
        alamat_pemasangan TEXT NOT NULL DEFAULT '',
        paket_id INTEGER,
        biaya_pasang INTEGER NOT NULL DEFAULT 0,
        catatan TEXT,
        assigned_technisi TEXT,
        jadwal_kunjungan TEXT,
        completed_at TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (customer_id) REFERENCES customers(id),
        FOREIGN KEY (paket_id) REFERENCES internet_packages(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE payment_methods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nama TEXT NOT NULL,
        tipe TEXT NOT NULL DEFAULT 'bank',
        nomor_rekening TEXT,
        atas_nama TEXT,
        gambar_qris TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    await db.execute('''
      CREATE TABLE settings (
        id INTEGER PRIMARY KEY,
        nama_isp TEXT NOT NULL DEFAULT 'NetBill RT/RW Net',
        whatsapp_number TEXT,
        alasan_penolakan_default TEXT,
        tanggal_cicilan INTEGER NOT NULL DEFAULT 20,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT DEFAULT CURRENT_TIMESTAMP
      )
    ''');

    await db.execute('''
      CREATE TABLE activity_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER,
        action TEXT NOT NULL,
        target_type TEXT,
        target_id INTEGER,
        detail TEXT,
        ip_address TEXT,
        created_at TEXT DEFAULT CURRENT_TIMESTAMP,
        FOREIGN KEY (user_id) REFERENCES users(id)
      )
    ''');

    await _createIndexes(db);
    await _ensureDefaultSettings(db);
  }

  /// Migrasi aman tanpa menghapus data pengguna yang sudah ada.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS activity_logs (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          user_id INTEGER,
          action TEXT NOT NULL,
          target_type TEXT,
          target_id INTEGER,
          detail TEXT,
          ip_address TEXT,
          created_at TEXT DEFAULT CURRENT_TIMESTAMP,
          FOREIGN KEY (user_id) REFERENCES users(id)
        )
      ''');
    }

    if (oldVersion < 3) {
      await _addColumnIfMissing(
        db,
        table: 'customers',
        column: 'no_hp',
        definition: "TEXT NOT NULL DEFAULT ''",
      );
      await _addColumnIfMissing(
        db,
        table: 'internet_packages',
        column: 'is_active',
        definition: 'INTEGER NOT NULL DEFAULT 1',
      );
      await _addColumnIfMissing(
        db,
        table: 'payments',
        column: 'payment_method_name',
        definition: 'TEXT',
      );
      await _addColumnIfMissing(
        db,
        table: 'payment_methods',
        column: 'tipe',
        definition: "TEXT NOT NULL DEFAULT 'bank'",
      );
      await _addColumnIfMissing(
        db,
        table: 'payment_methods',
        column: 'atas_nama',
        definition: 'TEXT',
      );
      await _addColumnIfMissing(
        db,
        table: 'settings',
        column: 'nama_isp',
        definition: "TEXT NOT NULL DEFAULT 'NetBill RT/RW Net'",
      );

      // Salin installation_requests agar customer_id boleh NULL tanpa kehilangan data lama.
      await db.execute('''
        CREATE TABLE installation_requests_v3 (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          customer_id INTEGER,
          nama_pemohon TEXT NOT NULL DEFAULT '',
          no_hp TEXT NOT NULL DEFAULT '',
          status INTEGER NOT NULL DEFAULT 0,
          alamat_pemasangan TEXT NOT NULL DEFAULT '',
          paket_id INTEGER,
          biaya_pasang INTEGER NOT NULL DEFAULT 0,
          catatan TEXT,
          assigned_technisi TEXT,
          jadwal_kunjungan TEXT,
          completed_at TEXT,
          created_at TEXT DEFAULT CURRENT_TIMESTAMP,
          FOREIGN KEY (customer_id) REFERENCES customers(id),
          FOREIGN KEY (paket_id) REFERENCES internet_packages(id)
        )
      ''');

      await db.execute('''
        INSERT INTO installation_requests_v3 (
          id, customer_id, status, alamat_pemasangan, paket_id,
          biaya_pasang, assigned_technisi, completed_at, created_at
        )
        SELECT
          id, customer_id, status, COALESCE(alamat_pemasangan, ''), paket_id,
          COALESCE(biaya_pasang, 0), assigned_technisi, completed_at, created_at
        FROM installation_requests
      ''');

      await db.execute('DROP TABLE installation_requests');
      await db.execute(
        'ALTER TABLE installation_requests_v3 RENAME TO installation_requests',
      );

      await _createIndexes(db);
      await _ensureDefaultSettings(db);
    }
  }

  Future<void> _addColumnIfMissing(
    Database db, {
    required String table,
    required String column,
    required String definition,
  }) async {
    final columns = await db.rawQuery('PRAGMA table_info($table)');
    final exists = columns.any((row) => row['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  Future<void> _createIndexes(Database db) async {
    const statements = [
      'CREATE INDEX IF NOT EXISTS idx_customers_user_id ON customers(user_id)',
      'CREATE INDEX IF NOT EXISTS idx_customers_no_hp ON customers(no_hp)',
      'CREATE INDEX IF NOT EXISTS idx_customers_status ON customers(status_layanan)',
      'CREATE INDEX IF NOT EXISTS idx_invoices_customer_id ON invoices(customer_id)',
      'CREATE INDEX IF NOT EXISTS idx_invoices_status ON invoices(status)',
      'CREATE INDEX IF NOT EXISTS idx_invoices_periode ON invoices(periode)',
      'CREATE INDEX IF NOT EXISTS idx_payments_invoice_id ON payments(invoice_id)',
      'CREATE INDEX IF NOT EXISTS idx_payments_status ON payments(status)',
      'CREATE INDEX IF NOT EXISTS idx_complaints_customer_id ON complaints(customer_id)',
      'CREATE INDEX IF NOT EXISTS idx_complaints_status ON complaints(status)',
      'CREATE INDEX IF NOT EXISTS idx_notifications_user_id ON notifications(user_id)',
      'CREATE INDEX IF NOT EXISTS idx_notifications_read ON notifications(user_id, read)',
      'CREATE INDEX IF NOT EXISTS idx_pkg_req_customer_id ON package_change_requests(customer_id)',
      'CREATE INDEX IF NOT EXISTS idx_inst_req_status ON installation_requests(status)',
      'CREATE INDEX IF NOT EXISTS idx_activity_logs_user_id ON activity_logs(user_id)',
    ];
    for (final sql in statements) {
      await db.execute(sql);
    }
  }

  Future<void> _ensureDefaultSettings(Database db) async {
    final existing = await db.query('settings', where: 'id = 1', limit: 1);
    if (existing.isEmpty) {
      final now = DateTime.now().toIso8601String();
      await db.insert('settings', {
        'id': 1,
        'nama_isp': 'NetBill RT/RW Net',
        'whatsapp_number': '081234567890',
        'alasan_penolakan_default':
            'Bukti transfer kurang jelas atau nominal tidak sesuai tagihan.',
        'tanggal_cicilan': 20,
        'created_at': now,
        'updated_at': now,
      });
    }
  }

  Future<void> logActivity({
    DatabaseExecutor? executor,
    int? userId,
    required String action,
    String? targetType,
    int? targetId,
    String? detail,
  }) async {
    final db = executor ?? await database;
    await db.insert('activity_logs', {
      'user_id': userId,
      'action': action,
      'target_type': targetType,
      'target_id': targetId,
      'detail': detail,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> close() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
    }
    _database = null;
  }
}
