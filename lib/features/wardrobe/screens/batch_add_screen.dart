import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../models/clothing.dart';
import '../../../services/clothing_repository.dart';
import '../../../services/ai_vision_service.dart';
import '../../../core/app_settings.dart';
import '../../../utils/field_matcher.dart';

/// 批量添加衣物页面
///
/// 选择多张图片 → 逐张 AI 识别 → 自动入库 → 显示进度
class BatchAddScreen extends StatefulWidget {
  const BatchAddScreen({super.key});
  @override
  State<BatchAddScreen> createState() => _BatchAddScreenState();
}

class _BatchAddScreenState extends State<BatchAddScreen> {
  final _picker = ImagePicker();
  final _repo = ClothingRepository();
  final _ai = AIVisionService();

  List<XFile> _images = [];
  bool _processing = false;
  int _currentIndex = 0;
  int _successCount = 0;
  int _failCount = 0;
  String _currentStatus = '';
  List<BatchItemStatus> _results = [];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('批量添加')),
      body: Column(children: [
        // 选择图片区
        if (!_processing)
          Padding(
            padding: const EdgeInsets.all(16),
            child: InkWell(
              onTap: _pickImages,
              child: Container(
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: Center(
                  child: _images.isEmpty
                    ? Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.add_photo_alternate, size: 40, color: Colors.grey[400]),
                        const SizedBox(height: 8),
                        Text('点击选择多张图片', style: TextStyle(color: Colors.grey[500])),
                      ])
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('已选择 ${_images.length} 张图片', style: const TextStyle(fontSize: 16)),
                        const SizedBox(height: 4),
                        TextButton.icon(
                          onPressed: _pickImages,
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('重新选择'),
                        ),
                      ]),
                ),
              ),
            ),
          ),

        // 选择的图片缩略图列表
        if (_images.isNotEmpty && !_processing)
          SizedBox(
            height: 80,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: _images.length,
              itemBuilder: (ctx, i) => Container(
                width: 70, height: 70, margin: const EdgeInsets.only(right: 8),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
                clipBehavior: Clip.antiAlias,
                child: Image.file(File(_images[i].path), width: 70, height: 70, fit: BoxFit.cover,
                    cacheWidth: 140, cacheHeight: 140),
              ),
            ),
          ),

        // 进度
        if (_processing) _buildProgress(),

        // 结果列表
        if (_results.isNotEmpty) _buildResults(),

        const Spacer(),

        // 操作按钮
        if (!_processing)
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _images.isEmpty ? null : _startBatch,
                icon: const Icon(Icons.auto_awesome),
                label: Text(_images.isEmpty ? '请先选择图片' : '开始批量添加 (${_images.length}张)'),
              ),
            ),
          )
        else if (_currentIndex >= _images.length)
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('完成'),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _buildProgress() {
    final total = _images.length;
    final done = _successCount + _failCount;
    final progress = total > 0 ? done / total : 0.0;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(children: [
        LinearProgressIndicator(value: progress, minHeight: 8, borderRadius: BorderRadius.circular(4)),
        const SizedBox(height: 12),
        Text('$_currentStatus', style: TextStyle(color: Colors.grey[700])),
        const SizedBox(height: 4),
        Text('$_successCount 成功 · $_failCount 失败 · 共 $total 张',
          style: TextStyle(color: Colors.grey[500], fontSize: 13)),
      ]),
    );
  }

  Widget _buildResults() {
    return Expanded(
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: _results.length,
        itemBuilder: (ctx, i) {
          final r = _results[i];
          return ListTile(
            dense: true,
            leading: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: SizedBox(width: 36, height: 36,
                child: Image.file(File(r.path), width: 36, height: 36, fit: BoxFit.cover,
                    cacheWidth: 72, cacheHeight: 72)),
            ),
            title: Text(r.name, style: const TextStyle(fontSize: 14)),
            trailing: Icon(
              r.success ? Icons.check_circle : Icons.error,
              color: r.success ? Colors.green : Colors.red,
              size: 20,
            ),
          );
        },
      ),
    );
  }

  Future<void> _pickImages() async {
    final images = await _picker.pickMultiImage(imageQuality: 85);
    if (images.isNotEmpty) {
      setState(() { _images = images; _results = []; });
    }
  }

  Future<void> _startBatch() async {
    if (_images.isEmpty) return;

    final apiKey = await AppSettings.aiApiKey;
    final baseUrl = await AppSettings.aiBaseUrl;
    final model = await AppSettings.aiModel;

    if (apiKey.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('请先在「我的」中配置 API Key'), backgroundColor: Colors.red));
      return;
    }

    setState(() { _processing = true; _currentIndex = 0; _successCount = 0; _failCount = 0; _results = []; });

    for (int i = 0; i < _images.length; i++) {
      if (!mounted) break;
      final image = _images[i];
      setState(() {
        _currentIndex = i + 1;
        _currentStatus = '正在识别第 $i+1/${_images.length} 张: ${image.name}';
      });

      try {
        // AI 识别
        final r = await _ai.analyzeImage(imagePath: image.path, apiKey: apiKey, baseUrl: baseUrl, model: model);

        // 自动创建并入库
        final item = ClothingItem(
          name: r.name,
          category: r.category,
          color: r.color,
          material: r.material,
          brand: r.brand,
          tags: FieldMatcher.filterTags(r.tags),
          seasonMask: FieldMatcher.seasonsToMask(r.seasons),
          imagePath: image.path,
        );
        await _repo.insert(item);

        setState(() {
          _successCount++;
          _results.add(BatchItemStatus(path: image.path, name: r.name, success: true));
        });
      } catch (e) {
        setState(() {
          _failCount++;
          _results.add(BatchItemStatus(path: image.path, name: '识别失败: $e', success: false));
        });
      }
    }

    if (mounted) {
      setState(() {
        _currentStatus = '批量添加完成！$_successCount 成功，$_failCount 失败';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('批量添加完成: $_successCount 成功, $_failCount 失败'),
          backgroundColor: _failCount > 0 ? Colors.orange : Colors.green),
      );
    }
  }
}

class BatchItemStatus {
  final String path;
  final String name;
  final bool success;
  const BatchItemStatus({required this.path, required this.name, required this.success});
}
