import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/product.dart';
import '../../data/providers/cart_provider.dart';
import '../../data/providers/products_provider.dart';
import '../shared/widgets/app_network_image.dart';
import '../shared/widgets/empty_error_state.dart';
import '../shared/widgets/ios_motion.dart';
import '../shared/widgets/precision_card.dart';
import '../shared/widgets/skeleton_box.dart';

class ProductDetailScreen extends ConsumerStatefulWidget {
  const ProductDetailScreen({
    super.key,
    required this.productId,
  });

  final String productId;

  @override
  ConsumerState<ProductDetailScreen> createState() =>
      _ProductDetailScreenState();
}

class _ProductDetailScreenState extends ConsumerState<ProductDetailScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final productAsync = ref.watch(productByIdProvider(widget.productId));
    final cartCount = ref.watch(cartTotalItemsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Product Details'),
        leading: IconButton(
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.explore);
            }
          },
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
        ),
        actions: <Widget>[
          IconButton(
            onPressed: () => context.go(AppRoutes.cart),
            tooltip: 'Open Cart',
            icon: cartCount > 0
                ? Badge.count(
                    count: cartCount,
                    backgroundColor: AppColors.primary,
                    textColor: AppColors.onPrimary,
                    child: const Icon(Icons.shopping_cart_outlined),
                  )
                : const Icon(Icons.shopping_cart_outlined),
          ),
        ],
      ),
      body: productAsync.when(
        loading: () => const SingleChildScrollView(
          padding: EdgeInsets.all(AppSpacing.pageMargin),
          child: Column(
            children: <Widget>[
              SkeletonBox(width: double.infinity, height: 280),
              SizedBox(height: AppSpacing.lg),
              SkeletonBox(width: double.infinity, height: 24),
              SizedBox(height: AppSpacing.sm),
              SkeletonBox(width: 180, height: 28),
            ],
          ),
        ),
        error: (err, _) => Padding(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          child: Center(
            child: EmptyErrorState(
              icon: Icons.error_outline,
              title: 'Unable to load product',
              message: err.toString(),
              isError: true,
              actionLabel: 'Back to Explore',
              onAction: () => context.go(AppRoutes.explore),
            ),
          ),
        ),
        data: (product) {
          if (product == null) {
            return Padding(
              padding: const EdgeInsets.all(AppSpacing.pageMargin),
              child: Center(
                child: EmptyErrorState(
                  icon: Icons.inventory_2_outlined,
                  title: 'Product not found',
                  message: 'This product may no longer be active in our store.',
                  actionLabel: 'Browse Catalog',
                  onAction: () => context.go(AppRoutes.explore),
                ),
              ),
            );
          }
          return _ProductDetailBody(
            product: product,
            pageController: _pageController,
            currentPage: _currentPage,
            onPageChanged: (index) => setState(() => _currentPage = index),
          );
        },
      ),
      bottomNavigationBar: productAsync.maybeWhen(
        data: (product) {
          if (product == null) return null;
          return _ProductBottomBar(product: product);
        },
        orElse: () => null,
      ),
    );
  }
}

class _ProductDetailBody extends StatelessWidget {
  const _ProductDetailBody({
    required this.product,
    required this.pageController,
    required this.currentPage,
    required this.onPageChanged,
  });

