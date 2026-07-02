import 'dart:io';
import 'package:sqflite/sqflite.dart';
import 'package:path_provider/path_provider.dart';
import '../models/clothing.dart';
import '../core/database.dart';

/// 衣物数据仓库实现（服务层）
class ClothingRepository {
  Future<int> insert(ClothingItem item) async {
    item.imagePath = await _ensurePersisted(item.imagePath);
    final db = await DatabaseInit.database;
    return db.insert('clothing', item.toMap());
  }

  Future<int> update(ClothingItem item) async {
    item.imagePath = await _ensurePersisted(item.imagePath);
    final db = await DatabaseInit.database;
    item.updatedAt = DateTime.now();
    return db.update('clothing', item.toMap(), where: 'id = ?', whereArgs: [item.id]);
  }

  /// ponytail: copy image to app-docs so Android junk cleaner won't eat it
  static Future<String?> _ensurePersisted(String? path) async {
    if (path == null || !File(path).existsSync()) return path;
    final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/wardrobe_images');
    if (!await dir.exists()) await dir.create(recursive: true);
    final dest = '${dir.path}/${DateTime.now().millisecondsSinceEpoch}_${path.split('/').last}';
    await File(path).copy(dest);
    return dest;
  }

  Future<int> delete(int id) async {
    final db = await DatabaseInit.database;
    return db.delete('clothing', where: 'id = ?', whereArgs: [id]);
  }

  Future<ClothingItem?> getById(int id) async {
    final db = await DatabaseInit.database;
    final rows = await db.query('clothing', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return ClothingItem.fromMap(rows.first);
  }

  Future<List<ClothingItem>> getAll({String? orderBy}) async {
    final db = await DatabaseInit.database;
    final rows = await db.query('clothing', orderBy: orderBy ?? 'updatedAt DESC');
    return rows.map((m) => ClothingItem.fromMap(m)).toList();
  }

  Future<List<ClothingItem>> search(String query) async {
    final db = await DatabaseInit.database;
    final safe = query.replaceAll(RegExp(r"[^\u4e00-\u9fa5a-zA-Z0-9\u3040-\u309f\u30a0-\u30ff ]"), ' ');
    try {
      final rows = await db.rawQuery('''
        SELECT c.* FROM clothing c
        JOIN clothing_fts fts ON c.id = fts.rowid
        WHERE clothing_fts MATCH ?
        ORDER BY rank LIMIT 50
      ''', [safe]);
      return rows.map((m) => ClothingItem.fromMap(m)).toList();
    } catch (_) {
      final like = '%$query%';
      final rows = await db.rawQuery('''
        SELECT * FROM clothing
        WHERE name LIKE ? OR category LIKE ? OR color LIKE ?
        OR material LIKE ? OR brand LIKE ? OR notes LIKE ?
        ORDER BY updatedAt DESC LIMIT 50
      ''', [like, like, like, like, like, like]);
      return rows.map((m) => ClothingItem.fromMap(m)).toList();
    }
  }

  Future<List<ClothingItem>> getByCategory(String category) async {
    final db = await DatabaseInit.database;
    final rows = await db.query('clothing',
        where: 'category = ?', whereArgs: [category], orderBy: 'updatedAt DESC');
    return rows.map((m) => ClothingItem.fromMap(m)).toList();
  }

  Future<Map<String, int>> getCategoryCounts() async {
    final db = await DatabaseInit.database;
    final rows = await db.rawQuery('SELECT category, COUNT(*) as cnt FROM clothing GROUP BY category');
    final result = <String, int>{};
    for (final r in rows) {
      result[r['category'] as String] = r['cnt'] as int;
    }
    return result;
  }

  Future<int> getTotalCount() async {
    final db = await DatabaseInit.database;
    final r = await db.rawQuery('SELECT COUNT(*) as cnt FROM clothing');
    return Sqflite.firstIntValue(r) ?? 0;
  }
}

