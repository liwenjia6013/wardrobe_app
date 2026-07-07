import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/app_settings.dart';
import '../../../models/clothing.dart';
import '../../../utils/json_extractor.dart';
import '../models/weather_info.dart';
import '../models/outfit_recommendation.dart';

/// LLM 穿搭推荐 Agent
///
/// 大模型通过 tool calling 发现衣物和天气信息，自主组合推荐方案。
/// 工具：search_clothes / get_weather，本地执行，无外部依赖。
class LlmOutfitService {
  /// LLM 原始回复（无有效搭配时展示给用户）
  static String? lastFeedback;
  /// 工具定义（OpenAI 兼容格式）
  static List<Map<String, dynamic>> get _toolDefs => [
        {
          'type': 'function',
          'function': {
            'name': 'search_clothes',
            'description': '按条件搜索衣柜中的衣物，支持按品类、颜色、季节、风格过滤',
            'parameters': {
              'type': 'object',
              'properties': {
                'category': {
                  'type': 'string',
                  'enum': ['上衣', '下装', '外套', '连衣裙', '鞋', '包', '配饰'],
                  'description': '衣物品类',
                },
                'color': {'type': 'string', 'description': '颜色，如白色、黑色'},
                'season': {
                  'type': 'string',
                  'enum': ['春', '夏', '秋', '冬'],
                  'description': '适合季节',
                },
                'style': {
                  'type': 'string',
                  'enum': [
                    '日常', '通勤', '正式', '休闲', '运动', '约会', '旅行', '居家'
                  ],
                  'description': '风格标签',
                },
                'max': {
                  'type': 'integer',
                  'description': '最多返回数量，默认10',
                },
              },
            },
          },
        },
        {
          'type': 'function',
          'function': {
            'name': 'get_weather',
            'description': '获取指定城市当前天气，包括温度和天气状况',
            'parameters': {
              'type': 'object',
              'properties': {
                'city': {
                  'type': 'string',
                  'description': '城市名称，如北京、上海',
                },
              },
              'required': ['city'],
            },
          },
        },
      ];

  /// 执行 search_clothes 工具
  static String _searchClothes(Map args, List<ClothingItem> wardrobe) {
    final category = args['category'] as String?;
    final color = args['color'] as String?;
    final season = args['season'] as String?;
    final style = args['style'] as String?;
    final max = (args['max'] as num?)?.toInt() ?? 10;

    var results = wardrobe;
    if (category != null) results = results.where((c) => c.category == category).toList();
    if (color != null) results = results.where((c) => c.color == color).toList();
    if (season != null) {
      results = results.where((c) =>
          c.seasons.map((s) => s.toLowerCase()).contains(season.toLowerCase())).toList();
    }
    if (style != null) {
      results = results.where((c) =>
          c.tags.any((t) => t.contains(style))).toList();
    }

    results = results.take(max).toList();
    if (results.isEmpty) return '没有找到匹配的衣物';

    final buf = StringBuffer();
    buf.writeln('找到 ${results.length} 件衣物：');
    for (int i = 0; i < results.length; i++) {
      final c = results[i];
      final tags = c.tags.isNotEmpty ? '，标签：${c.tags.join("、")}' : '';
      final mat = c.material != null ? '，材质：${c.material}' : '';
      // ponytail: use item name + index as stable identifier
      buf.writeln('  #${c.id} ${c.name}（${c.category}，${c.color}$mat$tags）');
    }
    return buf.toString();
  }

  /// 执行 get_weather 工具
  static String _getWeather(Map args, WeatherInfo weather) {
    return '${weather.city}当前天气：${weather.temperature.toStringAsFixed(0)}°C，${weather.condition}（${weather.tempRange}）';
  }

  /// 运行 Agent：多轮 tool calling → 最终推荐
  static Future<List<OutfitRecommendation>> recommend({
    required List<ClothingItem> wardrobe,
    required WeatherInfo weather,
    required String style,
  }) async {
    lastFeedback = null;
    final apiKey = await AppSettings.aiApiKey;
    if (apiKey.isEmpty) return [];
    final baseUrl = await AppSettings.aiBaseUrl;
    final model = await AppSettings.aiModel;

    // ponytail: wardrobe & weather preloaded, tools execute against in-memory data
    final systemPrompt = _buildSystemPrompt(weather, style);
    var messages = <Map<String, dynamic>>[
      {'role': 'system', 'content': systemPrompt},
      {'role': 'user', 'content': '请为我推荐穿搭方案。你可以使用 search_clothes 工具查找合适的衣物，使用 get_weather 了解当前天气。'},
    ];

    // Agent loop: max 3 rounds, 15s per call
    for (int round = 0; round < 3; round++) {
      final resp = await _callLlm(messages, apiKey, baseUrl, model);
      if (resp == null) {
        if (lastFeedback == null) lastFeedback = 'AI 服务暂时不可用，请检查网络和 API Key 配置。';
        return [];
      }

      final msg = resp['message'] as Map<String, dynamic>;
      final content = msg['content'] as String?;

      // 检查是否有 tool calls
      final toolCalls = msg['tool_calls'] as List?;
      if (toolCalls == null || toolCalls.isEmpty) {
        // ponytail: round 0 + no tool_calls → model doesn't do FC → inline items
        if (round == 0 && wardrobe.isNotEmpty && content != null && content.length > 20) {
          lastFeedback = null;
          final sb = StringBuffer(_buildSystemPrompt(weather, style));
          sb.writeln('\n可用衣物：');
          for (final c in wardrobe) {
            final tags = c.tags.isNotEmpty ? '，标签：${c.tags.join("、")}' : '';
            final mat = c.material != null ? '，材质：${c.material}' : '';
            sb.writeln('  ${c.id}. ${c.name}（${c.category}，${c.color}$mat$tags）');
          }
          messages = [
            {'role': 'system', 'content': sb.toString()},
            {'role': 'user', 'content': '请基于以上衣物信息推荐穿搭方案，直接输出 JSON 数组。'},
          ];
          continue;
        }
        // 无 tool calls → 最终回答，解析 JSON
        if (content != null && content.trim().isNotEmpty) {
          final parsed = _parseResponse(content, wardrobe);
          if (parsed.isEmpty && content.length > 20) {
            lastFeedback = content;  // ponytail: save raw LLM advice
          }
          return parsed;
        }
        return [];
      }

      // 执行 tools
      for (final tc in toolCalls) {
        final tcMap = tc as Map<String, dynamic>;
        final fn = tcMap['function'] as Map<String, dynamic>;
        final name = fn['name'] as String;
        final args = jsonDecode(fn['arguments'] as String) as Map<String, dynamic>;

        String result;
        switch (name) {
          case 'search_clothes':
            result = _searchClothes(args, wardrobe);
            break;
          case 'get_weather':
            result = _getWeather(args, weather);
            break;
          default:
            result = '未知工具：$name';
        }

        messages.add({
          'role': 'assistant',
          'content': null,
          'tool_calls': [tc],
        });
        messages.add({
          'role': 'tool',
          'tool_call_id': tcMap['id'],
          'content': result,
        });
      }
    }

    // 最后一轮，强制要求最终答案
    messages.add({'role': 'user', 'content': '请基于以上信息，直接以 JSON 数组格式输出穿搭推荐方案。'});
    final resp = await _callLlm(messages, apiKey, baseUrl, model);
    if (resp == null) return [];
    final content = (resp['message'] as Map)['content'] as String?;
    if (content == null || content.trim().isEmpty) return [];
    return _parseResponse(content, wardrobe);
  }

