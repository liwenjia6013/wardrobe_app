import '../../../models/clothing.dart';
import 'weather_info.dart';

/// 穿搭推荐结果（领域模型）
class OutfitRecommendation {
  final String name;
  final String description;
  final List<ClothingItem> items;
  final String style;

  const OutfitRecommendation({
    required this.name,
    required this.description,
    required this.items,
    required this.style,
  });
}

/// 穿搭推荐请求参数
class OutfitRequest {
  final WeatherInfo weather;
  final List<ClothingItem> wardrobe;
  final String style;

  const OutfitRequest({
    required this.weather,
    required this.wardrobe,
    required this.style,
  });
}
