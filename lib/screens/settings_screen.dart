import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../core/app_settings.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _keyCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _modelCtrl = TextEditingController();
  bool _saved = false;
  bool _verifying = false;

  static const _presets = {
    'MiniMax (国内)': {'url': 'https://api.minimaxi.com/v1', 'model': 'minimax-m3'},
    'DeepSeek':        {'url': 'https://api.deepseek.com',     'model': 'deepseek-chat'},
    'OpenAI':          {'url': 'https://api.openai.com/v1',    'model': 'gpt-4o'},
  };

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    _keyCtrl.text = await AppSettings.aiApiKey;
    _urlCtrl.text = await AppSettings.aiBaseUrl;
    _modelCtrl.text = await AppSettings.aiModel;
    if (mounted) setState(() {});
  }

  @override
  void dispose() { _keyCtrl.dispose(); _urlCtrl.dispose(); _modelCtrl.dispose(); super.dispose(); }

  Future<void> _save() async {
    await AppSettings.setAiConfig(apiKey: _keyCtrl.text.trim(), baseUrl: _urlCtrl.text.trim(), model: _modelCtrl.text.trim());
    setState(() => _saved = true);
    Future.delayed(const Duration(seconds: 2), () { if (mounted) setState(() => _saved = false); });
  }

  Future<void> _verify() async {
    final apiKey = _keyCtrl.text.trim();
    final baseUrl = _urlCtrl.text.trim();
    final model = _modelCtrl.text.trim();
    if (apiKey.isEmpty || baseUrl.isEmpty) {
      _snack('请先填写 API Key 和地址', red: true);
      return;
    }
    setState(() => _verifying = true);
    try {
      final url = '${baseUrl.endsWith('/') ? baseUrl : '$baseUrl/'}chat/completions';
      final resp = await http.post(
        Uri.parse(url),
        headers: {'Authorization': 'Bearer $apiKey', 'Content-Type': 'application/json'},
        body: jsonEncode({
          'model': model,
          'messages': [{'role': 'user', 'content': '回复一个字：好'}],
          'max_tokens': 10,
        }),
      ).timeout(const Duration(seconds: 15));
      if (!mounted) return;
      if (resp.statusCode == 200) {
        _snack('✅ 联通成功！模型 $model 响应正常');
      } else {
        _snack('❌ 失败 (${resp.statusCode}): ${resp.body.length > 100 ? '${resp.body.substring(0, 100)}...' : resp.body}', red: true);
      }
    } catch (e) {
      if (mounted) _snack('❌ 连接失败: $e', red: true);
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  void _snack(String msg, {bool red = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: red ? Colors.red : Colors.green));
  }

  void _apply(String label) {
    final p = _presets[label]!;
    setState(() { _urlCtrl.text = p['url']!; _modelCtrl.text = p['model']!; });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('AI 设置')),
    body: ListView(padding: const EdgeInsets.all(16), children: [
      const Text('快速选择', style: TextStyle(fontWeight: FontWeight.w600)),
      const SizedBox(height:8),
      Wrap(spacing:8,runSpacing:4, children:_presets.keys.map((l)=>ActionChip(label:Text(l),onPressed:()=>_apply(l))).toList()),
      const SizedBox(height:20),

      TextFormField(controller:_keyCtrl,decoration:const InputDecoration(labelText:'API Key',hintText:'输入你的 API Key',helperText:'用于 AI 视觉识别衣物',border:OutlineInputBorder()),obscureText:true),
      const SizedBox(height:12),
      TextFormField(controller:_urlCtrl,decoration:const InputDecoration(labelText:'API 地址',hintText:'https://api.minimaxi.com/v1',helperText:'兼容 OpenAI API 格式',border:OutlineInputBorder())),
      const SizedBox(height:12),
      TextFormField(controller:_modelCtrl,decoration:const InputDecoration(labelText:'模型名称',hintText:'MiniMax-M3',helperText:'需支持多模态视觉理解',border:OutlineInputBorder())),
      const SizedBox(height:24),

      Row(children: [
        Expanded(child: FilledButton.icon(onPressed:_save, icon:Icon(_saved?Icons.check:Icons.save), label:Text(_saved?'已保存':'保存'))),
        const SizedBox(width:12),
        Expanded(child: OutlinedButton.icon(
          onPressed: _verifying ? null : _verify,
          icon: _verifying
            ? const SizedBox(width:16,height:16,child:CircularProgressIndicator(strokeWidth:2))
            : const Icon(Icons.wifi_find),
          label: Text(_verifying?'验证中...':'验证联通性'),
        )),
      ]),
      const SizedBox(height:32),

      Container(padding:const EdgeInsets.all(12), decoration:BoxDecoration(color:Colors.blue[50],borderRadius:BorderRadius.circular(8)),
        child: const Column(crossAxisAlignment:CrossAxisAlignment.start, children:[
          Text('使用说明', style: TextStyle(fontWeight:FontWeight.w600, fontSize:14)),
          SizedBox(height:6),
          Text('1. 填写 API Key 和地址\n2. 在「添加衣物」页面拍照或选照片\n3. 点击「AI 识别」按钮自动填写\n\nAPI Key 仅保存在本机，不会上传。', style: TextStyle(fontSize:13)),
        ])),
    ]),
  );
}