  /// Agent 系统提示
  static String _buildSystemPrompt(WeatherInfo weather, String style) {
    final s = style.isEmpty ? '不限' : style;
    return '你是一个专业的穿搭顾问。你的任务是推荐穿搭方案。\n'
        '\n'
        '你可以使用以下工具：\n'
        '1. search_clothes — 按条件搜索衣柜中的衣物，支持按品类（上衣/下装/外套等）、颜色、季节、风格过滤\n'
        '2. get_weather — 获取当前天气信息\n'
        '\n'
        '流程：\n'
        '1. 先用 get_weather 确认当前天气\n'
        '2. 用 search_clothes 搜索合适的衣物（如上衣、下装、外套、鞋、配饰）\n'
        '3. 组合穿搭方案，输出 JSON\n'
        '\n'
        '风格偏好：$s\n'
        '\n'
        '输出格式要求（最终答案）：\n'
        '[\n'
        '  {\n'
        '    "name": "穿搭名称",\n'
        '    "items": [32, 33],\n'
        '    "reason": "搭配理由",\n'
        '    "score": 评分1-10,\n'
        '    "style": "风格标签"\n'
        '  }\n'
        ']\n'
        '\n'
        'items 为纯数字 ID 数组，不要加 #。每套必须包含上衣(上衣/外套/连衣裙)+下装。最多6套。\n'
        '考虑颜色搭配、材质协调、季节适配、风格统一。';
  }
  /// 调用 LLM API（支持 tools）
  static Future<Map<String, dynamic>?> _callLlm(
    List<Map<String, dynamic>> messages,
    String apiKey,
    String baseUrl,
    String model,
  ) async {
    final url = '${baseUrl.endsWith('/') ? baseUrl : '$baseUrl/'}chat/completions';
    try {
      final body = <String, dynamic>{
        'model': model,
        'messages': messages,
        'temperature': 0.3,
        'max_tokens': 2048,
      };
      // ponytail: always expose tools so model can call more in subsequent rounds
      body['tools'] = _toolDefs;
      body['tool_choice'] = 'auto';

      final resp = await http
          .post(Uri.parse(url),
              headers: {
                'Authorization': 'Bearer $apiKey',
                'Content-Type': 'application/json',
              },
              body: jsonEncode(body))
          .timeout(const Duration(seconds: 15));

      if (resp.statusCode != 200) return null;

      final json = jsonDecode(resp.body) as Map<String, dynamic>;
      final choices = json['choices'] as List?;
      if (choices == null || choices.isEmpty) return null;

      return choices[0] as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  /// 解析 LLM 最终回复为推荐列表
  static List<OutfitRecommendation> _parseResponse(
      String raw, List<ClothingItem> wardrobe) {
    final jsonStr = JsonExtractor.extract(raw);
    if (jsonStr == null) return [];

    try {
      final decoded = jsonDecode(jsonStr);
      final list = decoded is List ? decoded : [decoded];
      // ponytail: build id→item map for O(1) lookup
      final itemMap = {for (final item in wardrobe) item.id: item};

      return list.map((entry) {
        final map = entry as Map<String, dynamic>;
        final ids = (map['items'] as List?)?.map((e) {
        // ponytail: handle both numeric 34 and string "#34" / "34"
        if (e is num) return e.toInt();
        final s = e.toString().replaceAll('#', '').trim();
        return int.tryParse(s) ?? -1;
      }).where((id) => id > 0).toList() ?? [];
        final itemList = ids.map((id) => itemMap[id]).whereType<ClothingItem>().toList();

        return OutfitRecommendation(
          name: map['name'] as String? ?? '搭配推荐',
          description: '',
          items: itemList,
          style: map['style'] as String? ?? '日常',
          reason: map['reason'] as String?,
          score: (map['score'] as num?)?.toDouble(),
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }
}
