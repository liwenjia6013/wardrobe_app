import '../../../models/clothing.dart';
import 'weather_info.dart';

/// 穿搭推荐结果（领域模型）
class OutfitRecommendation {
  /// 风格选项
  static const List<String> styleOptions = [
    '不限', '日常', '通勤', '正式', '休闲', '运动', '约会', '旅行', '居家',
  ];

  final String name;
  final String description;
  final List<ClothingItem> items;
  final String style;
  final String? reason;
  final double? score;

  const OutfitRecommendation({
    required this.name,
    required this.description,
    required this.items,
    required this.style,
    this.reason,
    this.score,
  });
}

/// 穿搭推荐结果封装
class OutfitResult {
  final WeatherInfo weather;
  final String style;
  final List<OutfitRecommendation> recommendations;
  final List<String> missingHint;
  final String? llmFeedback;

  const OutfitResult({
    required this.weather,
    required this.style,
    required this.recommendations,
    this.missingHint = const [],
    this.llmFeedback,
  });
}
