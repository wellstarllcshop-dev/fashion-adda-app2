import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../lang.dart';
import '../models.dart';
import '../state/site_state.dart';
import '../state/wishlist_state.dart';
import '../store_api.dart';
import '../widgets/banner_carousel.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import '../widgets/skeleton.dart';
import 'shop_screen.dart';
import 'web_screen.dart';

class LangToggle extends StatelessWidget {
  const LangToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final bn = LangState.bn;
    Widget pill(String text, bool on, bool toBangla) {
      return GestureDetector(
        onTap: () => context.read<LangState>().setBangla(toBangla),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: on ? AppColors.navy : Colors.transparent, borderRadius: BorderRadius.circular(20)),
          child: Text(text, style: TextStyle(color: on ? Colors.white : AppColors.muted, fontWeight: FontWeight.w700, fontSize: 12)),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: AppColors.border)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [pill('বাংলা', bn, true), pill('EN', !bn, false)]),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Category> _cats = [];
  List<Product> _sale = [];
  List<Product> _latest = [];
  List<Product> _top = [];
  List<Product> _recent = [];
  bool _loading = true;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final api = context.read<StoreApi>();
    final c = api.peekCategories();
    if (c != null) _cats = c.where((x) => x.parent == 0).toList();
    _sale = api.peekProducts(onSale: true, perPage: 10) ?? _sale;
    _latest = api.peekProducts(perPage: 10) ?? _latest;
    _top = api.peekProducts(orderby: 'rating', order: 'desc', perPage: 10) ?? _top;
    _load(first: true);
  }

  Future<T?> _safe<T>(Future<T> f) async {
    try {
      return await f;
    } catch (_) {
      return null;
    }
  }

  Future<void> _load({bool first = false}) async {
    final api = context.read<StoreApi>();
    final site = context.read<SiteState>();
    setState(() {
      _loading = true;
      _failed = false;
    });
    if (!first) site.load(); // the first load was already started in main()
    final fCats = _safe(api.categories());
    final fSale = _safe(api.products(onSale: true, perPage: 10));
    final fLatest = _safe(api.products(perPage: 10));
    final fTop = _safe(api.products(orderby: 'rating', order: 'desc', perPage: 10));
    final fRecent = _safe(api.productsByIds(context.read<RecentState>().ids));
    final cats = await fCats;
    final sale = await fSale;
    final latest = await fLatest;
    final top = await fTop;
    final recent = await fRecent;
    if (!mounted) return;
    setState(() {
      if (cats != null) _cats = cats.where((c) => c.parent == 0).toList();
      _sale = sale?.items ?? _sale;
      _latest = latest?.items ?? _latest;
      _top = top?.items ?? _top;
      _recent = recent ?? _recent;
      _failed = cats == null && latest == null && _latest.isEmpty && _cats.isEmpty;
      _loading = false;
    });
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  void _bannerTap(BannerItem b) {
    final url = b.link;
    if (url.isEmpty || url.contains('/shop')) {
      _push(ShopScreen(title: t('Shop')));
      return;
    }
    _push(WebScreen(title: b.title.isEmpty ? AppConfig.baseUrl.replaceAll('https://', '') : b.title, url: url));
  }

  Widget _searchBar() {
    return GestureDetector(
      onTap: () => _push(const ShopScreen(autofocus: true)),
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
        height: 48,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const SizedBox(width: 16),
            Expanded(child: Text(t('Search for products...'), style: const TextStyle(color: AppColors.muted, fontSize: 14))),
            Container(
              width: 52,
              height: 48,
              decoration: const BoxDecoration(
                color: AppColors.navy,
                borderRadius: BorderRadius.only(topRight: Radius.circular(26), bottomRight: Radius.circular(26)),
              ),
              child: const Icon(Icons.search, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _trustItem(IconData icon, String title, String sub) {
    return Expanded(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: const Color(0xFFEEF2FA), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 20, color: AppColors.navy),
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

  Widget _trustBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 14, 14, 0),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.navy),
      ),
      child: Row(
        children: [
          _trustItem(Icons.local_shipping_outlined, t('Fast Delivery'), t('All Over Bangladesh')),
          Container(width: 1, height: 30, color: AppColors.border),
          _trustItem(Icons.headset_mic_outlined, t('24/7 Support'), t('Always Here')),
        ],
      ),
    );
  }

  Widget _categories() {
    return SizedBox(
      height: 122,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: _cats.length,
        separatorBuilder: (c, i) => const SizedBox(width: 14),
        itemBuilder: (c, i) {
          final cat = _cats[i];
          return GestureDetector(
            onTap: () => _push(ShopScreen(initialCategory: cat.id, title: cat.name)),
            child: SizedBox(
              width: 76,
              child: Column(
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: AppColors.border, width: 2)),
                    child: ClipOval(
                      child: cat.image.isNotEmpty
                          ? NetImage(url: cat.image, cacheWidth: 220)
                          : Container(
                              color: const Color(0xFFEEF2FA),
                              alignment: Alignment.center,
                              child: Text(
                                cat.name.isEmpty ? '' : String.fromCharCode(cat.name.runes.first).toUpperCase(),
                                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.navy),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(cat.name, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.ink, height: 1.2)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _productRow(List<Product> items) => ProductRow(items: items);

  IconData _menuIcon(String title) {
    final s = title.toLowerCase();
    if (s.contains('hot')) return Icons.local_fire_department_outlined;
    if (s.contains('flash')) return Icons.bolt;
    if (s.contains('become')) return Icons.add_business_outlined;
    if (s.contains('seller') || s.contains('vendor') || s.contains('store')) return Icons.storefront_outlined;
    if (s.contains('track')) return Icons.local_shipping_outlined;
    if (s.contains('contact')) return Icons.support_agent_outlined;
    if (s.contains('about')) return Icons.info_outline;
    return Icons.arrow_outward;
  }

  /// Quick links = the same main menu as the website (Hot Deals, Flash Sell, Our Sellers ...).
  Widget _explore(SiteConfig site) {
    final items = site.menu.where((m) {
      final s = m.title.toLowerCase().trim();
      return s != 'home' && s != 'shop';
    }).toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        itemCount: items.length,
        separatorBuilder: (c, i) => const SizedBox(width: 8),
        itemBuilder: (c, i) {
          final m = items[i];
          final hot = m.title.toLowerCase().contains('hot');
          return GestureDetector(
            onTap: () => hot ? _push(ShopScreen(title: m.title, onSale: true)) : _push(WebScreen(title: m.title, url: m.url)),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), border: Border.all(color: AppColors.border)),
              child: Row(
                children: [
                  Icon(_menuIcon(m.title), size: 18, color: AppColors.navy),
                  const SizedBox(width: 6),
                  Text(m.title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final site = context.watch<SiteState>().config;
    context.watch<LangState>();
    final banners = site.banners.isNotEmpty
        ? site.banners
        : [BannerItem(image: '', link: '', title: 'Fashion Adda BD', sub: t('Shop Smart, Live Stylish'), button: t('Shop Now'))];

    Widget content;
    if (_loading && _latest.isEmpty && _cats.isEmpty) {
      content = const HomeSkeleton();
    } else if (_failed) {
      content = Padding(padding: const EdgeInsets.only(top: 60), child: StateMessage(message: t('Could not load products. Check your internet connection.'), onRetry: _load));
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_cats.isNotEmpty) ...[
            SectionHeader(title: t('Categories'), onViewAll: () => _push(ShopScreen(title: t('Shop')))),
            _categories(),
          ],
          if (_sale.isNotEmpty) ...[
            SectionHeader(title: t('Flash Sale'), onViewAll: () => _push(ShopScreen(title: t('Flash Sale'), onSale: true))),
            _productRow(_sale),
          ],
          if (_recent.isNotEmpty) ...[
            SectionHeader(title: t('Recently Viewed')),
            _productRow(_recent),
          ],
          if (_latest.isNotEmpty) ...[
            SectionHeader(title: t('New Arrivals'), onViewAll: () => _push(ShopScreen(title: t('New Arrivals')))),
            _productRow(_latest),
          ],
          if (_top.isNotEmpty) ...[
            SectionHeader(title: t('Top Rated'), onViewAll: () => _push(ShopScreen(title: t('Top Rated'), initialSort: 'rating'))),
            _productRow(_top),
          ],
          const SizedBox(height: 24),
        ],
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.navy,
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: site.logo.isNotEmpty
                          ? SizedBox(height: 36, child: Align(alignment: Alignment.centerLeft, child: NetImage(url: site.logo, fit: BoxFit.contain)))
                          : const Text('FashionAddaBD', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: AppColors.navy, letterSpacing: -0.5)),
                    ),
                    const LangToggle(),
                  ],
                ),
              ),
              _searchBar(),
              BannerCarousel(banners: banners, onTap: _bannerTap),
              _explore(site),
              _trustBar(),
              content,
            ],
          ),
        ),
      ),
    );
  }
}
