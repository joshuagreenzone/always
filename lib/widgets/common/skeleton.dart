import 'package:flutter/material.dart';

/// A neutral placeholder shown while content or an action is loading.
class Skeleton extends StatelessWidget {
  const Skeleton({
    super.key,
    this.width,
    this.height = 16,
    this.color,
    this.strokeWidth,
  });
  final double? width;
  final double height;
  final Color? color;
  final double? strokeWidth;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading',
    child: Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: (color ?? const Color(0xFF94A3B8)).withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(8),
      ),
    ),
  );
}

class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key});

  @override
  Widget build(BuildContext context) => ListView.separated(
    padding: const EdgeInsets.all(16),
    itemCount: 5,
    separatorBuilder: (_, _) => const SizedBox(height: 12),
    itemBuilder: (_, _) => Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Skeleton(width: 110, height: 22),
          SizedBox(height: 16),
          Skeleton(width: 190, height: 18),
          SizedBox(height: 12),
          Skeleton(width: 150, height: 12),
        ],
      ),
    ),
  );
}
