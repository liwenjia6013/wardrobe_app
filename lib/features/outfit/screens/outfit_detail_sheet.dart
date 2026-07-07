import 'dart:io';
import 'package:flutter/material.dart';
import '../../../core/app_settings.dart';
import '../../../models/clothing.dart';
import '../models/outfit_recommendation.dart';
import '../../../screens/detail_screen.dart';

/// 穿搭推荐详情子页面
class OutfitDetailPage extends StatefulWidget {
  final OutfitRecommendation recommendation;
  const OutfitDetailPage({super.key, required this.recommendation});

  static Future<void> push(BuildContext context, OutfitRecommendation rec) {
    return Navigator.push(context,
      MaterialPageRoute(builder: (_) => OutfitDetailPage(recommendation: rec)));
  }

  @override
  State<OutfitDetailPage> createState() => _OutfitDetailPageState();
}

class _OutfitDetailPageState extends State<OutfitDetailPage> {
  bool _isSaved = false;

  @override
  void initState() {
    super.initState();
    _checkSaved();
  }

  Future<void> _checkSaved() async {
    final ids = widget.recommendation.items.map((i) => i.id).whereType<int>().toList();
    final idx = await AppSettings.indexOfSaved(ids);
    if (mounted) setState(() => _isSaved = idx >= 0);
  }

  Future<void> _toggleSave() async {
    final ids = widget.recommendation.items.map((i) => i.id).whereType<int>().toList();
    final idx = await AppSettings.indexOfSaved(ids);
    if (idx >= 0) {
      await AppSettings.removeSavedOutfit(idx);
      if (mounted) {
        setState(() => _isSaved = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已取消收藏'), duration: Duration(seconds: 1)),
        );
      }
    } else {
      await AppSettings.addSavedOutfit({
        'name': widget.recommendation.name,
        'description': widget.recommendation.description,
        'style': widget.recommendation.style,
        'savedAt': DateTime.now().toIso8601String(),
        'items': widget.recommendation.items.map((i) => i.toMap()).toList(),
      });
      if (mounted) {
        setState(() => _isSaved = true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('已收藏'), duration: Duration(seconds: 1)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.recommendation.name),
        actions: [
          IconButton(
            icon: Icon(_isSaved ? Icons.favorite : Icons.favorite_border, color: _isSaved ? Colors.red : null),
            tooltip: _isSaved ? '取消收藏' : '收藏搭配',
            onPressed: _toggleSave,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (widget.recommendation.score != null) ...[
            Row(children: [
              ...List.generate(5, (i) => Icon(
                i < (widget.recommendation.score! / 2).round() ? Icons.star : Icons.star_border,
                size: 20, color: Colors.amber,
              )),
              const SizedBox(width: 6),
              Text('${widget.recommendation.score!.toStringAsFixed(0)}/10',
                style: TextStyle(fontSize: 13, color: Colors.grey[500])),
            ]),
            const SizedBox(height: 8),
          ],
          Text(widget.recommendation.description,
            style: TextStyle(color: Colors.grey[600], fontSize: 14)),
          if (widget.recommendation.reason != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.lightbulb_outline, size: 16, color: Colors.blue.shade700),
                const SizedBox(width: 8),
                Expanded(child: Text(widget.recommendation.reason!,
                  style: TextStyle(fontSize: 13, color: Colors.blue.shade800))),
              ]),
            ),
          ],
          const SizedBox(height: 16),
          Text('搭配清单', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.grey[800])),
          const SizedBox(height: 8),
          ...widget.recommendation.items.map((item) => _itemCard(item, context)),
        ],
      ),
    );
  }

  Widget _itemCard(ClothingItem item, BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.push(context,
          MaterialPageRoute(builder: (_) => DetailScreen(item: item)),
        ),
        child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Container(
            width: 56, height: 56,
            decoration: BoxDecoration(color: ClothingItem.colorFromName(item.color), borderRadius: BorderRadius.circular(10)),
            child: item.imagePath != null
                ? ClipRRect(borderRadius: BorderRadius.circular(10),
                    child: Image.file(File(item.imagePath!), fit: BoxFit.cover))
                : Icon(Icons.checkroom, color: item.color == '白色' ? Colors.black54 : Colors.white, size: 28),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
              const SizedBox(height: 2),
              Text('${item.category} · ${item.color}${item.material != null ? ' · ${item.material}' : ''}',
                style: TextStyle(color: Colors.grey[600], fontSize: 12)),
              if (item.brand != null) Text(item.brand!, style: TextStyle(color: Colors.grey[500], fontSize: 11)),
            ]),
          ),
          if (item.price != null)
            Text('¥${item.price!.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        ]),
        ),
        ),
      );
  }
}
