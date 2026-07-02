/// 天气信息（领域模型）
class WeatherInfo {
  final double temperature;
  final int weatherCode;
  final String condition;
  final String city;

  const WeatherInfo({
    required this.temperature,
    required this.weatherCode,
    required this.condition,
    required this.city,
  });

  /// 是否为雨天
  bool get isRainy => weatherCode >= 40 && weatherCode <= 70;
  /// 是否为雪天
  bool get isSnowy => weatherCode >= 71 && weatherCode <= 86;
  /// 温度区间描述
  String get tempRange {
    if (temperature > 30) return '炎热';
    if (temperature > 20) return '温暖';
    if (temperature > 10) return '凉爽';
    return '寒冷';
  }
}
