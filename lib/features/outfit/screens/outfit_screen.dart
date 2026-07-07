import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import '../../../core/app_settings.dart';
import '../../../models/clothing.dart';
import '../../../services/clothing_repository.dart';
import '../services/weather_service.dart';
import '../services/llm_outfit_service.dart';
import '../models/weather_info.dart';
import '../models/outfit_recommendation.dart';
import 'outfit_detail_sheet.dart';

class OutfitScreen extends StatefulWidget {
  const OutfitScreen({super.key});
  @override
  State<OutfitScreen> createState() => _OutfitScreenState();
}

class _OutfitScreenState extends State<OutfitScreen> {
  final _repo = ClothingRepository();
  OutfitResult? _result;
  bool _loading = false;
  bool _loadingRecs = false;
  String? _error;
  Set<String> _savedKeys = {};
  bool _grid = true;

  @override
  void initState() {
    super.initState();
    AppSettings.cityNotifier.addListener(_load);
    _load();
  }

  @override
  void dispose() { AppSettings.cityNotifier.removeListener(_load); super.dispose(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      // ponytail: render weather+style immediately, cards load async
      final city = await AppSettings.getCity();
      if (city.isEmpty) {
        setState(() { _loading = false; _error = '请先在「我的」页面设置城市'; });
        return;
      }
      final weather = await WeatherService.fetchWeather(city);
      final style = await AppSettings.getStyle();
      setState(() { _result = OutfitResult(weather: weather, style: style, recommendations: []); _loading = false; _loadingRecs = true; });

      // background fetch LLM recs
      final wardrobe = await _repo.getAll();
      List<OutfitRecommendation> recs;
      try {
        recs = await LlmOutfitService.recommend(wardrobe: wardrobe, weather: weather, style: style);
      } catch (_) {
        recs = [];
      }
      if (!mounted) return;
      _savedKeys = await _loadSavedKeys();
      setState(() {
        _result = OutfitResult(
          weather: weather, style: style, recommendations: recs.take(6).toList(),
          missingHint: _detectMissing(wardrobe, weather.temperature),
          llmFeedback: LlmOutfitService.lastFeedback,
        );
        _loadingRecs = false;
        _error = null;
      });
    } catch (e) {
      setState(() { _loading = false; _error = '$e'; });
    }
  }

  List<String> _detectMissing(List<ClothingItem> wardrobe, double temp) {
    const essentials = {'上衣', '下装'};
    final missing = <String>[];
    for (final cat in essentials) {
      final ok = wardrobe.any((i) => i.category == cat && _seasonMatch(i, temp));
      if (!ok) missing.add(cat);
    }
    if (temp < 15) {
      final hasOuter = wardrobe.any((i) => i.category == '外套' && _seasonMatch(i, temp));
      if (!hasOuter) missing.add('外套');
    }
    return missing;
  }

  bool _seasonMatch(ClothingItem item, double temp) {
    final seasons = item.seasons.map((s) => s.toLowerCase()).toSet();
    if (seasons.isEmpty) return true;
    if (temp > 30) return seasons.contains('夏');
    if (temp > 20) return seasons.any((s) => {'春', '夏', '秋'}.contains(s));
    if (temp > 10) return seasons.any((s) => {'春', '秋'}.contains(s));
    return seasons.any((s) => {'冬', '秋'}.contains(s));
  }

  Future<Set<String>> _loadSavedKeys() async {
    final saved = await AppSettings.getSavedOutfits();
    return saved.map((data) {
      final ids = ((data['items'] as List?) ?? [])
          .map((m) => (m as Map<String, dynamic>)['id'] as int?).whereType<int>().toList()..sort();
      return ids.join(',');
    }).toSet();
  }

  Future<void> _reloadSavedKeys() async {
    final keys = await _loadSavedKeys();
    if (mounted) setState(() => _savedKeys = keys);
  }

  Future<void> _toggleSaved(OutfitRecommendation rec, bool currentlySaved) async {
    final ids = rec.items.map((i) => i.id).whereType<int>().toList();
    if (currentlySaved) {
      final idx = await AppSettings.indexOfSaved(ids);
      if (idx >= 0) await AppSettings.removeSavedOutfit(idx);
    } else {
      await AppSettings.addSavedOutfit({
        'name': rec.name,
        'description': rec.description,
        'style': rec.style,
        'savedAt': DateTime.now().toIso8601String(),
        'items': rec.items.map((i) => i.toMap()).toList(),
      });
    }
    final keys = await _loadSavedKeys();
    setState(() => _savedKeys = keys);
  }

