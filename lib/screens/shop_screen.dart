import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../lang.dart';
import '../models.dart';
import '../store_api.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import '../widgets/skeleton.dart';

class ShopScreen extends StatefulWidget {
  const ShopScreen({
    super.key,
    this.initialCategory,
    this.initialSearch,
    this.initialSort = 'newest',
    this.onSale = false,
    this.title,
    this.isTab = false,
    this.autofocus = false,
  });

  final int? initialCategory;
  final String? initialSearch;
  final String initialSort;
  final bool onSale;
  final String? title;
  final bool isTab;
  final bool autofocus;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  // key -> [label, orderby, order]
  static const Map<String, List<String>> _sorts = {
    'newest': ['Newest', 'date', 'desc'],
    'popular': ['Popularity', 'popularity', 'desc'],
    'rating': ['Rating', 'rating', 'desc'],
    'price_asc': ['Price: Low to High', 'price', 'asc'],
    'price_desc': ['Price: High to Low', 'price', 'desc'],
  };

  final ScrollController _scroll = ScrollController();
  late final TextEditingController _q;
  final List<Product> _items = [];
  List<Category> _cats = [];
  int _page = 1;
  int _totalPages = 1;
  int _total = 0;
  bool _loading = false;
  bool _again = false;
  String? _error;
  int? _cat;
  late String _sort;

  @override
  void initState() {
    super.initState();
    _cat = widget.initialCategory;
    _sort = _sorts.containsKey(widget.initialSort) ? widget.initialSort : 'newest';
    _q = TextEditingController(text: widget.initialSearch ?? '');
    _scroll.addListener(_onScroll);
    _loadCategories();
    _load(reset: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _q.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    if (pos.pixels > pos.maxScrollExtent - 400 && !_loading && _error == null && _page <= _totalPages) {
      _load();
    }
  }

  Future<void> _loadCategories() async {
    final api = context.read<StoreApi>();
    try {
      final cats = await api.categories();
      if (mounted) setState(() => _cats = cats.where((c) => c.parent == 0).toList());
    } catch (_) {}
  }

  Future<void> _load({bool reset = false}) async {
    if (_loading) {
      if (reset) _again = true;
      return;
    }
    if (reset) {
      _page = 1;
      _totalPages = 1;
    } else if (_page > _totalPages) {
      return;
    }
    final api = context.read<StoreApi>();
    final s = _sorts[_sort]!;
    setState(() {
      _loading = true;
      _error = null;
      if (reset) _items.clear();
    });
    try {
      final res = await api.products(
        page: _page,
        perPage: 20,
        search: _q.text,
        category: _cat,
        orderby: s[1],
        order: s[2],
        onSale: widget.onSale,
      );
      if (!mounted) return;
      setState(() {
        _items.addAll(res.items);
        _totalPages = res.totalPages;
        _total = res.total;
        _page++;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
    if (_again && mounted) {
      _again = false;
      _load(reset: true);
    }
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppColors.navy,
        backgroundColor: Colors.white,
        side: const BorderSide(color: AppColors.border),
        labelStyle: TextStyle(color: selected ? Colors.white : AppColors.ink, fontWeight: FontWeight.w600, fontSize: 13),
        onSelected: (_) => onTap(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<LangState>(); // re-translate labels when the language is switched
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isTab,
        titleSpacing: widget.isTab ? 16 : 0,
        title: TextField(
          controller: _q,
          autofocus: widget.autofocus,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _load(reset: true),
          decoration: InputDecoration(
            hintText: t('Search for products...'),
            isDense: true,
            filled: true,
            fillColor: AppColors.bg,
            prefixIcon: const Icon(Icons.search, size: 20),
            suffixIcon: _q.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () {
                      _q.clear();
                      _load(reset: true);
                    },
                  ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
            contentPadding: const EdgeInsets.symmetric(vertical: 10),
          ),
          onChanged: (_) => setState(() {}),
        ),
      ),
      body: Column(
        children: [
          if (widget.title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(widget.title!, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink)),
              ),
            ),
          SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 4),
              children: [
                _chip(t('All'), _cat == null, () {
                  _cat = null;
                  _load(reset: true);
                }),
                for (final c in _cats)
                  _chip(c.name, _cat == c.id, () {
                    _cat = c.id;
                    _load(reset: true);
                  }),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(_items.isEmpty ? '' : '$_total ${t('products')}', style: const TextStyle(fontSize: 13, color: AppColors.muted, fontWeight: FontWeight.w600)),
                ),
                PopupMenuButton<String>(
                  initialValue: _sort,
                  onSelected: (v) {
                    _sort = v;
                    _load(reset: true);
                  },
                  itemBuilder: (c) => [
                    for (final e in _sorts.entries) PopupMenuItem<String>(value: e.key, child: Text(t(e.value[0]))),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.swap_vert, size: 18, color: AppColors.navy),
                        const SizedBox(width: 4),
                        Text('${t('Sort')}: ${t(_sorts[_sort]![0])}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.navy)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _buildList()),
        ],
      ),
    );
  }

  Widget _buildList() {
    if (_items.isEmpty && _loading) {
      return LayoutBuilder(builder: (context, cons) {
        final w = (cons.maxWidth - 36) / 2;
        return GridView.count(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: w / (w + 150),
          physics: const NeverScrollableScrollPhysics(),
          children: List<Widget>.generate(6, (_) => const ProductCardSkeleton()),
        );
      });
    }
    if (_items.isEmpty && _error != null) {
      return StateMessage(message: _error!, onRetry: () => _load(reset: true));
    }
    if (_items.isEmpty) {
      return StateMessage(message: t('No products found'), icon: Icons.search_off);
    }
    return LayoutBuilder(
      builder: (context, cons) {
        final cardWidth = (cons.maxWidth - 12 * 3) / 2;
        return RefreshIndicator(
          color: AppColors.navy,
          onRefresh: () => _load(reset: true),
          child: CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                sliver: SliverGrid(
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: cardWidth + 150,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (c, i) => ProductCard(product: _items[i]),
                    childCount: _items.length,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _loading
                    ? const Padding(
                        padding: EdgeInsets.all(18),
                        child: Center(child: CircularProgressIndicator(color: AppColors.navy, strokeWidth: 3)),
                      )
                    : (_error != null
                        ? Padding(
                            padding: const EdgeInsets.all(12),
                            child: TextButton(onPressed: _load, child: Text(t('Retry'))),
                          )
                        : const SizedBox(height: 24)),
              ),
            ],
          ),
        );
      },
    );
  }
}
