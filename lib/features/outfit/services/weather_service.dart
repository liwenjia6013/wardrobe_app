import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/weather_info.dart';

/// 天气服务（基础服务层）
/// 使用 Open-Meteo API（免费，无需 API Key）
class WeatherService {
  static const _baseUrl = 'https://api.open-meteo.com/v1/forecast';
  static const _geocodeUrl = 'https://geocoding-api.open-meteo.com/v1/search';

  static const Map<String, Map<String, double>> _cities = {
    '北京': {'lat': 39.9, 'lon': 116.4},
    '上海': {'lat': 31.2, 'lon': 121.5},
    '广州': {'lat': 23.1, 'lon': 113.3},
    '深圳': {'lat': 22.5, 'lon': 114.1},
    '杭州': {'lat': 30.3, 'lon': 120.2},
    '成都': {'lat': 30.6, 'lon': 104.1},
    '武汉': {'lat': 30.6, 'lon': 114.3},
    '南京': {'lat': 32.1, 'lon': 118.8},
    '重庆': {'lat': 29.6, 'lon': 106.5},
    '西安': {'lat': 34.3, 'lon': 108.9},
  };

  /// WMO 天气代码 → 中文描述
  static String _wmoToCondition(int code) {
    if (code == 0) return '晴';
    if (code <= 3) return '多云';
    if (code <= 20) return '雾';
    if (code <= 30) return '雷阵雨';
    if (code <= 50) return '雨';
    if (code <= 60) return '小雨';
    if (code <= 70) return '中雨';
    if (code <= 80) return '大雨';
    if (code <= 86) return '雪';
    return '暴雨';
  }

  /// 根据城市名获取天气
  static Future<WeatherInfo> fetchWeather(String city) async {
    final coords = _cities[city];
    if (coords != null) {
      return _fetch(coords['lat']!, coords['lon']!, city);
    }
    // 地理编码查询
    try {
      final resp = await http.get(
        Uri.parse('$_geocodeUrl?name=$city&count=1&language=zh'),
      );
      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body);
        final results = json['results'] as List?;
        if (results != null && results.isNotEmpty) {
          final loc = results[0];
          return _fetch(
            (loc['latitude'] as num).toDouble(),
            (loc['longitude'] as num).toDouble(),
            loc['name'] ?? city,
          );
        }
      }
    } catch (_) {}
    return _fetch(39.9, 116.4, city);
  }

  static Future<WeatherInfo> _fetch(double lat, double lon, String city) async {
    try {
      final resp = await http.get(Uri.parse(
        '$_baseUrl?latitude=$lat&longitude=$lon&current_weather=true&timezone=auto',
      )).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body);
        final current = json['current_weather'];
        if (current != null) {
          final temp = (current['temperature'] as num).toDouble();
          final code = current['weathercode'] as int? ?? 0;
          return WeatherInfo(temperature: temp, weatherCode: code, condition: _wmoToCondition(code), city: city);
        }
      }
    } catch (_) {}
    return const WeatherInfo(temperature: 20, weatherCode: 0, condition: '未知', city: '未知');
  }
}