  Future<void> _switchStyle(String style) async {
    if (_result == null) return;
    setState(() { _result = OutfitResult(weather: _result!.weather, style: style, recommendations: []); _loading = false; _loadingRecs = true; });
    try {
      await AppSettings.setStyle(style);
      final wardrobe = await _repo.getAll();
      List<OutfitRecommendation> recs;
      try {
        recs = await LlmOutfitService.recommend(wardrobe: wardrobe, weather: _result!.weather, style: style);
      } catch (_) {
        recs = [];
      }
      if (!mounted) return;
      setState(() {
        _result = OutfitResult(weather: _result!.weather, style: style, recommendations: recs);
        _loading = false; _loadingRecs = false; _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        children: [
          if (_result != null) _buildWeatherHeader(),
          if (_result != null) _buildStyleChips(),
          if (_result != null && _result!.missingHint.isNotEmpty) _buildMissingHint(),
          if (_error != null) _buildError(),
          if (_loading)
            const Expanded(child: Center(child: CircularProgressIndicator())),
          if (_result != null && !_loading)
            Expanded(child: _loadingRecs
              ? const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(width: 40, height: 40, child: CircularProgressIndicator(strokeWidth: 3)),
                  SizedBox(height: 16),
                  Text('AI 正在搭配推荐方案...', style: TextStyle(fontSize: 14, color: Colors.grey)),
                ]))
              : _buildRecommendations()),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(children: [
        Icon(Icons.cloud_off, size: 48, color: Colors.grey[400]),
        const SizedBox(height: 12),
        Text(_error!, style: TextStyle(color: Colors.grey[600])),
      ]),
    );
  }

