import '../../../models/clothing.dart';
import '../models/weather_info.dart';
import '../models/outfit_recommendation.dart';

/// 穿搭推荐引擎（核心算法）
///
/// 算法流程：
///   1. 按温度区间过滤合适季节的衣物
///   2. 按风格偏好过滤（标签匹配）
///   3. 上装 + 下装颜色搭配
///   4. 雨雪天附加防水/保暖配饰
///   5. 生成不超过 5 套推荐组合
class OutfitRecommender {
  /// 风格选项（供外部使用）
  static const List<String> styleOptions = [
    '不限', '日常', '通勤', '正式', '休闲', '运动', '约会', '旅行', '居家',
  ];

  /// 生成穿搭推荐
  static List<OutfitRecommendation> recommend(OutfitRequest request) {
    final weather = request.weather;
    final wardrobe = request.wardrobe;
    final style = request.style;
    final temp = weather.temperature;

    // 1. 按品类分组
    final tops = _filter(wardrobe, {'上衣', '外套', '连衣裙'}, temp, style);
    final bottoms = _filter(wardrobe, {'下装'}, temp, style);
    final shoes = _filter(wardrobe, {'鞋'}, temp, style);
    final accessories = _filter(wardrobe, {'配饰'}, temp, style);

    // 2. 生成组合
    return _composeOutfits(tops, bottoms, shoes, accessories, weather, style);
  }

  /// 按品类 + 温度 + 风格过滤
  static List<ClothingItem> _filter(
    List<ClothingItem> items, Set<String> categories, double temp, String style,
  ) {
    return items
        .where((c) => categories.contains(c.category))
        .where((c) => _matchTemperature(c, temp))
        .where((c) => _matchStyle(c, style))
        .toList();
  }

  /// 温度匹配：根据季节标签判断是否适合当前温度
  static bool _matchTemperature(ClothingItem item, double temp) {
    final seasons = item.seasons.map((s) => s.toLowerCase()).toSet();
    if (seasons.isEmpty) return true; // 无季节标签默认放行

    if (temp > 30) return seasons.contains('夏');
    if (temp > 20) return seasons.containsAny({'春', '夏', '秋'});
    if (temp > 10) return seasons.containsAny({'春', '秋'});
    return seasons.containsAny({'冬', '秋'});
  }

  /// 风格匹配：标签包含目标风格
  static bool _matchStyle(ClothingItem item, String style) {
    if (style.isEmpty || style == '不限') return true;
    return item.tags.any((t) => t.contains(style));
  }

  /// 颜色搭配：避免撞色冲突
  static bool _colorsMatch(String c1, String c2) {
    const clashes = {
      '红色': {'绿色', '粉色'},
      '绿色': {'红色', '橙色'},
      '蓝色': {'紫色'},
      '黄色': {'紫色'},
    };
    final bad = clashes[c1];
    return bad == null || !bad.contains(c2);
  }

  /// 组合穿搭
  static List<OutfitRecommendation> _composeOutfits(
    List<ClothingItem> tops,
    List<ClothingItem> bottoms,
    List<ClothingItem> shoes,
    List<ClothingItem> accessories,
    WeatherInfo weather,
    String style,
  ) {
    final results = <OutfitRecommendation>[];
    final usedTops = <int>{};
    final usedBottoms = <int>{};

    // ponytail: split outerwear from base tops so they layer, not compete
    final baseTops = tops.where((t) => t.category != '外套').toList();
    final outers = tops.where((t) => t.category == '外套').toList();
    final allTops = baseTops.isNotEmpty ? baseTops : outers;

    for (final top in allTops) {
      if (results.length >= 5) break;
      if (usedTops.contains(top.id!)) continue;

      // 找颜色匹配的下装
      final matchedBottoms = bottoms.where((b) =>
        !usedBottoms.contains(b.id) && _colorsMatch(top.color, b.color)
      ).toList();
      final bottom = matchedBottoms.isNotEmpty
          ? matchedBottoms.first
          : bottoms.cast<ClothingItem?>().firstWhere(
              (b) => b != null && !usedBottoms.contains(b.id),
              orElse: () => null,
            );
      if (bottom == null) continue;

      usedTops.add(top.id!);
      usedBottoms.add(bottom.id!);

      // ponytail: include all matching shoes + accessories
      final items = [top, bottom, ...shoes, ...accessories];

      // 加色系兼容的外套作为叠穿层
      if (outers.isNotEmpty && !outers.contains(top)) {
        final compatOuter = outers.where((o) => _colorsMatch(top.color, o.color)).toList();
        if (compatOuter.isNotEmpty) items.insert(1, compatOuter.first);
      }

      results.add(OutfitRecommendation(
        name: '搭配 ${results.length + 1}',
        description: '${weather.tempRange} · ${weather.condition}',
        items: items,
        style: style == '不限' ? _guessStyle(items) : style,
      ));
    }

    // ponytail: skip if no bottom to guarantee top+bottom
    if (results.isEmpty && tops.isNotEmpty && bottoms.isNotEmpty) {
      results.add(OutfitRecommendation(
        name: '基础搭配',
        description: '基于 ${weather.city} 今日天气的推荐',
        items: [tops.first, if (bottoms.isNotEmpty) bottoms.first, ...shoes, ...accessories],
        style: style == '不限' ? _guessStyle([tops.first, if (bottoms.isNotEmpty) bottoms.first]) : style,
      ));
    }

    return results;
  }
}

/// Set 扩展方法
extension _SetExt on Set<String> {
  bool containsAny(Set<String> others) => others.any(contains);
}

/// ponytail: derive outfit style from item tags when filter is '不限'
String _guessStyle(List<ClothingItem> items) {
  const styles = ['日常', '通勤', '正式', '休闲', '运动', '约会', '旅行', '居家'];
  final counts = <String, int>{};
  for (final item in items) {
    for (final tag in item.tags) {
      if (styles.contains(tag)) counts[tag] = (counts[tag] ?? 0) + 1;
    }
  }
  if (counts.isEmpty) return '日常';
  return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
}
