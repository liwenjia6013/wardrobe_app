import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences 封装（基础服务层）
class AppSettings {
  static const _keyApiKey = 'ai_api_key';
  static const _keyBaseUrl = 'ai_base_url';
  static const _keyModel = 'ai_model';
  static const _keyCity = 'city';
  static const _keyStyle = 'style';
  static final _savedNotifier = ValueNotifier(0);
  static ValueNotifier<int> get savedNotifier => _savedNotifier;
  static final cityNotifier = ValueNotifier(0);

  // ---- AI 设置 ----

  static Future<String> get aiApiKey async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyApiKey) ?? '';
  }

  static Future<String> get aiBaseUrl async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyBaseUrl) ?? 'https://api.minimaxi.com/v1';
  }

  static Future<String> get aiModel async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyModel) ?? 'MiniMax-M3';
  }

  static Future<bool> get hasAiConfig async =>
      (await aiApiKey).isNotEmpty;

  static Future<void> setAiConfig({
    required String apiKey,
    required String baseUrl,
    required String model,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyApiKey, apiKey);
    await prefs.setString(_keyBaseUrl, baseUrl);
    await prefs.setString(_keyModel, model);
  }

  static Future<Map<String, String>> get aiConfigSummary async {
    final prefs = await SharedPreferences.getInstance();
    final hasKey = prefs.containsKey(_keyApiKey);
    return {
      'status': hasKey ? '已配置' : '未配置',
      'baseUrl': prefs.getString(_keyBaseUrl) ?? '未配置',
      'model': prefs.getString(_keyModel) ?? '未配置',
    };
  }

  // ---- 城市设置 ----

  static Future<String> getCity() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyCity) ?? '北京';
  }

  static Future<void> setCity(String city) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyCity, city);
    cityNotifier.value++;
  }

  // ---- 穿搭风格设置 ----

  static Future<String> getStyle() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyStyle) ?? '不限';
  }

  static Future<void> setStyle(String style) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyStyle, style);
  }

  // ---- 用户照片 ----

  static Future<String?> getUserPhoto() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('user_photo');
  }

  static Future<void> setUserPhoto(String path) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_photo', path);
  }

  // ---- 收藏穿搭 ----

  static const _keySaved = 'saved_outfits';

  static Future<List<Map<String, dynamic>>> getSavedOutfits() async {
    final raw = (await SharedPreferences.getInstance()).getString(_keySaved);
    if (raw == null || raw.isEmpty) return [];
    return (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
  }

  static Future<void> addSavedOutfit(Map<String, dynamic> data) async {
    final list = await getSavedOutfits();
    // ponytail: dedup by item IDs
    final ids = ((data['items'] as List?) ?? [])
        .map((m) => (m as Map<String, dynamic>)['id'] as int?).whereType<int>().toList()..sort();
    for (final entry in list) {
      final eids = ((entry['items'] as List?) ?? [])
          .map((m) => (m as Map<String, dynamic>)['id'] as int?).whereType<int>().toList()..sort();
      if (_listsEqual(ids, eids)) return;
    }
    list.insert(0, data);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keySaved, jsonEncode(list));
    _savedNotifier.value++;
  }

  static Future<void> removeSavedOutfit(int index) async {
    final list = await getSavedOutfits();
    if (index < list.length) list.removeAt(index);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keySaved, jsonEncode(list));
    _savedNotifier.value++;
  }

  /// 根据 item ID 列表查找已收藏的索引，-1 表示未收藏
  static Future<int> indexOfSaved(List<int> itemIds) async {
    final list = await getSavedOutfits();
    final sorted = List<int>.from(itemIds)..sort();
    for (int i = 0; i < list.length; i++) {
      final savedIds = ((list[i]['items'] as List?) ?? [])
          .map((m) => (m as Map<String, dynamic>)['id'] as int?).whereType<int>().toList()..sort();
      if (_listsEqual(sorted, savedIds)) return i;
    }
    return -1;
  }

  static bool _listsEqual(List<int> a, List<int> b) =>
      a.length == b.length && a.asMap().entries.every((e) => e.value == b[e.key]);
}
