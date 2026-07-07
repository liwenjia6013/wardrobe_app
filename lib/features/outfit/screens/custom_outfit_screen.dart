import 'package:flutter/material.dart';
import '../../../core/app_settings.dart';
import '../../../models/clothing.dart';
import '../../../services/clothing_repository.dart';
import '../models/outfit_recommendation.dart';

/// 自定义搭配页面
class CustomOutfitScreen extends StatefulWidget {
  const CustomOutfitScreen({super.key});
  @override
  State<CustomOutfitScreen> createState() => _CustomOutfitScreenState();
}

class _CustomOutfitScreenState extends State<CustomOutfitScreen> {
  final _nameCtrl = TextEditingController();
  final _repo = ClothingRepository();
  String _style = '日常';
  Map<String, List<ClothingItem>> _grouped = {};
  Map<String, ClothingItem?> _selected = {};
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() { super.initState(); _loadItems(); }

  Future<void> _loadItems() async {
    final all = await _repo.getAll();
    final cats = ['上衣', '下装', '外套', '连衣裙', '鞋', '配饰'];
    final g = <String, List<ClothingItem>>{};
    for (final c in cats) g[c] = all.where((i) => i.category == c).toList();
    if (mounted) setState(() { _grouped = g; _loading = false; });
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) { _snack('请输入搭配名称'); return; }
    final picked = _selected.values.whereType<ClothingItem>().toList();
    if (picked.isEmpty) { _snack('请至少选择一件衣物'); return; }
    setState(() => _saving = true);
    await AppSettings.addSavedOutfit({
      'name': name,
      'description': '自定义搭配',
      'style': _style,
      'savedAt': DateTime.now().toIso8601String(),
      'items': picked.map((i) => i.toMap()).toList(),
    });
    if (mounted) { _snack('已保存'); Navigator.pop(context); }
  }

  void _snack(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  void dispose() { _nameCtrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('自定义搭配')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(labelText: '搭配名称', hintText: '例: 周末出游穿搭'),
              ),
              const SizedBox(height: 16),
              ..._grouped.entries.where((e) => e.value.isNotEmpty).map((entry) {
                final cat = entry.key;
                final items = entry.value;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DropdownButtonFormField<ClothingItem?>(
                    value: _selected[cat],
                    decoration: InputDecoration(labelText: cat),
                    items: [const DropdownMenuItem(value: null, child: Text('— 不选 —')),
                      ...items.map((i) => DropdownMenuItem(value: i, child: Text(i.name))),
                    ],
                    onChanged: (v) => setState(() => _selected[cat] = v),
                  ),
                );
              }),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _style,
                decoration: const InputDecoration(labelText: '风格'),
                items: OutfitRecommendation.styleOptions
                    .where((s) => s != '不限')
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => setState(() => _style = v!),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('保存搭配'),
                ),
              ),
            ]),
    );
  }
}
