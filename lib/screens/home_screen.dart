import 'dart:async';
import 'package:flutter/material.dart';
import '../models/clothing.dart';
import '../services/clothing_repository.dart';
import '../widgets/clothing_card.dart';
import '../widgets/clothing_list_item.dart';
import '../widgets/empty_state.dart';
import 'add_clothing_screen.dart';
import 'detail_screen.dart';
import '../features/wardrobe/screens/batch_add_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _repo = ClothingRepository();
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  Timer? _searchTimer;

  List<ClothingItem> _items = [];
  Map<String, int> _catCounts = {};
  int _total = 0;
  bool _loading = true;
  bool _grid = true;
  String _cat = '全部';
  String _query = '';

  static const _cats = ['全部', ...ClothingItem.categories];

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _searchTimer?.cancel(); _searchCtrl.dispose(); _scrollCtrl.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _total = await _repo.getTotalCount();
      _catCounts = await _repo.getCategoryCounts();
      _items = _query.isNotEmpty
          ? await _repo.search(_query)
          : _cat != '全部'
              ? await _repo.getByCategory(_cat)
              : await _repo.getAll();
    } finally {
      setState(() => _loading = false);
    }
  }

  void _onCatChange(String? c) {
    if (c == null) return;
    setState(() { _cat = c; _query = ''; _searchCtrl.clear(); });
    _load();
  }

  Future<void> _gotoAdd() async {
    if (await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => const AddClothingScreen())) == true) _load();
  }

  Future<void> _gotoDetail(ClothingItem item) async {
    if (await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => DetailScreen(item: item))) == true) _load();
  }

  Future<void> _delete(ClothingItem item) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('确认删除'),
      content: Text('确定删除「${item.name}」？'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
        TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('删除', style: TextStyle(color: Colors.red))),
      ],
    ));
    if (ok == true) { await _repo.delete(item.id!); _load(); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('AI 衣柜管家'),
      centerTitle: true,
      actions: [
        IconButton(
          icon: Icon(_grid ? Icons.view_list : Icons.grid_view),
          onPressed: () => setState(() => _grid = !_grid),
        ),
      ],
    ),
    body: Column(children: [
      // Search
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        child: TextField(
          controller: _searchCtrl,
          decoration: InputDecoration(
            hintText: '搜索衣物...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchCtrl.text.isNotEmpty
                ? IconButton(icon: const Icon(Icons.clear), onPressed: () { _searchCtrl.clear(); _onSearch(''); })
                : null,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            filled: true,
            fillColor: Theme.of(context).colorScheme.surfaceContainerHighest.withAlpha(80),
            contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
          ),
          onChanged: (v) {
            _query = v;
            _searchTimer?.cancel();
            _searchTimer = Timer(const Duration(milliseconds: 300), _load);
          },
        ),
      ),
      // Category chips
      SizedBox(
        height: 44,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: _cats.length,
          itemBuilder: (_, i) {
            final c = _cats[i];
            final cnt = c == '全部' ? _total : (_catCounts[c] ?? 0);
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilterChip(label: Text('$c ($cnt)'), selected: c == _cat,
                  onSelected: (_) => _onCatChange(c)),
            );
          },
        ),
      ),
      // Content
      Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? EmptyState(
                  icon: _query.isNotEmpty || _cat != '全部' ? Icons.search_off : Icons.checkroom,
                  title: _query.isNotEmpty || _cat != '全部' ? '没有找到匹配的衣物' : '衣柜还是空的',
                  subtitle: _query.isEmpty && _cat == '全部' ? '点击右下角 + 添加衣物' : null,
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: _grid ? _buildGrid() : _buildList(),
                )),
    ]),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: () {
        showModalBottomSheet(context: context, builder: (ctx) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('添加一件'),
              subtitle: const Text('拍照或选择单张图片'),
              onTap: () { Navigator.pop(ctx); _gotoAdd(); },
            ),
            ListTile(
              leading: const Icon(Icons.auto_awesome),
              title: const Text('批量添加'),
              subtitle: const Text('选择多张图片逐张 AI 识别'),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(context, MaterialPageRoute(builder: (_) => const BatchAddScreen())).then((_) => _load());
              },
            ),
          ],
          ),
        ),
        );
      },
      icon: const Icon(Icons.add),
      label: const Text('添加衣物'),
    ),
  );

  void _onSearch(String q) { _query = q; _load(); }

  Widget _buildGrid() => GridView.builder(
    padding: const EdgeInsets.all(8),
    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2, childAspectRatio: 0.72, crossAxisSpacing: 8, mainAxisSpacing: 8),
    itemCount: _items.length,
    itemBuilder: (_, i) => ClothingCard(item: _items[i], onTap: () => _gotoDetail(_items[i]), onDelete: () => _delete(_items[i])),
  );

  Widget _buildList() => ListView.builder(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    itemCount: _items.length,
    itemBuilder: (_, i) => ClothingListItem(item: _items[i], onTap: () => _gotoDetail(_items[i]), onDelete: () => _delete(_items[i])),
  );
}
