import 'dart:convert';

/// JSON 提取工具类（工具层）
class JsonExtractor {
  /// 从包含思考/推理文本的响应中提取 JSON 字符串
  /// 处理场景：纯 JSON、markdown 代码块、思考文本+JSON
  static String? extract(String text) {
    text = text.trim();

    // 1) 直接解析
    if (_isJson(text)) return text;

    // 2) 去 markdown fence
    var cleaned = text
        .replaceAll(RegExp(r'^```(?:json)?\s*[\r\n]?', multiLine: true), '')
        .replaceAll(RegExp(r'[\r\n]?\s*```$', multiLine: true), '')
        .trim();
    if (_isJson(cleaned)) return cleaned;

    // ponytail: extract JSON array before single-object braces
    final arrStart = cleaned.indexOf('[');
    final arrEnd = cleaned.lastIndexOf(']');
    if (arrStart >= 0 && arrEnd > arrStart) {
      final arr = cleaned.substring(arrStart, arrEnd + 1);
      if (_isJson(arr)) return arr;
    }
    final braceResult = _extractBraces(cleaned);
    if (braceResult != null) return braceResult;

    // 4) 用原始文本再试一次
    return _extractBraces(text);
  }

  static bool _isJson(String s) {
    try {
      jsonDecode(s);
      return true;
    } catch (_) {
      return false;
    }
  }

  static String? _extractBraces(String text) {
    final start = text.indexOf('{');
    final end = text.lastIndexOf('}');
    if (start < 0 || end <= start) return null;
    final candidate = text.substring(start, end + 1);
    if (_isJson(candidate)) return candidate;
    return null;
  }
}
