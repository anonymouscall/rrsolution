import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'precision_card.dart';

class EmptyErrorState extends StatelessWidget {
  const EmptyErrorState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.isError = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PrecisionCard(
      padding: const EdgeInsets.all(AppSpacing.xl),
      borderColor: isError ? AppColors.error : AppColors.outlineVariant,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: isError
                  ? AppColors.errorContainer
                  : AppColors.secondaryContainer,
              borderRadius: BorderRadius.circular(AppRadii.card),
            ),
            child: Icon(
              icon,
              size: 26,
              color: isError ? AppColors.error : AppColors.secondary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            style: theme.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            message,
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          if (actionLabel != null && onAction != null) ...<Widget>[
            const SizedBox(height: AppSpacing.lg),
            FilledButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
