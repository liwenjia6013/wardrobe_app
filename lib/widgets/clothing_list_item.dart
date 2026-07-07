import 'dart:io';
import 'package:flutter/material.dart';
import '../models/clothing.dart';

/// 衣物列表项
class ClothingListItem extends StatelessWidget {
  final ClothingItem item;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const ClothingListItem({
    super.key,
    required this.item,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: RepaintBoundary(
      child: ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 56,
            height: 56,
            child: item.imagePath != null
                ? Image.file(File(item.imagePath!), width: 56, height: 56, fit: BoxFit.cover,
                    cacheWidth: 112, cacheHeight: 112,
                    errorBuilder: (_, __, ___) => Icon(Icons.checkroom, color: Colors.grey[400]))
                : Icon(Icons.checkroom, color: Colors.grey[400]),
          ),
        ),
        title: Text(item.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${item.category} · ${item.color}${item.brand != null ? ' · ${item.brand}' : ''}'),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline, color: Colors.red),
          onPressed: onDelete,
        ),
        onTap: onTap,
      ),
    ),
    );
  }
}
