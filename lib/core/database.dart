import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

/// SQLite 数据库初始化（基础服务层）
class DatabaseInit {
  static Database? _instance;
  static bool _fts5Available = false;
  static bool _fts5Detected = false;

  static bool get isFts5Available => _fts5Available;

  static Future<Database> get database async {
    if (_instance != null) return _instance!;
    // ponytail: guard against concurrent init from IndexedStack loading both tabs at once
    if (_initLock != null) return _initLock!;
    _initLock = _initWithFts5();
    _instance = await _initLock;
    _initLock = null;
    return _instance!;
  }
  static Future<Database>? _initLock;

  static Future<Database> _initWithFts5() async {
    await _detectFts5();
    return _init();
  }

  /// 检测当前设备是否支持 FTS5（先于数据库打开执行）
  static Future<void> _detectFts5() async {
    if (_fts5Detected) return;
    _fts5Detected = true;
    try {
      final testDb = await databaseFactory.openDatabase(inMemoryDatabasePath);
      try {
        await testDb.execute('CREATE VIRTUAL TABLE test_fts USING fts5(content TEXT)');
        await testDb.execute('DROP TABLE test_fts');
        _fts5Available = true;
      } catch (_) {
        _fts5Available = false;
      }
      await testDb.close();
    } catch (_) {
      _fts5Available = false;
    }
  }

  static Future<Database> _init() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'wardrobe.db');
    return openDatabase(
      path,
      version: 1,
      onCreate: _createSchema,
    );
  }

  /// 关闭当前数据库连接
  static Future<void> close() async {
    if (_instance != null) {
      await _instance!.close();
      _instance = null;
    }
  }

  /// 重置实例缓存（用于数据库恢复后强制重新打开）
  static void reset() {
    _instance = null;
  }

  static Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS clothing (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        color TEXT NOT NULL,
        material TEXT,
        brand TEXT,
        price REAL,
        purchaseDate TEXT,
        notes TEXT,
        tags TEXT DEFAULT '[]',
        imagePath TEXT,
        seasonMask INTEGER DEFAULT 15,
        createdAt TEXT NOT NULL,
        updatedAt TEXT NOT NULL
      )
    ''');

    if (_fts5Available) {
      // 安全地创建 FTS5
      try {
        await db.execute('''
          CREATE VIRTUAL TABLE IF NOT EXISTS clothing_fts USING fts5(
            name, category, color, material, brand, notes, tags,
            content='clothing', content_rowid='id'
          )
        ''');
        await db.execute('''
          CREATE TRIGGER IF NOT EXISTS clothing_ai AFTER INSERT ON clothing BEGIN
            INSERT INTO clothing_fts(rowid, name, category, color, material, brand, notes, tags)
            VALUES (new.id, new.name, new.category, new.color, new.material, new.brand, new.notes, new.tags);
          END
        ''');
        await db.execute('''
          CREATE TRIGGER IF NOT EXISTS clothing_ad AFTER DELETE ON clothing BEGIN
            INSERT INTO clothing_fts(clothing_fts, rowid, name, category, color, material, brand, notes, tags)
            VALUES ('delete', old.id, old.name, old.category, old.color, old.material, old.brand, old.notes, old.tags);
          END
        ''');
        await db.execute('''
          CREATE TRIGGER IF NOT EXISTS clothing_au AFTER UPDATE ON clothing BEGIN
            INSERT INTO clothing_fts(clothing_fts, rowid, name, category, color, material, brand, notes, tags)
            VALUES ('delete', old.id, old.name, old.category, old.color, old.material, old.brand, old.notes, old.tags);
            INSERT INTO clothing_fts(rowid, name, category, color, material, brand, notes, tags)
            VALUES (new.id, new.name, new.category, new.color, new.material, new.brand, new.notes, new.tags);
          END
        ''');
      } catch (_) {}
    }

    // 索引
    await db.execute('CREATE INDEX IF NOT EXISTS idx_clothing_category ON clothing(category)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_clothing_color ON clothing(color)');
  }
}
