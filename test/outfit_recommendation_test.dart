import 'package:flutter_test/flutter_test.dart';
import 'package:wardrobe_app/models/clothing.dart';
import 'package:wardrobe_app/features/outfit/models/weather_info.dart';
import 'package:wardrobe_app/features/outfit/models/outfit_recommendation.dart';
import 'package:wardrobe_app/features/outfit/services/outfit_recommender.dart';

void main() {
  final summerWeather = WeatherInfo(
    temperature: 28.0, weatherCode: 0,
    condition: '晴', city: '北京',
  );

  final winterWeather = WeatherInfo(
    temperature: 5.0, weatherCode: 2,
    condition: '多云', city: '北京',
  );

  final hotWeather = WeatherInfo(
    temperature: 35.0, weatherCode: 0,
    condition: '晴', city: '广州',
  );

  late List<ClothingItem> wardrobe;

  setUp(() {
    wardrobe = [
      // 上衣
      ClothingItem(id: 1, name: '白色棉T恤', category: '上衣', color: '白色',
        tags: ['日常', '休闲'], seasonMask: 7), // 春夏秋
      ClothingItem(id: 2, name: '蓝色衬衫', category: '上衣', color: '蓝色',
        tags: ['通勤', '正式'], seasonMask: 7),
      ClothingItem(id: 3, name: '黑色针织衫', category: '上衣', color: '黑色',
        tags: ['休闲', '日常'], seasonMask: 12), // 秋冬
      ClothingItem(id: 4, name: '灰色卫衣', category: '上衣', color: '灰色',
        tags: ['运动', '休闲'], seasonMask: 15), // 四季
      ClothingItem(id: 5, name: '白色雪纺衬衫', category: '上衣', color: '白色',
        tags: ['通勤', '正式', '日常'], seasonMask: 7),
      ClothingItem(id: 6, name: '粉色T恤', category: '上衣', color: '粉色',
        tags: ['约会', '日常'], seasonMask: 7),

      // 下装
      ClothingItem(id: 10, name: '蓝色牛仔裤', category: '下装', color: '蓝色',
        tags: ['日常', '休闲'], seasonMask: 15),
      ClothingItem(id: 11, name: '黑色西裤', category: '下装', color: '黑色',
        tags: ['通勤', '正式'], seasonMask: 15),
      ClothingItem(id: 12, name: '灰色运动裤', category: '下装', color: '灰色',
        tags: ['运动', '居家'], seasonMask: 15),
      ClothingItem(id: 13, name: '米色休闲裤', category: '下装', color: '米色',
        tags: ['通勤', '休闲', '日常'], seasonMask: 10),
      ClothingItem(id: 14, name: '牛仔短裤', category: '下装', color: '蓝色',
        tags: ['休闲', '日常'], seasonMask: 7),
      ClothingItem(id: 15, name: '黑色短裙', category: '下装', color: '黑色',
        tags: ['约会', '通勤'], seasonMask: 7),

      // 外套
      ClothingItem(id: 7, name: '黑色西装外套', category: '外套', color: '黑色',
        tags: ['正式', '通勤'], seasonMask: 10),
      ClothingItem(id: 8, name: '卡其风衣', category: '外套', color: '卡其',
        tags: ['通勤', '休闲'], seasonMask: 10),
      ClothingItem(id: 9, name: '牛仔外套', category: '外套', color: '牛仔',
        tags: ['休闲', '日常'], seasonMask: 7),

      // 鞋
      ClothingItem(id: 17, name: '白色运动鞋', category: '鞋', color: '白色',
        tags: ['日常', '运动', '通勤'], seasonMask: 15),
      ClothingItem(id: 18, name: '黑色皮鞋', category: '鞋', color: '黑色',
        tags: ['正式', '通勤'], seasonMask: 15),
      ClothingItem(id: 19, name: '棕色靴子', category: '鞋', color: '棕色',
        tags: ['休闲', '通勤'], seasonMask: 12),
    ];
  });

  test('夏季推荐：应生成穿搭方案', () {
    final recs = OutfitRecommender.recommend(OutfitRequest(
      weather: summerWeather, wardrobe: wardrobe, style: '不限',
    ));

    expect(recs, isNotEmpty, reason: '应生成至少1套推荐');
    // 每套推荐包含上衣+下装
    for (final rec in recs) {
      final cats = rec.items.map((c) => c.category).toSet();
      expect(cats.any((c) => ['上衣', '外套', '连衣裙'].contains(c)),
        isTrue, reason: '每套应含上装/外套/连衣裙');
      expect(cats.contains('下装'), isTrue, reason: '每套应含下装');
    }

    // 炎热(>30°C)不应出现秋冬款
    final recsHot = OutfitRecommender.recommend(OutfitRequest(
      weather: hotWeather, wardrobe: wardrobe, style: '不限',
    ));
    final winterInHot = recsHot.expand((r) => r.items).where((c) => c.id == 3);
    expect(winterInHot, isEmpty, reason: '炎热(35°C)不应推荐秋冬羽绒针织类');

    print('\n=== 夏季推荐 (28°C) === ${recs.length}套');
    for (final rec in recs) {
      print('  [${rec.name}] ${rec.description}');
      for (final item in rec.items) {
        print('    ${item.category}: ${item.name} (${item.color}) [${item.seasons.join(",")}]');
      }
      print('');
    }

    print('=== 炎热推荐 (35°C) === ${recsHot.length}套');
    for (final rec in recsHot) {
      print('  [${rec.name}] ${rec.description}');
      for (final item in rec.items) {
        print('    ${item.category}: ${item.name} (${item.color}) [${item.seasons.join(",")}]');
      }
      print('');
    }
  });

  test('冬季推荐：应推荐秋冬款，筛掉纯夏款', () {
    final recs = OutfitRecommender.recommend(OutfitRequest(
      weather: winterWeather, wardrobe: wardrobe, style: '不限',
    ));
    expect(recs, isNotEmpty, reason: '冬季应有推荐');

    // 冬季推荐中应包含秋冬衣物
    final hasWinterClothes = recs.expand((r) => r.items)
      .any((c) => ['秋', '冬'].any((s) => c.seasons.contains(s)));
    expect(hasWinterClothes, isTrue, reason: '冬季推荐应含秋冬季节性衣物');

    print('\n=== 冬季推荐 (5°C) === ${recs.length}套');
    for (final rec in recs) {
      print('  [${rec.name}] ${rec.description}');
      for (final item in rec.items) {
        print('    ${item.category}: ${item.name} (${item.color}) [${item.seasons.join(",")}]');
      }
      print('');
    }
  });

  test('风格筛选：通勤只推荐带通勤标签的衣物', () {
    final recs = OutfitRecommender.recommend(OutfitRequest(
      weather: summerWeather, wardrobe: wardrobe, style: '通勤',
    ));
    expect(recs, isNotEmpty, reason: '通勤风格应有推荐');

    for (final item in recs.expand((r) => r.items)) {
      expect(item.tags.any((t) => t.contains('通勤')), isTrue,
        reason: '通勤模式下衣物应有通勤标签: ${item.name}');
    }

    print('\n=== 通勤风格推荐 === ${recs.length}套');
    for (final rec in recs) {
      print('  [${rec.name}] ${rec.description}');
      for (final item in rec.items) {
        print('    ${item.category}: ${item.name} (${item.color}) tags: ${item.tags}');
      }
      print('');
    }
  });

  test('空衣柜返回空推荐', () {
    expect(OutfitRecommender.recommend(OutfitRequest(
      weather: summerWeather, wardrobe: [], style: '不限',
    )), isEmpty);
  });

  test('雨雪天推荐应包含防水配饰', () {
    final rainyWeather = WeatherInfo(
      temperature: 22.0, weatherCode: 50, condition: '雨', city: '北京',
    );
    // 加一件防水配饰
    wardrobe.add(ClothingItem(id: 20, name: '雨伞', category: '配饰',
      color: '蓝色', tags: ['日常', '防水', '通勤'], seasonMask: 15));
    // 加一件保暖配饰
    wardrobe.add(ClothingItem(id: 21, name: '羊毛围巾', category: '配饰',
      color: '灰色', tags: ['保暖', '日常', '休闲'], seasonMask: 12));

    final recs = OutfitRecommender.recommend(OutfitRequest(
      weather: rainyWeather, wardrobe: wardrobe, style: '不限',
    ));
    expect(recs, isNotEmpty, reason: '雨天应有推荐');

    // 雨天推荐应包含防水或保暖配饰
    final hasProtectiveGear = recs.expand((r) => r.items)
      .any((c) => c.tags.any((t) => t.contains('防水') || t.contains('保暖')));
    expect(hasProtectiveGear, isTrue, reason: '雨天推荐应含防水/保暖配饰');

    print('\n=== 雨天推荐 === ${recs.length}套');
    for (final rec in recs) {
      print('  [${rec.name}] ${rec.description}');
      for (final item in rec.items) {
        print('    ${item.category}: ${item.name} (${item.color}) tags: ${item.tags}');
      }
      print('');
    }
  });
}
