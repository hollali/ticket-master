import 'package:flutter/material.dart';
import 'motion.dart';
import 'theme.dart';

/// A softly pulsing placeholder block used while content loads.
class Skeleton extends StatefulWidget {
  final double? width;
  final double height;
  final BorderRadius borderRadius;

  const Skeleton({
    super.key,
    this.width,
    this.height = 16,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
  });

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    if (reduceMotion(context)) {
      return _box(colors.skeletonBase);
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final color = Color.lerp(colors.skeletonBase, colors.skeletonHighlight, _controller.value)!;
        return _box(color);
      },
    );
  }

  Widget _box(Color color) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(color: color, borderRadius: widget.borderRadius),
      );
}

/// Placeholder that mirrors the event card layout.
class EventCardSkeleton extends StatelessWidget {
  const EventCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AspectRatio(aspectRatio: 16 / 9, child: Skeleton(height: double.infinity, borderRadius: BorderRadius.zero)),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Skeleton(width: 180, height: 18),
                SizedBox(height: 10),
                Skeleton(width: 120, height: 12),
                SizedBox(height: 8),
                Skeleton(width: 150, height: 12),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
