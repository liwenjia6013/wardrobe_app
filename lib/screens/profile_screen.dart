import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../services/backup_service.dart';
import '../services/location_service.dart';
import '../core/app_settings.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  int _itemCount = 0;
  String _dbSize = '计算中...';
  String _city = '';
  String? _userPhoto;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final info = await BackupService.getDatabaseInfo();
    final city = await AppSettings.getCity();
    final photo = await AppSettings.getUserPhoto();
    if (mounted) setState(() {
      _itemCount = info.itemCount;
      _dbSize = info.sizeFormatted;
      _city = city;
      _userPhoto = photo;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
      children: [
        // 头部
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Colors.blue, Colors.lightBlue]),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 32,
                backgroundImage: _userPhoto != null && File(_userPhoto!).existsSync()
                    ? FileImage(File(_userPhoto!))
                    : null,
                child: _userPhoto == null ? const Icon(Icons.person, size: 32) : null,
              ),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('衣柜管家', style: TextStyle(fontSize: 20, color: Colors.white, fontWeight: FontWeight.bold)),
                Text('共 $_itemCount 件衣物', style: const TextStyle(color: Colors.white70)),
              ]),
            ],
          ),
        ),

        const SizedBox(height: 24),

        // AI 设置
        _sectionHeader('AI 设置'),
        _listTile(Icons.smart_toy, '大模型配置', 'API Key / Base URL', () {
          Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen()));
        }),
        const Divider(),

        // 城市设置
        _sectionHeader('穿搭推荐'),
        _listTile(Icons.location_city, '所在城市', _city, () => _editCity()),
        const Divider(),

        // 数据管理
        _sectionHeader('数据管理'),
        _listTile(Icons.storage, '数据库大小', _dbSize, null),
        _listTile(Icons.backup, '备份数据到文件', '导出 .db 文件', () async {
          try {
            await BackupService.shareBackup();
            _snack('备份已分享');
          } catch (e) {
            _snack('备份失败: $e', red: true);
          }
        }),
        _listTile(Icons.restore, '从备份恢复', '导入 .db 文件覆盖数据', () async {
          try {
            final count = await BackupService.restoreFromBackup();
            if (count >= 0) {
              _snack('恢复成功！共 $count 件衣物');
              _load();
            }
          } catch (e) {
            _snack('恢复失败: $e', red: true);
          }
        }),
        const Divider(),

        // 关于
        _sectionHeader('关于'),
        _listTile(Icons.info_outline, '版本', '1.0.0 (Alpha)', null),
        _listTile(Icons.code, '技术栈', 'Flutter + SQLite + AI', null),
      ],
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Text(title, style: TextStyle(color: Colors.grey[500], fontSize: 13, fontWeight: FontWeight.w600)),
    );
  }

  Widget _listTile(IconData icon, String title, String subtitle, VoidCallback? onTap) {
    return ListTile(
      leading: Icon(icon), title: Text(title),
      subtitle: Text(subtitle, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
      trailing: onTap != null ? const Icon(Icons.chevron_right) : null,
      onTap: onTap,
      dense: true,
    );
  }

  void _editCity() async {
    final detected = await LocationService.detectCity();
    if (!mounted) return;
    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CityPicker(current: _city, detected: detected),
    );
    if (result != null) {
      await AppSettings.setCity(result);
      _load();
    }
  }

  void _snack(String msg, {bool red = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg), backgroundColor: red ? Colors.red : Colors.green,
    ));
  }
}

/// 城市选择器（支持搜索）
class _CityPicker extends StatefulWidget {
  final String current;
  final String? detected;
  const _CityPicker({required this.current, this.detected});
  @override
  State<_CityPicker> createState() => _CityPickerState();
}

class _CityPickerState extends State<_CityPicker> {
  final _searchCtrl = TextEditingController();
  List<String> _searchResults = [];
  bool _searching = false;
  String? _searchError;

  @override
  void dispose() { _searchCtrl.dispose(); super.dispose(); }

  Future<void> _doSearch(String q) async {
    if (q.trim().isEmpty) { setState(() { _searchResults = []; _searching = false; _searchError = null; }); return; }
    setState(() => _searching = true);
    try {
      final resp = await http.get(Uri.parse(
        'https://geocoding-api.open-meteo.com/v1/search?name=$q&count=8&language=zh'));
      if (resp.statusCode == 200) {
        final json = jsonDecode(resp.body) as Map;
        final results = json['results'] as List?;
        if (results != null && results.isNotEmpty) {
          setState(() {
            _searchResults = results.map<String>((r) {
              final name = r['name'] as String? ?? '';
              final country = r['country'] as String? ?? '';
              final admin = r['admin1'] as String? ?? '';
              final parts = [name, admin, country].where((p) => p.isNotEmpty && p != name).toList();
              return parts.isEmpty ? name : '$name（${parts.join('，')}）';
            }).toList();
            _searching = false; _searchError = null;
          });
        } else {
          setState(() { _searchResults = []; _searching = false; _searchError = '未找到「$q」'; });
        }
      }
    } catch (_) {
      setState(() { _searchResults = []; _searching = false; _searchError = '搜索失败，请重试'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        // 搜索框
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              hintText: '搜索城市...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
              filled: true,
              fillColor: Colors.grey[100],
              suffixIcon: _searchCtrl.text.isNotEmpty
                  ? IconButton(icon: const Icon(Icons.clear), onPressed: () {
                      _searchCtrl.clear(); _doSearch('');
                    }) : null,
            ),
            onChanged: (v) => _doSearch(v),
          ),
        ),
        const Divider(),

        // 搜索结果 / 常用城市
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.45,
          child: _searchCtrl.text.isNotEmpty
              ? _buildSearchResults()
              : _buildCommonCities(),
        ),
      ]),
    );
  }

  Widget _buildSearchResults() {
    if (_searching) return const Center(child: CircularProgressIndicator());
    if (_searchError != null) return Center(child: Text(_searchError!, style: TextStyle(color: Colors.grey[500])));
    if (_searchResults.isEmpty) return const Center(child: Text('输入城市名搜索', style: TextStyle(color: Colors.grey)));

    return ListView.builder(
      itemCount: _searchResults.length,
      itemBuilder: (_, i) => ListTile(
        title: Text(_searchResults[i]),
        leading: const Icon(Icons.location_city, color: Colors.blue),
        trailing: _searchResults[i].startsWith(widget.current)
            ? const Icon(Icons.check, color: Colors.blue) : null,
        onTap: () => Navigator.pop(context, _searchResults[i].split('（')[0]),
      ),
    );
  }

  Widget _buildCommonCities() {
    final cities = LocationService.cities;
    return ListView.builder(
      itemCount: cities.length + (widget.detected != null ? 2 : 0),
      itemBuilder: (_, i) {
        String city;
        bool isLoc = false;
        if (widget.detected != null && i == 0) {
          city = '📍 ${widget.detected}';
          isLoc = true;
        } else if (widget.detected != null && i == 1) {
          return const Divider(height: 1);
        } else {
          city = cities[i - (widget.detected != null ? 2 : 0)];
        }
        return ListTile(
          leading: Icon(isLoc ? Icons.my_location : Icons.location_on, color: isLoc ? Colors.blue : Colors.grey),
          title: Text(city, style: TextStyle(color: isLoc ? Colors.blue : null)),
          trailing: (isLoc ? widget.detected == widget.current : city == widget.current)
              ? const Icon(Icons.check, color: Colors.blue) : null,
          onTap: () {
            final result = isLoc ? widget.detected! : city;
            Navigator.pop(context, result);
          },
        );
      },
    );
  }
}
