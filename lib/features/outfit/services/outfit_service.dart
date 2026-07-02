import '../../../services/clothing_repository.dart';
import '../../../core/app_settings.dart';
import '../../../models/clothing.dart';
import '../models/weather_info.dart';
import '../models/outfit_recommendation.dart';
import 'weather_service.dart';
import 'outfit_recommender.dart';

/// 穿搭推荐编排服务
///
/// 封装完整的推荐流程：
///   获取城市 → 获取天气 → 获取衣橱 → 生成推荐
class OutfitService {
  final _repo = ClothingRepository();

  /// ponytail: essential categories for outfit completeness
  static const _essentials = {'上衣', '下装'};

  /// 加载并生成穿搭推荐
  /// 返回 null 表示城市未设置
  Future<OutfitResult?> loadRecommendations() async {
    final city = await AppSettings.getCity();
    if (city.isEmpty) return null;

    final weather = await WeatherService.fetchWeather(city);
    final wardrobe = await _repo.getAll();
    final style = await AppSettings.getStyle();

    final request = OutfitRequest(weather: weather, wardrobe: wardrobe, style: style);
    final recommendations = OutfitRecommender.recommend(request);
    final missing = _detectMissing(wardrobe, weather.temperature);

    return OutfitResult(weather: weather, style: style, recommendations: recommendations, missingHint: missing);
  }

  /// ponytail: check which essential categories have no suitable items
  List<String> _detectMissing(List<ClothingItem> wardrobe, double temp) {
    final missing = <String>[];
    for (final cat in _essentials) {
      final ok = wardrobe.any((i) => i.category == cat && _seasonMatch(i, temp));
      if (!ok) missing.add(cat);
    }
    if (temp < 15) {
      final hasOuter = wardrobe.any((i) => i.category == '外套' && _seasonMatch(i, temp));
      if (!hasOuter) missing.add('外套');
    }
    return missing;
  }

  bool _seasonMatch(ClothingItem item, double temp) {
    final seasons = item.seasons.map((s) => s.toLowerCase()).toSet();
    if (seasons.isEmpty) return true;
    if (temp > 30) return seasons.contains('夏');
    if (temp > 20) return seasons.any((s) => {'春', '夏', '秋'}.contains(s));
    if (temp > 10) return seasons.any((s) => {'春', '秋'}.contains(s));
    return seasons.any((s) => {'冬', '秋'}.contains(s));
  }

  /// 切换风格并重新推荐
  Future<OutfitResult> switchStyle(WeatherInfo weather, String newStyle) async {
    await AppSettings.setStyle(newStyle);
    final wardrobe = await _repo.getAll();
    final request = OutfitRequest(weather: weather, wardrobe: wardrobe, style: newStyle);
    final recommendations = OutfitRecommender.recommend(request);
    return OutfitResult(weather: weather, style: newStyle, recommendations: recommendations);
  }
}

/// 推荐结果封装
class OutfitResult {
  final WeatherInfo weather;
  final String style;
  final List<OutfitRecommendation> recommendations;
  final List<String> missingHint;

  const OutfitResult({
    required this.weather,
    required this.style,
    required this.recommendations,
    this.missingHint = const [],
  });
}
