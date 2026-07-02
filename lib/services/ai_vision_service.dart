import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../utils/json_extractor.dart';
import '../utils/field_matcher.dart';

/// AI 分析结果
class ClothingAnalysisResult {
  final String name;
  final String category;
  final String color;
  final String? material;
  final String? brand;
  final List<String> seasons;
  final List<String> tags;

  ClothingAnalysisResult({
    required this.name,
    required this.category,
    required this.color,
    this.material,
    this.brand,
    this.seasons = const [],
    this.tags = const [],
  });
}

/// AI 视觉识别服务实现（服务层）
class AIVisionService {
  Future<ClothingAnalysisResult> analyzeImage({
    required String imagePath,
    required String apiKey,
    required String baseUrl,
    String model = 'gpt-4o',
  }) async {
    // 1) 读取图片
    final file = File(imagePath);
    if (!await file.exists()) {
      throw Exception('图片文件不存在: $imagePath');
    }
    final b64 = base64Encode(await file.readAsBytes());

    // 2) 构造请求
    final prompt = '''
你是一个专业的衣物识别助手。分析这张衣物照片，返回严格的 JSON 格式：

{
  "name": "简洁的中文名称，如「白色纯棉T恤」「深蓝牛仔裤」",
  "category": "分类：上衣、下装、外套、连衣裙、鞋、包、配饰、其他",
  "color": "主要颜色：白色、黑色、灰色、红色、蓝色、绿色、黄色、粉色、紫色、棕色、米色、卡其、牛仔、印花、其他",
  "material": "材质：棉、麻、羊毛、丝绸、聚酯纤维、尼龙、皮革、牛仔、混纺、其他（不确定则 null）",
  "brand": "品牌（可见则填，否则 null）",
  "seasons": ["适合季节：春、夏、秋、冬，可多个"],
  "tags": ["风格标签：日常、通勤、正式、休闲、运动、约会、旅行、居家，可多个"]
}

只返回 JSON，不要任何其他文字。
''';

    final url = '${baseUrl.endsWith('/') ? baseUrl : '$baseUrl/'}chat/completions';
    final body = jsonEncode({
      'model': model,
      'messages': [
        {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': prompt},
            {
              'type': 'image_url',
              'image_url': {'url': 'data:image/jpeg;base64,$b64', 'detail': 'high'},
            },
          ],
        },
      ],
      'max_tokens': 1024,
      'temperature': 0.1,
    });

    // 3) 发送请求
    final resp = await http
        .post(Uri.parse(url), headers: {
          'Authorization': 'Bearer $apiKey',
          'Content-Type': 'application/json',
        }, body: body)
        .timeout(const Duration(seconds: 60));

    if (resp.statusCode != 200) {
      throw Exception('API 请求失败 (${resp.statusCode}): ${resp.body}');
    }

    // 4) 解析响应
    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    final choices = json['choices'] as List?;
    if (choices == null || choices.isEmpty) throw Exception('API 返回为空');

    final msg = choices[0]['message'] as Map<String, dynamic>?;
    // 处理 reasoning_content（DeepSeek 等模型）
    String? raw = msg?['content'] as String?;
    final reasoning = msg?['reasoning_content'] as String?;
    if ((raw == null || raw.trim().isEmpty) && reasoning != null) {
      raw = reasoning;
    }
    if (raw == null || raw.trim().isEmpty) throw Exception('API 返回内容为空');

    // 5) 提取 JSON
    final jsonStr = JsonExtractor.extract(raw);
    if (jsonStr == null) {
      throw Exception('无法从模型回复中提取 JSON: ${raw.length > 200 ? '${raw.substring(0, 200)}...' : raw}');
    }

    final data = jsonDecode(jsonStr) as Map<String, dynamic>;

    // 6) 映射到结果
    return ClothingAnalysisResult(
      name: data['name'] as String? ?? '',
      category: FieldMatcher.matchCategory(data['category'] as String? ?? ''),
      color: FieldMatcher.matchColor(data['color'] as String? ?? ''),
      material: data['material'] as String?,
      brand: data['brand'] as String?,
      seasons: (data['seasons'] as List?)?.cast<String>() ?? [],
      tags: FieldMatcher.filterTags((data['tags'] as List?)?.cast<String>() ?? []),
    );
  }
}
