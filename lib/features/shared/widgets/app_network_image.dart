import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import 'skeleton_box.dart';

class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius = AppRadii.sm,
    this.placeholderIcon = Icons.devices_other_outlined,
    this.semanticLabel,
  });

  final String? imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final double borderRadius;
  final IconData placeholderIcon;
  final String? semanticLabel;

  bool get _isRemoteUrl {
    final trimmed = imageUrl?.trim() ?? '';
    return trimmed.startsWith('https://') || trimmed.startsWith('http://');
  }

  bool get _isAssetPath {
    final trimmed = imageUrl?.trim() ?? '';
    return trimmed.startsWith('assets/');
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = imageUrl?.trim() ?? '';

    Widget content;
    if (trimmed.isEmpty || trimmed.startsWith('local-upload://')) {
      content = _PlaceholderFrame(
        icon: trimmed.startsWith('local-upload://')
            ? Icons.check_circle_outline
            : placeholderIcon,
        label: trimmed.startsWith('local-upload://') ? 'Attached' : null,
      );
    } else if (_isAssetPath) {
      content = Image.asset(
        trimmed,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, _, _) => _PlaceholderFrame(icon: placeholderIcon),
      );
    } else if (_isRemoteUrl) {
      content = CachedNetworkImage(
        imageUrl: trimmed,
        width: width,
        height: height,
        fit: fit,
        placeholder: (context, url) => const SkeletonBox(
          width: double.infinity,
          height: double.infinity,
          borderRadius: 0,
        ),
        errorWidget: (context, url, error) =>
            _PlaceholderFrame(icon: placeholderIcon),
      );
    } else {
      content = _PlaceholderFrame(icon: placeholderIcon);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: width,
        height: height,
        child: Semantics(
          label: semanticLabel,
          image: true,
          child: content,
        ),
      ),
    );
  }
}

class _PlaceholderFrame extends StatelessWidget {
  const _PlaceholderFrame({
    required this.icon,
    this.label,
  });

  final IconData icon;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.surfaceLow,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            icon,
            size: 28,
            color: AppColors.outline,
          ),
          if (label != null) ...<Widget>[
            const SizedBox(height: AppSpacing.xs),
            Text(
              label!,
              style: Theme.of(context).textTheme.labelSmall,
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}
