import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import '../../../core/app_settings.dart';
import '../../../models/clothing.dart';
import '../models/outfit_recommendation.dart';
import 'outfit_detail_sheet.dart';
import 'custom_outfit_screen.dart';

/// 收藏搭配列表页
class SavedOutfitsScreen extends StatefulWidget {
  const SavedOutfitsScreen({super.key});
  @override
  State<SavedOutfitsScreen> createState() => _SavedOutfitsScreenState();
}

class _SavedOutfitsScreenState extends State<SavedOutfitsScreen> {
  List<Map<String, dynamic>> _outfits = [];
  bool _loading = true;
  bool _grid = true;

  @override
  void initState() { super.initState(); _load(); AppSettings.savedNotifier.addListener(_load); }

  @override
  void dispose() { AppSettings.savedNotifier.removeListener(_load); super.dispose(); }

  Future<void> _load() async {
    final list = await AppSettings.getSavedOutfits();
    if (mounted) setState(() { _outfits = list; _loading = false; });
  }

  Future<void> _delete(int index) async {
    await AppSettings.removeSavedOutfit(index);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('收藏搭配'),
        actions: [
          IconButton(
            icon: Icon(_grid ? Icons.view_list : Icons.grid_view),
            onPressed: () => setState(() => _grid = !_grid),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: '自定义搭配',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CustomOutfitScreen())).then((_) => _load()),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _outfits.isEmpty
              ? const Center(child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.favorite_border, size: 64, color: Colors.grey),
                    SizedBox(height: 12),
                    Text('还没有收藏的搭配', style: TextStyle(color: Colors.grey)),
                  ],
                ))
              : _grid
                  ? MasonryGridView.count(
                      crossAxisCount: 2,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      padding: const EdgeInsets.all(8),
                      itemCount: _outfits.length,
                      itemBuilder: (_, i) => _buildCard(context, i),
                    )
                  : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _outfits.length,
                  itemBuilder: (_, i) => _buildCard(context, i),
                ),
    );
  }

  Widget _buildCard(BuildContext context, int index) {
    final data = _outfits[index];
    final items = (data['items'] as List).map((m) =>
        ClothingItem.fromMap(m as Map<String, dynamic>)).toList();
    final desc = data['description'] as String? ?? '';
    final style = data['style'] as String? ?? '';

    return Card(
      margin: EdgeInsets.only(bottom: _grid ? 0 : 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => OutfitDetailPage.push(context, _buildRec(data, items)),
        child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.checkroom, size: 18),
            const SizedBox(width: 6),
            Expanded(child: Text(data['name'] as String? ?? '',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16), overflow: TextOverflow.ellipsis)),
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
              onPressed: () async {
                final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
                  title: const Text('取消收藏'),
                  content: const Text('确定删除这个收藏搭配？'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
                    TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('删除', style: TextStyle(color: Colors.red))),
                  ],
                ));
                if (ok == true) _delete(index);
              },
            ),
          ]),
          if (style.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Chip(label: Text(style, style: const TextStyle(fontSize: 12)), materialTapTargetSize: MaterialTapTargetSize.shrinkWrap, visualDensity: VisualDensity.compact),
            ),
          Text(desc, style: TextStyle(color: Colors.grey[600], fontSize: 13)),
          const Divider(),
          ...items.map((item) => Padding(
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
                      child: Image.file(File(item.imagePath!), fit: BoxFit.cover))
                  : const Icon(Icons.checkroom, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.name, style: const TextStyle(fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis),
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

  OutfitRecommendation _buildRec(Map<String, dynamic> data, List<ClothingItem> items) {
    return OutfitRecommendation(
      name: data['name'] as String? ?? '',
      description: data['description'] as String? ?? '',
      items: items,
      style: data['style'] as String? ?? '',
    );
  }
}