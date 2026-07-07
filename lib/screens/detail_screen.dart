import 'package:flutter/material.dart';
import 'dart:io';
import '../models/clothing.dart';
import '../services/clothing_repository.dart';
import 'add_clothing_screen.dart';

class DetailScreen extends StatelessWidget {
  final ClothingItem item;
  const DetailScreen({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final repo = ClothingRepository();
    return Scaffold(
      appBar: AppBar(title: Text(item.name), actions: [
        IconButton(icon: const Icon(Icons.edit), onPressed: () => _edit(context, repo)),
        IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => _delete(context, repo)),
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (item.imagePath != null)
          ClipRRect(borderRadius: BorderRadius.circular(12),
            child: Image.file(File(item.imagePath!), width: double.infinity, height: 280, fit: BoxFit.cover,
                cacheHeight: 560, errorBuilder: (_, __, ___) => _placeholder())),
        if (item.imagePath == null) _placeholder(),
        const SizedBox(height: 20),
        _buildRow('名称', item.name), _buildRow('分类', item.category), _buildRow('颜色', item.color),
        if (item.material != null) _buildRow('材质', item.material!),
        if (item.brand != null) _buildRow('品牌', item.brand!),
        if (item.price != null) _buildRow('价格', '¥${item.price!.toStringAsFixed(0)}'),
        if (item.seasons.isNotEmpty) _buildRow('季节', item.seasons.join('、')),
        if (item.notes != null && item.notes!.isNotEmpty) ...[
          const SizedBox(height:12),
          const Text('备注', style:TextStyle(fontWeight:FontWeight.w600,fontSize:14)),
          const SizedBox(height:4),
          Container(width:double.infinity,padding:const EdgeInsets.all(12),
            decoration:BoxDecoration(color:Colors.grey[100],borderRadius:BorderRadius.circular(8)),
            child:Text(item.notes!, style:const TextStyle(fontSize:14))),
        ],
        if (item.tags.isNotEmpty) ...[
          const SizedBox(height:12),
          const Text('标签', style:TextStyle(fontWeight:FontWeight.w600,fontSize:14)),
          const SizedBox(height:4),
          Wrap(spacing:6,runSpacing:4, children:item.tags.map((t)=>Chip(label:Text(t,style:const TextStyle(fontSize:12)),
              materialTapTargetSize:MaterialTapTargetSize.shrinkWrap,visualDensity:VisualDensity.compact)).toList()),
        ],
      ]),
    );
  }

  Widget _placeholder() => Container(height:200,
    decoration:BoxDecoration(color:Colors.grey[200],borderRadius:BorderRadius.circular(12)),
    child: Center(child:Column(mainAxisAlignment:MainAxisAlignment.center, children:[
      Icon(Icons.checkroom,size:64,color:Colors.grey[400]), const SizedBox(height:8),
      Text('暂无照片', style:TextStyle(color:Colors.grey[500]))])));

  Widget _buildRow(String l, String v) => Padding(padding:const EdgeInsets.symmetric(vertical:6),
    child: Row(crossAxisAlignment:CrossAxisAlignment.start, children:[
      SizedBox(width:60, child:Text(l,style:TextStyle(fontSize:14,color:Colors.grey[600],fontWeight:FontWeight.w500))),
      Expanded(child:Text(v,style:const TextStyle(fontSize:14)))]));

  Future<void> _edit(BuildContext context, ClothingRepository repo) async {
    if (await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => AddClothingScreen(item: item))) == true && context.mounted) Navigator.pop(context, true);
  }

  Future<void> _delete(BuildContext context, ClothingRepository repo) async {
    final ok = await showDialog<bool>(context:context, builder:(ctx)=>AlertDialog(
      title:const Text('确认删除'), content:Text('确定删除「${item.name}」？'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('取消')),
        TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('删除',style:TextStyle(color:Colors.red)))]));
    if (ok==true) { await repo.delete(item.id!); if (context.mounted) Navigator.pop(context, true); }
  }
}