  final Product product;
  final PageController pageController;
  final int currentPage;
  final ValueChanged<int> onPageChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalImages = max(1, product.images.length);
    final savings = product.mrp > product.salePrice
        ? product.mrp - product.salePrice
        : 0.0;
    final keySpecEntries = product.keySpecs.entries.take(4).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AspectRatio(
            aspectRatio: 1.15,
            child: Stack(
              children: <Widget>[
                Container(
                  decoration: const BoxDecoration(
                    color: AppColors.surfaceLow,
                    border: Border(
                      bottom: BorderSide(color: AppColors.outlineVariant),
                    ),
                  ),
                  child: PageView.builder(
                    controller: pageController,
                    itemCount: totalImages,
                    onPageChanged: onPageChanged,
                    itemBuilder: (context, index) {
                      final url = product.images.isNotEmpty
                          ? product.images[index]
                          : null;
                      final imageWidget = AppNetworkImage(
                        imageUrl: url,
                        borderRadius: 0,
                        fit: BoxFit.contain,
                        semanticLabel: '${product.name} image ${index + 1}',
                      );
                      if (index == 0) {
                        return Hero(
                          tag: 'product-hero-${product.id}',
                          child: imageWidget,
                        );
                      }
                      return imageWidget;
                    },
                  ),
                ),
                if (totalImages > 1)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: AppSpacing.md,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List<Widget>.generate(totalImages, (dotIndex) {
                        final active = dotIndex == currentPage;
                        return AnimatedContainer(
                          duration: IosMotion.quick,
                          curve: IosMotion.outExpo,
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: active ? 20 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: active
                                ? AppColors.secondary
                                : AppColors.secondary.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                          ),
                        );
                      }),
                    ),
                  ),
                Positioned(
                  right: AppSpacing.md,
                  bottom: AppSpacing.md,
                  child: PrecisionBadge(
                    label: '${currentPage + 1} / $totalImages',
                    backgroundColor: AppColors.secondary,
                    textColor: AppColors.onSecondary,
                    useMono: true,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.pageMargin),
            child: IosStaggeredEntrance(
              index: 0,
              offsetY: 12,
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    PrecisionBadge(
                      label: product.isAvailable
                          ? 'IN STOCK (${product.stockQty})'
                          : 'OUT OF STOCK',
                      backgroundColor: product.isAvailable
                          ? AppColors.tertiaryContainer
                          : AppColors.errorContainer,
                      textColor: product.isAvailable
                          ? AppColors.onTertiaryContainer
                          : AppColors.onErrorContainer,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        '${product.brand} · ${product.category}',
                        style: AppTheme.monoStyle(
                          fontSize: 12,
                          color: AppColors.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  product.name,
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      Formatters.inr(product.salePrice),
                      style: AppTheme.monoStyle(
                        fontSize: 24,
                        lineHeight: 30,
                        color: AppColors.primary,
                      ),
                    ),
                    if (product.mrp > product.salePrice)
                      Text(
                        Formatters.inr(product.mrp),
                        style: AppTheme.monoStyle(
                          fontSize: 14,
                          lineHeight: 18,
                          fontWeight: FontWeight.w400,
                          color: AppColors.onSurfaceVariant,
                        ).copyWith(decoration: TextDecoration.lineThrough),
                      ),
                    if (savings > 0)
                      PrecisionBadge(
                        label:
                            'SAVE ${Formatters.inr(savings)} (${product.discountPercent}%)',
                        backgroundColor: AppColors.primaryContainer,
                        textColor: AppColors.onPrimaryContainer,
                        useMono: true,
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                if (keySpecEntries.isNotEmpty) ...<Widget>[
                  Text('Key Specifications', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final colWidth =
                          (constraints.maxWidth - AppSpacing.sm) / 2;
                      return Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: keySpecEntries.map((entry) {
                          return SizedBox(
                            width: colWidth,
                            child: PrecisionCard(
                              backgroundColor: AppColors.surfaceLow,
                              padding: const EdgeInsets.all(AppSpacing.md),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    entry.key,
                                    style: theme.textTheme.labelSmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    entry.value,
                                    style: theme.textTheme.titleSmall,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(growable: false),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                ],
                PrecisionCard(
                  backgroundColor: AppColors.surfaceLow,
                  child: Column(
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.verified_outlined,
                            color: AppColors.tertiary,
                            size: 20,
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              product.warrantyText,
                              style: theme.textTheme.titleSmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      const Divider(height: 1),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            'Country of Origin',
                            style: theme.textTheme.bodySmall,
                          ),
                          Text(
                            product.countryOfOrigin,
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                if (product.fullSpecs.isNotEmpty)
                  PrecisionCard(
                    padding: EdgeInsets.zero,
                    child: ExpansionTile(
                      title: Text(
                        'Full Technical Specs',
                        style: theme.textTheme.titleMedium,
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        0,
                        AppSpacing.md,
                        AppSpacing.md,
                      ),
                      children: product.fullSpecs.entries.map((entry) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.xs,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(
                                flex: 2,
                                child: Text(
                                  entry.key,
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                              Expanded(
                                flex: 3,
                                child: Text(
                                  entry.value,
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(growable: false),
                    ),
                  ),
                if (product.boxContents.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  PrecisionCard(
                    padding: EdgeInsets.zero,
                    child: ExpansionTile(
                      title: Text(
                        "What's in the Box",
                        style: theme.textTheme.titleMedium,
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        0,
                        AppSpacing.md,
                        AppSpacing.md,
                      ),
                      children: product.boxContents.map((item) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.xs,
                          ),
                          child: Row(
                            children: <Widget>[
                              const Icon(
                                Icons.check,
                                size: 16,
                                color: AppColors.tertiary,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: Text(
                                  item,
                                  style: theme.textTheme.bodyMedium,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(growable: false),
                    ),
                  ),
                ],
              ],
            ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductBottomBar extends ConsumerWidget {
  const _ProductBottomBar({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final available = product.isAvailable;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surfaceCard,
        border: Border(top: BorderSide(color: AppColors.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          child: Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  key: const Key('pdp_add_to_cart_btn'),
                  onPressed: available
                      ? () {
                          ref.read(cartProvider.notifier).addItem(product);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Added ${product.name} to cart.'),
                            ),
                          );
                        }
                      : null,
                  child: const Text('Add to Cart'),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: FilledButton(
                  key: const Key('pdp_order_now_btn'),
                  onPressed: available
                      ? () {
                          ref
                              .read(cartProvider.notifier)
                              .ensureProductInCart(product);
                          context.push(AppRoutes.checkout);
                        }
                      : null,
                  child: Text(available ? 'Order Now' : 'Out of Stock'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
