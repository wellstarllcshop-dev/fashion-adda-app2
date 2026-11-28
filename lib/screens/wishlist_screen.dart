import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../lang.dart';
import '../models.dart';
import '../state/wishlist_state.dart';
import '../store_api.dart';
import '../widgets/common.dart';
import '../widgets/product_card.dart';
import '../widgets/skeleton.dart';

class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  List<Product> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final api = context.read<StoreApi>();
    final ids = context.read<WishlistState>().ids;
    final items = await api.productsByIds(ids);
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final wish = context.watch<WishlistState>();
    context.watch<LangState>();
    final visible = _items.where((p) => wish.has(p.id)).toList();

    Widget body;
    if (_loading) {
      body = LayoutBuilder(builder: (context, cons) {
        final w = (cons.maxWidth - 36) / 2;
        return GridView.count(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: w / (w + 150),
          physics: const NeverScrollableScrollPhysics(),
          children: List<Widget>.generate(4, (_) => const ProductCardSkeleton()),
        );
      });
    } else if (visible.isEmpty) {
      body = StateMessage(message: t('Your wishlist is empty'), icon: Icons.favorite_border);
    } else {
      body = LayoutBuilder(builder: (context, cons) {
        final w = (cons.maxWidth - 36) / 2;
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, mainAxisExtent: w + 150),
          itemCount: visible.length,
          itemBuilder: (c, i) => ProductCard(product: visible[i]),
        );
      });
    }

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: Text(t('My Wishlist'))),
      body: body,
    );
  }
}
