import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../lang.dart';
import '../models.dart';
import '../state/cart_state.dart';
import '../state/wishlist_state.dart';
import '../store_api.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import 'web_screen.dart';

class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key, required this.product});
  final Product product;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  late Product _p;
  final Map<String, String> _sel = {}; // WooCommerce attribute name -> term slug
  final PageController _pager = PageController();
  String? _fabmColor;
  String? _fabmSize;
  Variation? _matched;
  Product? _variationProduct;
  int _qty = 1;
  int _image = 0;
  bool _expand = false;
  bool _busy = false;
  List<Product> _related = [];

  @override
  void initState() {
    super.initState();
    _p = widget.product;
    _refresh();
    _loadRelated();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<RecentState>().add(_p.id);
    });
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final api = context.read<StoreApi>();
    try {
      final fresh = await api.product(_p.id);
      if (mounted) setState(() => _p = fresh);
    } catch (_) {}
  }

  Future<void> _loadRelated() async {
    if (_p.categoryIds.isEmpty) return;
    final api = context.read<StoreApi>();
    try {
      final res = await api.products(category: _p.categoryIds.first, perPage: 10);
      if (mounted) setState(() => _related = res.items.where((x) => x.id != _p.id).take(8).toList());
    } catch (_) {}
  }

  void _openZoom(String url) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(minScale: 1, maxScale: 4, child: Center(child: NetImage(url: url, fit: BoxFit.contain, cacheWidth: 1600))),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: SafeArea(child: IconButton(icon: const Icon(Icons.close, color: Colors.white, size: 28), onPressed: () => Navigator.of(ctx).pop())),
            ),
          ],
        ),
      ),
    );
  }

  Widget _perk(IconData icon, String title, String sub) {
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: const Color(0xFFEEF2FA), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 19, color: AppColors.navy),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: AppColors.ink)),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<ProductAttribute> get _variationAttributes => _p.attributes.where((a) => a.forVariations).toList();

  void _select(ProductAttribute attr, AttributeTerm term) {
    setState(() {
      _sel[attr.name] = term.slug;
      _updateMatch();
    });
    _loadVariation();
  }

  void _updateMatch() {
    _matched = null;
    _variationProduct = null;
    final attrs = _variationAttributes;
    if (attrs.isEmpty || attrs.any((a) => !_sel.containsKey(a.name))) return;
    for (final v in _p.variations) {
      var ok = true;
      for (final a in attrs) {
        final want = (_sel[a.name] ?? '').toLowerCase();
        final have = v.attrs[a.name.toLowerCase()];
        if (have != null && have.isNotEmpty && have != want) {
          ok = false;
          break;
        }
      }
      if (ok) {
        _matched = v;
        break;
      }
    }
  }

  Future<void> _loadVariation() async {
    final m = _matched;
    if (m == null) return;
    final api = context.read<StoreApi>();
    try {
      final vp = await api.product(m.id, options: false);
      if (mounted && _matched?.id == m.id) setState(() => _variationProduct = vp);
    } catch (_) {}
  }

  Future<bool> _addToCart() async {
    final p = _p;
    var id = p.id;
    List<Map<String, String>>? variation;
    if (p.isVariable && _variationAttributes.isNotEmpty) {
      final m = _matched;
      if (m == null) {
        toast(context, t('Please select all options'));
        return false;
      }
      id = m.id;
      variation = _variationAttributes.map((a) => {'attribute': a.name, 'value': _sel[a.name] ?? ''}).toList();
    }
    if (_p.fabmColors.isNotEmpty && (_fabmColor == null || _fabmColor!.isEmpty)) {
      toast(context, t('Please select all options')); return false;
    }
    if (_p.fabmSizes.isNotEmpty && (_fabmSize == null || _fabmSize!.isEmpty)) {
      toast(context, t('Please select all options')); return false;
    }
    final cart = context.read<CartState>();
    setState(() => _busy = true);
    final err = await cart.add(id, _qty, variation: variation, fabmColor: _fabmColor, fabmSize: _fabmSize);
    if (!mounted) return false;
    setState(() => _busy = false);
    toast(context, err ?? t('Added to cart'));
    return err == null;
  }

  Future<void> _buyNow() async {
    final ok = await _addToCart();
    if (!ok || !mounted) return;
    final url = context.read<CartState>().checkoutUrl();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WebScreen(title: t('Checkout'), url: url)));
  }

  @override
  Widget build(BuildContext context) {
    final shown = _variationProduct ?? _p;
    final wish = context.watch<WishlistState>();
    final images = (_fabmColor != null && _p.fabmColors.any((c) => c.name == _fabmColor && c.image.isNotEmpty))
        ? [_p.fabmColors.firstWhere((c) => c.name == _fabmColor).image, ..._p.images.where((u) => u != _p.fabmColors.firstWhere((c) => c.name == _fabmColor).image)]
        : _p.images;
    final inStock = shown.inStock;
    final desc = _p.description.isNotEmpty ? _p.description : _p.shortDescription;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: Text(_p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16)),
        actions: [
          IconButton(
            tooltip: t('Wishlist'),
            icon: Icon(wish.has(_p.id) ? Icons.favorite : Icons.favorite_border, color: wish.has(_p.id) ? AppColors.sale : null),
            onPressed: () => wish.toggle(_p.id),
          ),
          IconButton(
            tooltip: t('Copy link'),
            icon: const Icon(Icons.link),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _p.permalink));
              toast(context, t('Link copied'));
            },
          ),
          IconButton(
            tooltip: t('Open on website'),
            icon: const Icon(Icons.open_in_new),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => WebScreen(title: _p.name, url: _p.permalink)),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          AspectRatio(
            aspectRatio: 1,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (images.isEmpty)
                  const NetImage(url: null)
                else
                  PageView.builder(
                    controller: _pager,
                    itemCount: images.length,
                    onPageChanged: (i) => setState(() => _image = i),
                    itemBuilder: (c, i) => GestureDetector(onTap: () => _openZoom(images[i]), child: NetImage(url: images[i], fit: BoxFit.contain, cacheWidth: 1100)),
                  ),
                if (_p.discountPercent > 0) Positioned(left: 14, top: 14, child: SaleBadge(percent: _p.discountPercent)),
                if (images.length > 1)
                  Positioned(
                    left: 14,
                    bottom: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(color: const Color(0x99172554), borderRadius: BorderRadius.circular(12)),
                      child: Text('${_image + 1}/${images.length}', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                    ),
                  ),
              ],
            ),
          ),
          if (images.length > 1)
            SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                itemCount: images.length,
                separatorBuilder: (c, i) => const SizedBox(width: 8),
                itemBuilder: (c, i) => GestureDetector(
                  onTap: () {
                    if (_pager.hasClients) _pager.animateToPage(i, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
                  },
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: i == _image ? AppColors.navy : AppColors.border, width: i == _image ? 2 : 1),
                    ),
                    child: ClipRRect(borderRadius: BorderRadius.circular(8), child: NetImage(url: images[i], cacheWidth: 160)),
                  ),
                ),
              ),
            ),
          Container(
            margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_p.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, height: 1.25, color: AppColors.ink)),
                if (_p.categoryNames.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(_p.categoryNames.join(', '), style: const TextStyle(color: AppColors.navyLight, fontWeight: FontWeight.w600, fontSize: 13)),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Flexible(child: PriceView(product: shown, size: 24)),
                    if (shown.discountPercent > 0) ...[
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: const Color(0x1AB61438), borderRadius: BorderRadius.circular(8)),
                        child: Text('${shown.discountPercent}% ${t('OFF')}', style: const TextStyle(color: AppColors.sale, fontWeight: FontWeight.w800, fontSize: 12)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (_p.reviewCount > 0)
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.star_rounded, size: 18, color: AppColors.gold),
                        const SizedBox(width: 2),
                        Text('${_p.rating.toStringAsFixed(1)} (${_p.reviewCount} ${t('Reviews')})', style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                      ]),
                    Text(inStock ? t('In stock') : t('Out of stock'),
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: inStock ? const Color(0xFF15803D) : AppColors.sale)),
                    if (_p.sku.isNotEmpty) Text('SKU: ${_p.sku}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  ],
                ),
                if (_p.fabmColors.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('${t('Color')}: ${_fabmColor ?? t('Select')}', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 10, runSpacing: 10, children: [
                    for (final c in _p.fabmColors)
                      GestureDetector(
                        onTap: () {
                          setState(() { _fabmColor = c.name; _image = 0; });
                          if (_pager.hasClients) _pager.jumpToPage(0); // show the colour's own photo first
                        },
                        child: Container(
                          width: 42, height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _hexColor(c.hex),
                            border: Border.all(color: _fabmColor == c.name ? AppColors.navy : AppColors.border, width: _fabmColor == c.name ? 3 : 1),
                            image: c.image.isNotEmpty ? DecorationImage(image: NetworkImage(c.image), fit: BoxFit.cover) : null,
                          ),
                          child: _fabmColor == c.name ? const Icon(Icons.check, color: Colors.white, size: 19) : null,
                        ),
                      ),
                  ]),
                ],
                if (_p.fabmSizes.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('${t('Size')}: ${_fabmSize ?? t('Select')}', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final size in _p.fabmSizes)
                      ChoiceChip(label: Text(size), selected: _fabmSize == size,
                        onSelected: (_) => setState(() => _fabmSize = size),
                        selectedColor: AppColors.navy, backgroundColor: Colors.white,
                        labelStyle: TextStyle(color: _fabmSize == size ? Colors.white : AppColors.ink, fontWeight: FontWeight.w600)),
                  ]),
                ],
                for (final a in _variationAttributes) ...[
                  const SizedBox(height: 16),
                  Text.rich(TextSpan(children: [
                    TextSpan(text: '${a.name}: ', style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.muted)),
                    TextSpan(text: _selectedName(a), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                  ])),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final term in a.terms)
                        ChoiceChip(
                          label: Text(term.name),
                          selected: _sel[a.name] == term.slug,
                          showCheckmark: false,
                          selectedColor: AppColors.navy,
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: AppColors.border),
                          labelStyle: TextStyle(
                            color: _sel[a.name] == term.slug ? Colors.white : AppColors.ink,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) => _select(a, term),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(t('Quantity'), style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.muted)),
                    const Spacer(),
                    _Stepper(
                      value: _qty,
                      onChanged: (v) => setState(() => _qty = v),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (desc.isNotEmpty)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t('Description'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink)),
                  const SizedBox(height: 8),
                  Text(
                    desc,
                    maxLines: _expand ? null : 6,
                    overflow: _expand ? TextOverflow.visible : TextOverflow.ellipsis,
                    style: const TextStyle(height: 1.45, color: Color(0xFF334155)),
                  ),
                  if (desc.length > 240)
                    TextButton(
                      onPressed: () => setState(() => _expand = !_expand),
                      child: Text(_expand ? t('Show less') : t('Read more'), style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700)),
                    ),
                ],
              ),
            ),
          Container(
            margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.border)),
            child: Row(
              children: [
                _perk(Icons.local_shipping_outlined, t('Fast Delivery'), t('All Over Bangladesh')),
                Container(width: 1, height: 30, color: AppColors.border),
                _perk(Icons.headset_mic_outlined, t('24/7 Support'), t('Always Here')),
              ],
            ),
          ),
          if (_related.isNotEmpty) ...[
            SectionHeader(title: t('You May Also Like')),
            ProductRow(items: _related),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.border))),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.atc,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.border,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    onPressed: (_busy || !inStock) ? null : _addToCart,
                    child: _busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(t('ADD TO BAG')),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.navy,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: AppColors.border,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                    onPressed: (_busy || !inStock) ? null : _buyNow,
                    child: Text(t('Buy now')),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _selectedName(ProductAttribute a) {
    final slug = _sel[a.name];
    if (slug == null) return '-';
    for (final term in a.terms) {
      if (term.slug == slug) return term.name;
    }
    return slug;
  }
}

/// "#abc", "#aabbcc" -> Color (3-digit hex is allowed by the website, so expand it).
Color _hexColor(String hex) {
  var h = hex.replaceFirst('#', '').trim();
  if (h.length == 3) h = h.split('').map((ch) => '$ch$ch').join();
  final v = h.length == 6 ? int.tryParse(h, radix: 16) : null;
  return v == null ? const Color(0xFFCCCCCC) : Color(0xFF000000 | v);
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(10)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.remove, size: 18),
            onPressed: value > 1 ? () => onChanged(value - 1) : null,
          ),
          SizedBox(width: 28, child: Text('$value', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800))),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.add, size: 18),
            onPressed: value < 99 ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}
