import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config.dart';
import '../lang.dart';
import '../models.dart';
import '../screens/product_screen.dart';
import '../state/cart_state.dart';
import '../state/wishlist_state.dart';
import '../store_api.dart';
import 'common.dart';

/// Round heart button (wishlist).
class WishHeart extends StatelessWidget {
  const WishHeart({super.key, required this.id, this.size = 30});
  final int id;
  final double size;

  @override
  Widget build(BuildContext context) {
    final wish = context.watch<WishlistState>();
    final on = wish.has(id);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => wish.toggle(id),
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Color(0x26000000), blurRadius: 4)],
        ),
        child: Icon(on ? Icons.favorite : Icons.favorite_border, size: size * 0.58, color: on ? AppColors.sale : AppColors.muted),
      ),
    );
  }
}

/// Horizontal list of product cards.
class ProductRow extends StatelessWidget {
  const ProductRow({super.key, required this.items});
  final List<Product> items;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 312,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: items.length,
        separatorBuilder: (c, i) => const SizedBox(width: 12),
        itemBuilder: (c, i) => SizedBox(width: 162, child: ProductCard(product: items[i])),
      ),
    );
  }
}

class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product});
  final Product product;

  void _open(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProductScreen(product: product)));
  }

  Future<void> _add(BuildContext context) async {
    final cart = context.read<CartState>();
    final api = context.read<StoreApi>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    // Marketplace Color / Size options are not part of the list data, so check them first.
    // A product that needs a Size / Color must be chosen on the product page.
    try {
      final full = await api.product(product.id);
      if (full.fabmSizes.isNotEmpty || full.fabmColors.isNotEmpty) {
        navigator.push(MaterialPageRoute<void>(builder: (_) => ProductScreen(product: full)));
        return;
      }
    } catch (_) {}
    final err = await cart.add(product.id, 1);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Text(err ?? t('Added to cart')),
      duration: const Duration(seconds: 2),
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = product;
    final needsOptions = p.isVariable;
    final canBuy = p.inStock;
    final label = !canBuy ? t('Out of stock') : (needsOptions ? t('Select options') : t('Add to cart'));
    return GestureDetector(
      onTap: () => _open(context),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
          boxShadow: const [BoxShadow(color: Color(0x0F0B1F45), blurRadius: 8, offset: Offset(0, 2))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NetImage(url: p.images.isNotEmpty ? p.images.first : null, cacheWidth: 500),
                  if (!canBuy)
                    Positioned.fill(
                      child: ColoredBox(
                        color: const Color(0x99FFFFFF),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: const Color(0xCC0F1D35), borderRadius: BorderRadius.circular(12)),
                            child: Text(t('Out of stock'), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                          ),
                        ),
                      ),
                    ),
                  if (p.discountPercent > 0) Positioned(left: 8, top: 8, child: SaleBadge(percent: p.discountPercent)),
                  Positioned(right: 6, top: 6, child: WishHeart(id: p.id)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
              child: Text(
                p.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, height: 1.25, fontWeight: FontWeight.w600, color: AppColors.ink),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 2),
              child: SizedBox(
                height: 16,
                child: p.reviewCount > 0
                    ? Row(children: [
                        const Icon(Icons.star_rounded, size: 14, color: AppColors.gold),
                        const SizedBox(width: 2),
                        Text('${p.rating.toStringAsFixed(1)} (${p.reviewCount})', style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                      ])
                    : null,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
              child: PriceView(product: p, size: 15),
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              child: SizedBox(
                width: double.infinity,
                height: 36,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.navy,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: AppColors.border,
                    elevation: 0,
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  onPressed: !canBuy ? null : (needsOptions ? () => _open(context) : () => _add(context)),
                  child: Text(label),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
