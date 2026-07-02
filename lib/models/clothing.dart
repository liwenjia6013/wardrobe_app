import 'dart:convert';
import 'package:flutter/material.dart';

class ClothingItem {
  int? id;
  String name;
  String category;
  String color;
  String? material;
  String? brand;
  double? price;
  DateTime? purchaseDate;
  String? notes;
  List<String> tags;
  String? imagePath;
  int seasonMask; // 1春 2夏 4秋 8冬
  DateTime createdAt;
  DateTime updatedAt;

  ClothingItem({
    this.id,
    required this.name,
    required this.category,
    required this.color,
    this.material,
    this.brand,
    this.price,
    this.purchaseDate,
    this.notes,
    this.tags = const [],
    this.imagePath,
    this.seasonMask = 15,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  static const List<String> categories = [
    '上衣', '下装', '外套', '连衣裙', '鞋', '包', '配饰', '其他'
  ];

  static const List<String> seasonLabels = ['春', '夏', '秋', '冬'];
  static const List<int> seasonBits = [1, 2, 4, 8];

  /// 颜色名 → Flutter Color 映射
  static Color colorFromName(String name) {
    const map = <String, Color>{
      '白色': Colors.white, '黑色': Colors.black87, '灰色': Colors.grey,
      '红色': Colors.red, '蓝色': Colors.blue, '绿色': Colors.green,
      '黄色': Colors.yellow, '粉色': Colors.pink, '紫色': Colors.purple,
      '棕色': Colors.brown, '米色': Color(0xFFF5F5DC), '卡其': Color(0xFFC3B091),
      '牛仔': Colors.blue, '印花': Colors.orange,
    };
    return map[name] ?? Colors.grey;
  }

  List<String> get seasons {
    final result = <String>[];
    for (int i = 0; i < 4; i++) {
      if (seasonMask & seasonBits[i] != 0) {
        result.add(seasonLabels[i]);
      }
    }
    return result;
  }

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'category': category,
        'color': color,
        'material': material,
        'brand': brand,
        'price': price,
        'purchaseDate': purchaseDate?.toIso8601String(),
        'notes': notes,
        'tags': jsonEncode(tags),
        'imagePath': imagePath,
        'seasonMask': seasonMask,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory ClothingItem.fromMap(Map<String, dynamic> map) => ClothingItem(
        id: map['id'] as int?,
        name: map['name'] as String,
        category: map['category'] as String,
        color: map['color'] as String,
        material: map['material'] as String?,
        brand: map['brand'] as String?,
        price: (map['price'] as num?)?.toDouble(),
        purchaseDate: map['purchaseDate'] != null
            ? DateTime.tryParse(map['purchaseDate'] as String)
            : null,
        notes: map['notes'] as String?,
        tags: map['tags'] != null
            ? (jsonDecode(map['tags'] as String) as List).cast<String>()
            : [],
        imagePath: map['imagePath'] as String?,
        seasonMask: map['seasonMask'] as int? ?? 15,
        createdAt: map['createdAt'] != null
            ? DateTime.parse(map['createdAt'] as String)
            : DateTime.now(),
        updatedAt: map['updatedAt'] != null
            ? DateTime.parse(map['updatedAt'] as String)
            : DateTime.now(),
      );

  ClothingItem copyWith({
    int? id,
    String? name,
    String? category,
    String? color,
    String? material,
    String? brand,
    double? price,
    DateTime? purchaseDate,
    String? notes,
    List<String>? tags,
    String? imagePath,
    int? seasonMask,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      ClothingItem(
        id: id ?? this.id,
        name: name ?? this.name,
        category: category ?? this.category,
        color: color ?? this.color,
        material: material ?? this.material,
        brand: brand ?? this.brand,
        price: price ?? this.price,
        purchaseDate: purchaseDate ?? this.purchaseDate,
        notes: notes ?? this.notes,
        tags: tags ?? this.tags,
        imagePath: imagePath ?? this.imagePath,
        seasonMask: seasonMask ?? this.seasonMask,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}
