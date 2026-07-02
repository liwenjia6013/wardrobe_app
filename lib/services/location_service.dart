import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';

/// 定位服务
///
/// 获取用户当前位置并解析为城市名
class LocationService {
  /// 常用城市列表（供下拉选择）
  static const List<String> cities = [
    '自动定位', '北京', '上海', '广州', '深圳', '杭州', '成都',
    '武汉', '南京', '重庆', '西安', '长沙', '郑州', '苏州',
    '天津', '合肥', '宁波', '青岛', '厦门', '大连',
  ];

  /// 获取当前城市名（返回 null 表示定位失败）
  static Future<String?> detectCity() async {
    try {
      // 检查定位权限
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return null;
      }
      if (permission == LocationPermission.deniedForever) return null;

      // 获取位置
      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.low,
        timeLimit: const Duration(seconds: 8),
      );

      // 逆地理编码：用经纬度查城市名
      return await _reverseGeocode(pos.latitude, pos.longitude);
    } catch (_) {
      return null;
    }
  }

  /// 用 Open-Meteo 地理编码 API 反向解析城市名
  static Future<String?> _reverseGeocode(double lat, double lon) async {
    try {
      final resp = await http.get(
        Uri.parse('https://geocoding-api.open-meteo.com/v1/search?name=' +
            '${lat.toStringAsFixed(1)},${lon.toStringAsFixed(1)}&count=1&language=zh'),
      );
      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body);
        // 先找离坐标最近的已知城市
        String? nearest;
        double minDist = double.infinity;
        for (final city in cities) {
          if (city == '自动定位' || city == '定位失败') continue;
          final c = await _getCityCoords(city);
          if (c != null) {
            final d = (lat - c['lat']!) * (lat - c['lat']!) +
                      (lon - c['lon']!) * (lon - c['lon']!);
            if (d < minDist) {
              minDist = d;
              nearest = city;
            }
          }
        }
        if (nearest != null && minDist < 5) return nearest;

        // 从 API 返回结果获取
        final results = json['results'] as List?;
        if (results != null && results.isNotEmpty) {
          return results[0]['name'] ?? results[0]['country'];
        }
      }
    } catch (_) {}
    return null;
  }

  static Map<String, double>? _getCityCoords(String city) {
    const Map<String, Map<String, double>> coords = {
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
      '苏州': {'lat': 31.3, 'lon': 120.6},
      '天津': {'lat': 39.1, 'lon': 117.2},
      '长沙': {'lat': 28.2, 'lon': 113.0},
      '郑州': {'lat': 34.7, 'lon': 113.6},
      '合肥': {'lat': 31.8, 'lon': 117.3},
      '宁波': {'lat': 29.9, 'lon': 121.5},
      '青岛': {'lat': 36.1, 'lon': 120.4},
      '厦门': {'lat': 24.5, 'lon': 118.1},
      '大连': {'lat': 38.9, 'lon': 121.6},
    };
    return coords[city];
  }
}
