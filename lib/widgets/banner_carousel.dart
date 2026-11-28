import 'dart:async';

import 'package:flutter/material.dart';

import '../config.dart';
import '../models.dart';
import 'common.dart';

/// Auto-playing banner slider with slim prev / next arrows on the left and right edges.
class BannerCarousel extends StatefulWidget {
  const BannerCarousel({super.key, required this.banners, required this.onTap});
  final List<BannerItem> banners;
  final void Function(BannerItem banner) onTap;

  @override
  State<BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<BannerCarousel> {
  final PageController _pc = PageController();
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!_pc.hasClients || widget.banners.length < 2) return;
      _go((_page + 1) % widget.banners.length);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pc.dispose();
    super.dispose();
  }

  void _go(int index) {
    if (!_pc.hasClients) return;
    _pc.animateToPage(index, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
  }

  void _next() => _go((_page + 1) % widget.banners.length);
  void _prev() => _go((_page - 1 + widget.banners.length) % widget.banners.length);

  Widget _arrow(bool left) {
    return Align(
      alignment: left ? Alignment.centerLeft : Alignment.centerRight,
      child: GestureDetector(
        onTap: left ? _prev : _next,
        child: Container(
          width: 22,
          height: 46,
          decoration: BoxDecoration(
            color: const Color(0x800B1F45),
            borderRadius: left
                ? const BorderRadius.only(topRight: Radius.circular(12), bottomRight: Radius.circular(12))
                : const BorderRadius.only(topLeft: Radius.circular(12), bottomLeft: Radius.circular(12)),
          ),
          child: Icon(left ? Icons.chevron_left : Icons.chevron_right, color: Colors.white, size: 22),
        ),
      ),
    );
  }

  Widget _slide(BannerItem b) {
    if (b.image.isNotEmpty) {
      return NetImage(url: b.image, fit: BoxFit.cover, cacheWidth: 1100);
    }
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.navy, AppColors.navyLight], begin: Alignment.topLeft, end: Alignment.bottomRight),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (b.title.isNotEmpty)
            Text(b.title, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800, height: 1.15)),
          if (b.sub.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(b.sub, style: const TextStyle(color: AppColors.gold, fontSize: 15, fontWeight: FontWeight.w700)),
          ],
          if (b.button.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
              child: Text(b.button, style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final banners = widget.banners;
    if (banners.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      child: AspectRatio(
        aspectRatio: 1.7,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            fit: StackFit.expand,
            children: [
              PageView.builder(
                controller: _pc,
                itemCount: banners.length,
                onPageChanged: (i) => setState(() => _page = i),
                itemBuilder: (c, i) => GestureDetector(onTap: () => widget.onTap(banners[i]), child: _slide(banners[i])),
              ),
              if (banners.length > 1) ...[
                _arrow(true),
                _arrow(false),
                Positioned(
                  bottom: 8,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < banners.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _page ? 18 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: i == _page ? Colors.white : const Color(0x99FFFFFF),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
