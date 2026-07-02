import 'dart:io';
import 'dart:convert';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:sqflite/sqflite.dart';
import 'package:archive/archive.dart';
import '../core/database.dart';
import '../utils/field_matcher.dart';

/// 数据库信息
class DatabaseInfo {
  final int sizeBytes;
  final String sizeFormatted;
  final int itemCount;

  DatabaseInfo({
    required this.sizeBytes,
    required this.sizeFormatted,
    required this.itemCount,
  });
}

/// 数据备份服务（服务层）
class BackupService {
  /// 导出数据库+图片到 zip 备份文件，返回路径
  static Future<String> exportDatabase() async {
    final dbPath = await getDatabasesPath();
    final dbFile = File('$dbPath/wardrobe.db');
    if (!await dbFile.exists()) throw Exception('数据库文件不存在');

    final ts = DateTime.now().toIso8601String().split('.').first.replaceAll(':', '-');
    final backupDir = '${(await getTemporaryDirectory()).path}/backup_$ts';
    final backupDb = '$backupDir/wardrobe.db';
    final backupImages = '$backupDir/images';

    await Directory(backupImages).create(recursive: true);

    // 1. Copy database
    await dbFile.copy(backupDb);

    // 2. Copy images
    final db = await DatabaseInit.database;
    final rows = await db.rawQuery(
        "SELECT id, name, imagePath FROM clothing WHERE imagePath IS NOT NULL AND imagePath != ''");
    final imageManifest = <Map<String, String>>[];

    for (final row in rows) {
      final imgPath = row['imagePath'] as String?;
      final imgId = row['id'] as int;
      final imgName = row['name'] as String;
      if (imgPath == null || imgPath.isEmpty) continue;

      final src = File(imgPath);
      if (await src.exists()) {
        final ext = imgPath.split('.').last;
        final destName = '${imgId}_${imgName.replaceAll(RegExp(r'[\/\\:*?"<>|]'), '_')}.$ext';
        await src.copy('$backupImages/$destName');
        imageManifest.add({'id': imgId.toString(), 'file': destName, 'original': imgPath});
      }
    }

    // 3. Write manifest
    await File('$backupDir/manifest.json').writeAsString(jsonEncode(imageManifest));

    // 4. Zip it
    final zipPath = '${(await getTemporaryDirectory()).path}/衣柜管家_备份_$ts.zip';
    final encoder = ZipEncoder();
    final archive = Archive();
    await _addDirToArchive(backupDir, archive, backupDir);

    final encoded = encoder.encode(archive);
    await File(zipPath).writeAsBytes(encoded);

    // 5. Cleanup temp
    await Directory(backupDir).delete(recursive: true);

    return zipPath;
  }

  /// 分享备份 zip 文件
  static Future<void> shareBackup() async {
    final path = await exportDatabase();
    await Share.shareXFiles([XFile(path)], subject: '衣柜管家数据备份');
  }

  /// 获取数据库信息
  static Future<DatabaseInfo> getDatabaseInfo() async {
    final dbPath = await getDatabasesPath();
    final file = File('$dbPath/wardrobe.db');
    final sizeBytes = await file.exists() ? await file.length() : 0;

    final db = await DatabaseInit.database;
    final r = await db.rawQuery('SELECT COUNT(*) as cnt FROM clothing');
    final itemCount = r.first['cnt'] as int? ?? 0;

    // Count images
    int imageCount = 0;
    try {
      final imgRows = await db.rawQuery(
          "SELECT COUNT(*) as cnt FROM clothing WHERE imagePath IS NOT NULL AND imagePath != ''");
      imageCount = imgRows.first['cnt'] as int? ?? 0;
    } catch (_) {}

    return DatabaseInfo(
      sizeBytes: sizeBytes,
      sizeFormatted: '${FieldMatcher.formatSize(sizeBytes)}（附 $imageCount 张图片）',
      itemCount: itemCount,
    );
  }

  /// 从备份 zip 文件恢复数据
  /// 返回恢复的衣物数量，-1 表示取消
  static Future<int> restoreFromBackup() async {
    // 1. 选择备份文件
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return -1;
    final backupPath = result.files.single.path;
    if (backupPath == null || !File(backupPath).existsSync()) {
      throw Exception('文件不存在');
    }

    // 2. 判断文件类型：.db 直接按旧格式恢复，.zip 解压后恢复
    final isZip = backupPath.endsWith('.zip') || backupPath.endsWith('.bak');

    if (!isZip) {
      // 旧格式：直接恢复 .db 文件
      await DatabaseInit.close();
      final dbPath = await getDatabasesPath();
      await File(backupPath).copy('$dbPath/wardrobe.db');
      DatabaseInit.reset();
      final db = await DatabaseInit.database;
      final r = await db.rawQuery('SELECT COUNT(*) as cnt FROM clothing');
      return r.first['cnt'] as int? ?? 0;
    }

    // 新格式：解压 zip
    final extractDir = '${(await getTemporaryDirectory()).path}/restore_${DateTime.now().millisecondsSinceEpoch}';
    await Directory(extractDir).create(recursive: true);

    try {
      final bytes = await File(backupPath).readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);

      for (final file in archive) {
        if (file.isFile) {
          final outPath = '$extractDir/${file.name}';
          await Directory(outPath.substring(0, outPath.lastIndexOf('/'))).create(recursive: true);
          await File(outPath).writeAsBytes(file.content as List<int>);
        }
      }
    } catch (e) {
      throw Exception('解压失败: $e');
    }

    // 3. 关闭当前数据库
    await DatabaseInit.close();

    // 4. 恢复数据库
    final dbPath = await getDatabasesPath();
    final srcDb = File('$extractDir/wardrobe.db');
    if (!await srcDb.exists()) throw Exception('备份文件不包含数据库');
    await srcDb.copy('$dbPath/wardrobe.db');

    // 5. 恢复图片到 App 文档目录
    final appDir = await getApplicationDocumentsDirectory();
    final imagesDir = Directory('${appDir.path}/wardrobe_images');
    if (!await imagesDir.exists()) await imagesDir.create(recursive: true);

    final manifestFile = File('$extractDir/manifest.json');
    final manifest = manifestFile.existsSync()
        ? jsonDecode(await manifestFile.readAsString()) as List
        : <dynamic>[];

    for (final entry in manifest) {
      final srcName = entry['file'] as String;
      final srcPath = '$extractDir/images/$srcName';
      if (File(srcPath).existsSync()) {
        await File(srcPath).copy('${imagesDir.path}/$srcName');
      }
    }

    // 6. 重置数据库连接
    DatabaseInit.reset();

    // 7. 重新打开并更新图片路径
    final db = await DatabaseInit.database;

    // 删除 FTS5 触发器（不支持的设备上 UPDATE 会触发错误）
    if (!DatabaseInit.isFts5Available) {
      try {
        await db.execute('DROP TRIGGER IF EXISTS clothing_ai');
        await db.execute('DROP TRIGGER IF EXISTS clothing_ad');
        await db.execute('DROP TRIGGER IF EXISTS clothing_au');
      } catch (_) {}
    }

    // 更新 imagePath 为新的位置
    for (final entry in manifest) {
      final id = entry['id'] as int;
      final srcName = entry['file'] as String;
      final newPath = '${imagesDir.path}/$srcName';
      await db.rawUpdate('UPDATE clothing SET imagePath = ? WHERE id = ?', [newPath, id]);
    }

    // 8. 确保 FTS5 存在（仅在设备支持时）
    if (DatabaseInit.isFts5Available) {
      try {
        await db.rawQuery('SELECT rowid FROM clothing_fts LIMIT 1');
      } catch (_) {
        // FTS5 表不存在，尝试创建
        await db.execute('''
          CREATE VIRTUAL TABLE IF NOT EXISTS clothing_fts USING fts5(
            name, category, color, material, brand, notes, tags,
            content='clothing', content_rowid='id'
          )
        ''');
        final rows = await db.rawQuery(
            'SELECT id, name, category, color, material, brand, notes, tags FROM clothing');
        for (final row in rows) {
          await db.execute(
            'INSERT INTO clothing_fts(rowid, name, category, color, material, brand, notes, tags) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
            [row['id'], row['name'], row['category'], row['color'], row['material'], row['brand'], row['notes'], row['tags']],
          );
        }
      }
    }

    // 9. 清理临时目录
    await Directory(extractDir).delete(recursive: true);

    final r = await db.rawQuery('SELECT COUNT(*) as cnt FROM clothing');
    return r.first['cnt'] as int? ?? 0;
  }

  /// 递归添加目录到压缩包
  static Future<void> _addDirToArchive(String dirPath, Archive archive, String basePath) async {
    final dir = Directory(dirPath);
    await for (final entry in dir.list()) {
      if (entry is File) {
        final relPath = entry.path.substring(basePath.length + 1);
        archive.addFile(ArchiveFile(relPath, await entry.length(), await entry.readAsBytes()));
      } else if (entry is Directory) {
        await _addDirToArchive(entry.path, archive, basePath);
      }
    }
  }
}
