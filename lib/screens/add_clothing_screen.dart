import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../models/clothing.dart';
import '../services/clothing_repository.dart';
import '../services/ai_vision_service.dart';
import '../core/app_settings.dart';
import '../utils/field_matcher.dart';

class AddClothingScreen extends StatefulWidget {
  final ClothingItem? item;
  const AddClothingScreen({super.key, this.item});
  @override
  State<AddClothingScreen> createState() => _AddClothingScreenState();
}

class _AddClothingScreenState extends State<AddClothingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _repo = ClothingRepository();
  final _nameCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();

  String _category = '上衣';
  String _color = '白色';
  String? _material;
  int _seasonMask = 15;
  String? _imagePath;
  List<String> _tags = [];

  final _picker = ImagePicker();
  bool _saving = false;
  bool _analyzing = false;
  bool get _editing => widget.item != null;

  static const _colors = ['白色','黑色','灰色','红色','蓝色','绿色','黄色','粉色','紫色','棕色','米色','卡其','牛仔','印花','其他'];
  static const _materials = ['棉','麻','羊毛','丝绸','聚酯纤维','尼龙','皮革','牛仔','混纺','其他'];
  static const _tagOpts = ['日常','通勤','正式','休闲','运动','约会','旅行','居家'];

  @override
  void initState() {
    super.initState();
    if (_editing) {
      final i = widget.item!;
      _nameCtrl.text = i.name;
      _brandCtrl.text = i.brand ?? '';
      _noteCtrl.text = i.notes ?? '';
      _priceCtrl.text = i.price?.toStringAsFixed(0) ?? '';
      _category = i.category; _color = i.color; _material = i.material;
      _seasonMask = i.seasonMask; _imagePath = i.imagePath; _tags = List.from(i.tags);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose(); _brandCtrl.dispose(); _noteCtrl.dispose(); _priceCtrl.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource src) async {
    final f = await _picker.pickImage(source: src, maxWidth: 1024);
    if (f != null) setState(() => _imagePath = f.path);
  }

  void _showPicker() => showModalBottomSheet(context: context, builder: (ctx) => SafeArea(child: Column(mainAxisSize: MainAxisSize.min, children: [
    ListTile(leading: const Icon(Icons.camera_alt), title: const Text('拍照'), onTap: () { Navigator.pop(ctx); _pick(ImageSource.camera); }),
    ListTile(leading: const Icon(Icons.photo_library), title: const Text('从相册选择'), onTap: () { Navigator.pop(ctx); _pick(ImageSource.gallery); }),
    if (_imagePath != null)
      ListTile(leading: const Icon(Icons.delete, color: Colors.red), title: const Text('删除照片', style: TextStyle(color: Colors.red)),
          onTap: () { Navigator.pop(ctx); setState(() => _imagePath = null); }),
  ])));

  void _toggleTag(String t) => setState(() => _tags.contains(t) ? _tags.remove(t) : _tags.add(t));
  void _toggleSeason(int b) => setState(() => _seasonMask ^= b);

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      _snack('请填写必填项（名称）', red: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final item = ClothingItem(
        id: widget.item?.id, name: _nameCtrl.text.trim(), category: _category, color: _color,
        material: _material, brand: _brandCtrl.text.trim().isEmpty ? null : _brandCtrl.text.trim(),
        price: double.tryParse(_priceCtrl.text), purchaseDate: DateTime.now(),
        notes: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
        tags: _tags, imagePath: _imagePath, seasonMask: _seasonMask,
      );
      if (_editing) { await _repo.update(item); } else { await _repo.insert(item); }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) _snack('保存失败: $e', red: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _aiAnalyze() async {
    if (_imagePath == null) {
      _snack('请先拍照或选择照片'); return;
    }
    if (!await AppSettings.hasAiConfig) {
      _snack('请先在「我的」中配置 API Key'); return;
    }

    final apiKey = await AppSettings.aiApiKey;
    final baseUrl = await AppSettings.aiBaseUrl;
    final model = await AppSettings.aiModel;

    setState(() => _analyzing = true);
    try {
      final r = await AIVisionService().analyzeImage(imagePath: _imagePath!, apiKey: apiKey, baseUrl: baseUrl, model: model);
      setState(() {
        _nameCtrl.text = r.name; _category = r.category; _color = r.color;
        _material = r.material; _brandCtrl.text = r.brand ?? '';
        _tags = FieldMatcher.filterTags(r.tags);
        _seasonMask = FieldMatcher.seasonsToMask(r.seasons);
      });
      if (mounted) _snack('AI 识别完成，请确认信息', green: true);
    } catch (e) {
      if (mounted) _snack('识别失败: $e', red: true);
    } finally { if (mounted) setState(() => _analyzing = false); }
  }

  void _snack(String msg, {bool green=false, bool red=false}) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg),
          backgroundColor: green ? Colors.green : red ? Colors.red : null));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_editing ? '编辑衣物' : '添加衣物'),
      actions: [TextButton(onPressed: _saving ? null : _save,
          child: _saving ? const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)) : const Text('保存'))],
    ),
    body: Form(key: _formKey, child: ListView(padding: const EdgeInsets.all(16), children: [
      // Photo
      GestureDetector(onTap: _showPicker, child: Container(height:200,
        decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey[400]!)),
        clipBehavior: Clip.antiAlias,
        child: _imagePath != null
            ? Stack(children: [
                Image.file(File(_imagePath!), width: double.infinity, height: 200, fit: BoxFit.cover),
                Positioned(right:4,bottom:4,child:Container(padding:const EdgeInsets.symmetric(horizontal:8,vertical:4),
                    decoration:BoxDecoration(color:Colors.black54,borderRadius:BorderRadius.circular(4)),
                    child:const Text('点击更换',style:TextStyle(color:Colors.white,fontSize:12)))),
              ])
            : const Column(mainAxisAlignment: MainAxisAlignment.center,
                children: [Icon(Icons.add_photo_alternate,size:48,color:Colors.grey), SizedBox(height:8),
                  Text('点击添加照片',style:TextStyle(color:Colors.grey))])),
      ),
      const SizedBox(height:16),

      // AI button
      if (_imagePath != null && !_editing) Padding(padding: const EdgeInsets.only(bottom:16),
        child: SizedBox(width:double.infinity, child: FilledButton.icon(
          onPressed: _analyzing ? null : _aiAnalyze,
          icon: _analyzing ? const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2,color:Colors.white)) : const Icon(Icons.auto_fix_high),
          label: Text(_analyzing ? 'AI 识别中...' : 'AI 识别自动填写'),
          style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical:14)),
        )),
      ),

      TextFormField(controller:_nameCtrl,decoration:const InputDecoration(labelText:'名称 *',hintText:'例: 白色纯棉T恤'),
          validator:(v)=> (v==null||v.trim().isEmpty)?'请输入名称':null),
      const SizedBox(height:12),

      DropdownButtonFormField<String>(value:_category,decoration:const InputDecoration(labelText:'分类'),
          items:ClothingItem.categories.map((c)=>DropdownMenuItem(value:c,child:Text(c))).toList(),
          onChanged:(v)=>setState(()=>_category=v!)),
      const SizedBox(height:12),

      DropdownButtonFormField<String>(value:_color,decoration:const InputDecoration(labelText:'颜色'),
          items:_colors.map((c)=>DropdownMenuItem(value:c,child:Text(c))).toList(),
          onChanged:(v)=>setState(()=>_color=v!)),
      const SizedBox(height:12),

      DropdownButtonFormField<String?>(value:_material,decoration:const InputDecoration(labelText:'材质'),
          items:[const DropdownMenuItem<String?>(value:null,child:Text('不限'))]
              .followedBy(_materials.map((m)=>DropdownMenuItem<String?>(value:m,child:Text(m)))).toList(),
          onChanged:(v)=>setState(()=>_material=v)),
      const SizedBox(height:12),

      TextFormField(controller:_brandCtrl,decoration:const InputDecoration(labelText:'品牌',hintText:'可选')),
      const SizedBox(height:12),
      TextFormField(controller:_priceCtrl,decoration:const InputDecoration(labelText:'价格 (元)',hintText:'可选'),keyboardType:TextInputType.number),
      const SizedBox(height:16),

      const Text('适合季节',style:TextStyle(fontSize:14,fontWeight:FontWeight.w500)),
      const SizedBox(height:4),
      Wrap(spacing:8, children:List.generate(4,(i){
        final b=ClothingItem.seasonBits[i]; final l=ClothingItem.seasonLabels[i];
        return FilterChip(label:Text(l), selected:_seasonMask&b!=0, onSelected:(_)=>_toggleSeason(b));
      })),
      const SizedBox(height:16),

      const Text('标签',style:TextStyle(fontSize:14,fontWeight:FontWeight.w500)),
      const SizedBox(height:4),
      Wrap(spacing:8,runSpacing:4, children:_tagOpts.map((t)=>FilterChip(label:Text(t), selected:_tags.contains(t), onSelected:(_)=>_toggleTag(t))).toList()),
      const SizedBox(height:16),

      TextFormField(controller:_noteCtrl,decoration:const InputDecoration(labelText:'备注',hintText:'可选，购买地点、尺码等',alignLabelWithHint:true),maxLines:3),
      const SizedBox(height:32),
    ])),
  );
}
