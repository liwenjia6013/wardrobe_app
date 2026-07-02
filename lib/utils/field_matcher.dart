import '../models/clothing.dart';

/// 字段匹配验证工具类（工具层）
class FieldMatcher {
  static const _colorOptions = [
    '白色', '黑色', '灰色', '红色', '蓝色', '绿色', '黄色', '粉色',
    '紫色', '棕色', '米色', '卡其', '牛仔', '印花', '其他',
  ];

  /// 模糊匹配分类
  static String matchCategory(String input) {
    if (ClothingItem.categories.contains(input)) return input;
    for (final c in ClothingItem.categories) {
      if (c.contains(input) || input.contains(c)) return c;
    }
    return '其他';
  }

  /// 模糊匹配颜色
  static String matchColor(String input) {
    if (_colorOptions.contains(input)) return input;
    for (final c in _colorOptions) {
      if (c.contains(input) || input.contains(c)) return c;
    }
    return '其他';
  }

  /// 将季节名称列表转为 bitmask
  static int seasonsToMask(List<String> seasons) {
    int mask = 0;
    for (final s in seasons) {
      final idx = ClothingItem.seasonLabels.indexOf(s);
      if (idx >= 0) mask |= ClothingItem.seasonBits[idx];
    }
    return mask;
  }

  /// 过滤出合法标签
  static List<String> filterTags(List<String> tags) {
    const valid = ['日常', '通勤', '正式', '休闲', '运动', '约会', '旅行', '居家'];
    return tags.where((t) => valid.contains(t)).toList();
  }

  /// 格式化文件大小
  static String formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
