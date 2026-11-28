import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../config.dart';
import '../lang.dart';
import '../models.dart';
import '../util.dart';

void toast(BuildContext context, String message) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(message),
    duration: const Duration(seconds: 4),
    behavior: SnackBarBehavior.floating,
  ));
}

class NetImage extends StatelessWidget {
  const NetImage({super.key, this.url, this.fit = BoxFit.cover, this.cacheWidth = 600});
  final String? url;
  final BoxFit fit;

  /// Decode width in pixels: smaller = faster and less memory.
  final int cacheWidth;

  @override
  Widget build(BuildContext context) {
    const bg = Color(0xFFEFF2F7);
    if (url == null || url!.isEmpty) {
      return const ColoredBox(color: bg, child: Center(child: Icon(Icons.image_outlined, color: AppColors.oldPrice)));
    }
    return CachedNetworkImage(
      imageUrl: url!,
      fit: fit,
      memCacheWidth: cacheWidth,
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (c, u) => const ColoredBox(color: bg),
      errorWidget: (c, u, e) => const ColoredBox(color: bg, child: Center(child: Icon(Icons.broken_image_outlined, color: AppColors.oldPrice))),
    );
  }
}

class SaleBadge extends StatelessWidget {
  const SaleBadge({super.key, required this.percent});
  final int percent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.sale,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text('-$percent%', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}

class PriceView extends StatelessWidget {
  const PriceView({super.key, required this.product, this.size = 15});
  final Product product;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final main = (p.isVariable && p.hasPriceRange && !p.onSale)
        ? '${money(p.minPrice!, p.symbol)} - ${money(p.maxPrice!, p.symbol)}'
        : money(p.price, p.symbol);
    final showOld = p.onSale && p.regularPrice > p.price;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 6,
      children: [
        Text(main, style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: AppColors.price)),
        if (showOld)
          Text(
            money(p.regularPrice, p.symbol),
            style: TextStyle(fontSize: size - 3, color: AppColors.oldPrice, decoration: TextDecoration.lineThrough),
          ),
      ],
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.onViewAll});
  final String title;
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 8, 10),
      child: Row(
        children: [
          Container(width: 4, height: 20, decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(2))),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink))),
          if (onViewAll != null)
            TextButton(
              onPressed: onViewAll,
              child: Text(t('View All'), style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
    );
  }
}

class StateMessage extends StatelessWidget {
  const StateMessage({super.key, required this.message, this.onRetry, this.icon = Icons.cloud_off_outlined, this.actionLabel});
  final String message;
  final VoidCallback? onRetry;
  final IconData icon;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: AppColors.oldPrice),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 15)),
            if (onRetry != null) ...[
              const SizedBox(height: 14),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.navy, foregroundColor: Colors.white, elevation: 0),
                onPressed: onRetry,
                child: Text(actionLabel ?? t('Retry')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
