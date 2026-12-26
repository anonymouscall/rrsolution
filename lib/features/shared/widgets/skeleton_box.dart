import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class SkeletonBox extends StatefulWidget {
  const SkeletonBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius = AppRadii.card,
  });

  final double? width;
  final double? height;
  final double borderRadius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: AppColors.surfaceLow,
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final slide = -1.5 + (_controller.value * 3.0);
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(slide - 0.8, 0),
              end: Alignment(slide + 0.8, 0),
              colors: const <Color>[
                AppColors.surfaceLow,
                AppColors.surfaceHigh,
                AppColors.surfaceLow,
              ],
              stops: const <double>[0.1, 0.5, 0.9],
            ),
          ),
        );
      },
    );
  }
}

class ProductGridSkeleton extends StatelessWidget {
  const ProductGridSkeleton({
    super.key,
    this.crossAxisCount = 2,
    this.itemCount = 4,
  });

  final int crossAxisCount;
  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: AppSpacing.md,
        mainAxisSpacing: AppSpacing.md,
        childAspectRatio: 0.68,
      ),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        return Container(
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: AppColors.outlineVariant),
          ),
          padding: const EdgeInsets.all(AppSpacing.md),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: SkeletonBox(
                  width: double.infinity,
                  borderRadius: AppRadii.sm,
                ),
              ),
              SizedBox(height: AppSpacing.sm),
              SkeletonBox(width: 64, height: 12),
              SizedBox(height: AppSpacing.xs),
              SkeletonBox(width: double.infinity, height: 16),
              SizedBox(height: AppSpacing.xs),
              SkeletonBox(width: 110, height: 14),
              SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  SkeletonBox(width: 68, height: 20),
                  SkeletonBox(width: 56, height: 32),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class OrderListSkeleton extends StatelessWidget {
  const OrderListSkeleton({super.key, this.itemCount = 3});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: itemCount,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) {
        return Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.surfaceCard,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  SkeletonBox(width: 110, height: 16),
                  SkeletonBox(width: 84, height: 22, borderRadius: AppRadii.sm),
                ],
              ),
              SizedBox(height: AppSpacing.md),
              SkeletonBox(width: double.infinity, height: 18),
              SizedBox(height: AppSpacing.xs),
              SkeletonBox(width: 160, height: 14),
              SizedBox(height: AppSpacing.md),
              SkeletonBox(width: double.infinity, height: 8, borderRadius: AppRadii.pill),
            ],
          ),
        );
      },
    );
  }
}