  Widget _buildMissingHint() {
    final hint = _result!.missingHint;
    if (hint.isEmpty) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Row(children: [
        Icon(Icons.info_outline, size: 16, color: Colors.orange.shade700),
        const SizedBox(width: 8),
        Expanded(child: Text('当前天气推荐添加：${hint.join('、')}',
            style: TextStyle(color: Colors.orange.shade800, fontSize: 13))),
      ]),
    );
  }

  Widget _buildWeatherHeader() {
    final w = _result!.weather;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [w.temperature > 20 ? Colors.orange : Colors.blue,
                   w.temperature > 20 ? Colors.amber : Colors.lightBlue],
        ),
      ),
      child: Row(children: [
        Icon(_weatherIcon(w), size: 48, color: Colors.white),
        const SizedBox(width: 16),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${w.temperature.toStringAsFixed(1)}°C',
            style: const TextStyle(fontSize: 32, color: Colors.white, fontWeight: FontWeight.bold)),
          Text('${w.city} · ${w.condition}', style: const TextStyle(fontSize: 14, color: Colors.white70)),
        ]),
        const Spacer(),
        TextButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh, color: Colors.white),
          label: const Text('刷新', style: TextStyle(color: Colors.white)),
        ),
        IconButton(
          icon: Icon(_grid ? Icons.view_list : Icons.grid_view, color: Colors.white),
          onPressed: () => setState(() => _grid = !_grid),
        ),
      ]),
    );
  }

  IconData _weatherIcon(WeatherInfo w) {
    if (w.weatherCode == 0) return Icons.wb_sunny;
    if (w.weatherCode <= 3) return Icons.cloud;
    if (w.weatherCode <= 50) return Icons.water_drop;
    return Icons.ac_unit;
  }

  Widget _buildStyleChips() {
    final cur = _result!.style;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(children: [
        Text('风格：', style: TextStyle(fontSize: 13, color: Colors.grey[700])),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () => _showStylePicker(cur),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(cur, style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.primary)),
              const SizedBox(width: 4),
              Icon(Icons.arrow_drop_down, size: 20, color: Colors.grey.shade600),
            ]),
          ),
        ),
      ]),
    );
  }

  void _showStylePicker(String cur) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final s in OutfitRecommendation.styleOptions)
            ListTile(
              title: Text(s, style: TextStyle(fontWeight: s == cur ? FontWeight.bold : FontWeight.normal)),
              trailing: s == cur ? Icon(Icons.check, size: 20, color: Theme.of(context).colorScheme.primary) : null,
              onTap: () { Navigator.pop(ctx); if (s != cur) _switchStyle(s); },
            ),
        ]),
      ),
    );
  }

  Widget _buildRecommendations() {
    final recs = _result!.recommendations;
    if (recs.isEmpty) {
      final feedback = _result!.llmFeedback;
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.checkroom, size: 64, color: Colors.grey),
            const SizedBox(height: 12),
            Text(feedback != null ? 'AI 给出的建议：' : '当前天气暂无合适穿搭推荐',
              style: TextStyle(fontSize: 16, color: Colors.grey[500])),
            if (feedback != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(feedback, style: TextStyle(fontSize: 13, color: Colors.blue.shade800, height: 1.5)),
              ),
            ],
          ]),
        ),
      );
    }
    return _grid ? _buildGrid(recs) : _buildList(recs);
  }

  Widget _buildGrid(List<OutfitRecommendation> recs) {
    return MasonryGridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      padding: const EdgeInsets.all(8),
      itemCount: recs.length,
      itemBuilder: (_, i) => _buildCard(recs[i], compact: true),
    );
  }

  Widget _buildList(List<OutfitRecommendation> recs) {
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: recs.length,
      itemBuilder: (_, i) => _buildCard(recs[i], compact: false),
    );
  }

  Widget _buildCard(OutfitRecommendation rec, {required bool compact}) {
    final recKey = rec.items.map((i) => i.id).whereType<int>().toList()..sort();
    final isSaved = _savedKeys.contains(recKey.join(','));
    return Card(
      margin: EdgeInsets.only(bottom: compact ? 0 : 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => OutfitDetailPage.push(context, rec).then((_) => _reloadSavedKeys()),
        child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.checkroom, size: 18),
            const SizedBox(width: 6),
            Expanded(child: Text(rec.name, style: TextStyle(fontWeight: FontWeight.bold, fontSize: compact ? 13 : 16), overflow: TextOverflow.ellipsis)),
            if (rec.score != null)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade100,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text('AI', style: TextStyle(fontSize: compact ? 8 : 9, color: Colors.blue.shade800, fontWeight: FontWeight.bold)),
                ),
              ),
            IconButton(
              icon: Icon(isSaved ? Icons.favorite : Icons.favorite_border, size: compact ? 16 : 20,
                  color: isSaved ? Colors.red : Colors.grey),
              onPressed: () => _toggleSaved(rec, isSaved),
              padding: EdgeInsets.zero, constraints: const BoxConstraints(),
            ),
          ]),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Chip(label: Text(rec.style, style: TextStyle(fontSize: compact ? 10 : 12)), materialTapTargetSize: MaterialTapTargetSize.shrinkWrap, visualDensity: VisualDensity.compact),
          ),
          if (!compact || true) ...[
            const SizedBox(height: 4),
            Text(rec.description, style: TextStyle(color: Colors.grey[600], fontSize: compact ? 11 : 13), maxLines: compact ? 1 : 2, overflow: TextOverflow.ellipsis),
          ],
          if (rec.score != null || rec.reason != null) ...[
            const SizedBox(height: 4),
            if (rec.score != null) Row(children: [
              ...List.generate(5, (i) => Icon(
                i < (rec.score! / 2).round() ? Icons.star : Icons.star_border,
                size: 14, color: Colors.amber,
              )),
              const SizedBox(width: 4),
              Text('${rec.score!.toStringAsFixed(0)}/10',
                style: TextStyle(fontSize: 11, color: Colors.grey[500])),
            ]),
            if (rec.reason != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(rec.reason!, style: TextStyle(
                  fontSize: compact ? 11 : 12, color: Colors.grey[600],
                  fontStyle: FontStyle.italic,
                ), maxLines: compact ? 2 : 3, overflow: TextOverflow.ellipsis),
              ),
          ],
          const Divider(),
          ...rec.items.take(compact ? 3 : rec.items.length).map((item) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Container(
                  width: 40, height: 40,
                  decoration: BoxDecoration(
                    color: ClothingItem.colorFromName(item.color),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: item.imagePath != null
                    ? ClipRRect(borderRadius: BorderRadius.circular(8),
                        child: Image.file(File(item.imagePath!), width: 40, height: 40, fit: BoxFit.cover,
                            cacheWidth: 80, cacheHeight: 80))
                    : const Icon(Icons.checkroom, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.name, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14), overflow: TextOverflow.ellipsis),
                  Text('${item.category} · ${item.color}',
                    style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                ])),
              ]),
            )),
        ]),
        ),
      ),
    );
  }
}
