import 'dart:io';
import 'package:flutter/material.dart';
import '../models/clothing.dart';

/// 衣物网格卡片
class ClothingCard extends StatelessWidget {
  final ClothingItem item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const ClothingCard({
    super.key,
    required this.item,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: item.imagePath != null
                ? Image.file(File(item.imagePath!), fit: BoxFit.cover, cacheWidth: 360,
                    errorBuilder: (_, __, ___) => _placeholder())
                : _placeholder(),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text('${item.category} · ${item.color}',
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }

  Widget _placeholder() => Container(
      color: Colors.grey[200],
      child: Center(child: Icon(Icons.checkroom, size: 48, color: Colors.grey[400])));
}
