import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'ios_motion.dart';

class PrecisionCard extends StatelessWidget {
  const PrecisionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.backgroundColor = AppColors.surfaceCard,
    this.borderColor = AppColors.outlineVariant,
    this.borderRadius = AppRadii.card,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color backgroundColor;
  final Color borderColor;
  final double borderRadius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(borderRadius),
      side: BorderSide(color: borderColor, width: 1),
    );

    final card = Material(
      color: backgroundColor,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );

    if (onTap == null) {
      return card;
    }

    return IosPressable(
      onTap: onTap,
      haptic: true,
      child: card,
    );
  }
}

class PrecisionBadge extends StatelessWidget {
  const PrecisionBadge({
    super.key,
    required this.label,
    this.backgroundColor = AppColors.secondaryContainer,
    this.textColor = AppColors.onSecondaryContainer,
    this.useMono = false,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;
  final bool useMono;

  @override
  Widget build(BuildContext context) {
    final style = useMono
        ? AppTheme.monoStyle(
            fontSize: 11,
            lineHeight: 14,
            color: textColor,
          )
        : Theme.of(context).textTheme.labelSmall?.copyWith(color: textColor);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppRadii.sm),
      ),
      child: Text(
        label,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
