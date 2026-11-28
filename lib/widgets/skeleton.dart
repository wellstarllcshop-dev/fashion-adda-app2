import 'package:flutter/material.dart';

import '../config.dart';

/// Pulsing grey placeholder shown while data loads (feels much faster than a spinner).
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height, this.radius = 10});
  final double? width;
  final double? height;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: Color.lerp(const Color(0xFFE3E8F0), const Color(0xFFF4F6FA), _c.value),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

class ProductCardSkeleton extends StatelessWidget {
  const ProductCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.border)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AspectRatio(aspectRatio: 1, child: Skeleton(radius: 0)),
          const Padding(padding: EdgeInsets.fromLTRB(10, 12, 10, 0), child: Skeleton(height: 12)),
          const Padding(padding: EdgeInsets.fromLTRB(10, 8, 60, 0), child: Skeleton(height: 12)),
          const Padding(padding: EdgeInsets.fromLTRB(10, 14, 10, 0), child: Skeleton(width: 70, height: 16)),
        ],
      ),
    );
  }
}

class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(padding: EdgeInsets.fromLTRB(16, 22, 16, 10), child: Skeleton(width: 120, height: 18)),
        SizedBox(
          height: 100,
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: [
              for (var i = 0; i < 5; i++)
                const Padding(
                  padding: EdgeInsets.only(right: 14),
                  child: Column(children: [Skeleton(width: 68, height: 68, radius: 34), SizedBox(height: 8), Skeleton(width: 50, height: 10)]),
                ),
            ],
          ),
        ),
        const Padding(padding: EdgeInsets.fromLTRB(16, 22, 16, 10), child: Skeleton(width: 120, height: 18)),
        SizedBox(
          height: 312,
          child: ListView(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: [
              for (var i = 0; i < 3; i++) const Padding(padding: EdgeInsets.only(right: 12), child: SizedBox(width: 162, child: ProductCardSkeleton())),
            ],
          ),
        ),
      ],
    );
  }
}
