import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/product.dart';
import '../../data/providers/app_providers.dart';
import '../../data/providers/cart_provider.dart';
import '../../data/providers/products_provider.dart';
import '../shared/widgets/app_network_image.dart';
import '../shared/widgets/empty_error_state.dart';
import '../shared/widgets/ios_motion.dart';
import '../shared/widgets/precision_card.dart';
import '../shared/widgets/skeleton_box.dart';
import 'filter_sort_sheet.dart';

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(appSettingsProvider).valueOrNull;
    final filter = ref.watch(productFilterProvider);
    final categories = ref.watch(availableCategoriesProvider);
    final filteredProductsAsync = ref.watch(filteredProductsProvider);
    final usingFallback = ref.watch(productsUsingOfflineFallbackProvider);
    final totalCartItems = ref.watch(cartTotalItemsProvider);
    final theme = Theme.of(context);

    if (_searchController.text != filter.searchQuery) {
      _searchController.value = TextEditingValue(
        text: filter.searchQuery,
        selection: TextSelection.collapsed(offset: filter.searchQuery.length),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => ref.read(productsProvider.notifier).refresh(),
          child: CustomScrollView(
            slivers: <Widget>[
              SliverToBoxAdapter(
                child: Container(
                  color: AppColors.secondary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.pageMargin,
                    vertical: AppSpacing.xs + 2,
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          settings?.storeBannerText ??
                              'Pay ${Formatters.inr(AppConfig.tokenAdvanceAmount)} UPI advance & rest COD',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppColors.onSecondary,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        settings?.formattedShopHours ?? AppConfig.shopHours,
                        style: AppTheme.monoStyle(
                          fontSize: 11,
                          lineHeight: 14,
                          color: AppColors.inversePrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.pageMargin,
                    AppSpacing.md,
                    AppSpacing.pageMargin,
                    AppSpacing.md,
                  ),
                  decoration: const BoxDecoration(
                    color: AppColors.surfaceCard,
                    border: Border(
                      bottom: BorderSide(color: AppColors.outlineVariant),
                    ),
                  ),
                  child: Column(
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            width: 36,
                            height: 36,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: AppColors.primaryContainer,
                              borderRadius: BorderRadius.circular(AppRadii.sm),
                              border: Border.all(
                                color: AppColors.outlineVariant,
                              ),
                            ),
                            child: Image.asset(
                              AppConfig.logoAssetPath,
                              fit: BoxFit.contain,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.memory,
                                size: 20,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              AppConfig.appName,
                              style: theme.textTheme.headlineSmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => context.go(AppRoutes.services),
                            icon: const Icon(Icons.build_outlined, size: 16),
                            label: const Text('Repair'),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          IconButton(
                            onPressed: () => context.go(AppRoutes.cart),
                            tooltip: 'Shopping Cart',
                            icon: totalCartItems > 0
                                ? Badge.count(
                                    count: totalCartItems,
                                    backgroundColor: AppColors.primary,
                                    textColor: AppColors.onPrimary,
                                    child: const Icon(
                                      Icons.shopping_cart_outlined,
                                    ),
                                  )
                                : const Icon(Icons.shopping_cart_outlined),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        key: const Key('explore_search_field'),
                        controller: _searchController,
                        onChanged: (value) => ref
                            .read(productFilterProvider.notifier)
                            .setSearchQuery(value),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Search laptops, SSDs, chargers, audio...',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: filter.searchQuery.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    ref
                                        .read(productFilterProvider.notifier)
                                        .setSearchQuery('');
                                  },
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close),
                                )
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (usingFallback)
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(
                      AppSpacing.pageMargin,
                      AppSpacing.md,
                      AppSpacing.pageMargin,
                      0,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryContainer,
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      border: Border.all(color: AppColors.outlineVariant),
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.cloud_off_outlined,
                          size: 18,
                          color: AppColors.onSurfaceVariant,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Offline catalog mode — showing cached store inventory.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.pageMargin,
                    AppSpacing.md,
                    AppSpacing.pageMargin,
                    AppSpacing.sm,
                  ),
                  child: Row(
                    children: <Widget>[
                      _CategoryChip(
                        label: 'All',
                        selected: filter.category == null,
                        onTap: () => ref
                            .read(productFilterProvider.notifier)
                            .setCategory(null),
                      ),
                      for (final cat in categories)
                        _CategoryChip(
                          label: cat,
                          selected: filter.category == cat,
                          onTap: () => ref
                              .read(productFilterProvider.notifier)
                              .setCategory(cat),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: ActionChip(
                          avatar: const Icon(
                            Icons.home_repair_service_outlined,
                            size: 16,
                            color: AppColors.onPrimaryContainer,
                          ),
                          label: const Text('Home Repair'),
                          backgroundColor: AppColors.primaryContainer,
                          side: const BorderSide(
                            color: AppColors.primaryContainer,
                          ),
                          labelStyle: theme.textTheme.labelMedium?.copyWith(
                            color: AppColors.onPrimaryContainer,
                          ),
                          materialTapTargetSize:
                              MaterialTapTargetSize.padded,
                          onPressed: () => context.go(AppRoutes.services),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.pageMargin,
                    AppSpacing.sm,
                    AppSpacing.pageMargin,
                    AppSpacing.md,
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          'Explore Gear & Deals',
                          style: theme.textTheme.headlineMedium,
                        ),
                      ),
                      OutlinedButton.icon(
                        key: const Key('explore_filter_sort_btn'),
                        onPressed: () => showFilterSortSheet(context, ref),
                        icon: const Icon(Icons.tune, size: 18),
                        label: Text(
                          filter.activeFilterCount > 0
                              ? 'Filter (${filter.activeFilterCount})'
                              : 'Filter & Sort',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              ...filteredProductsAsync.when(
                loading: () => <Widget>[
                  const SliverPadding(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppSpacing.pageMargin,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: ProductGridSkeleton(),
                    ),
                  ),
                ],
                error: (error, _) => <Widget>[
                  SliverPadding(
                    padding: const EdgeInsets.all(AppSpacing.pageMargin),
                    sliver: SliverToBoxAdapter(
                      child: EmptyErrorState(
                        icon: Icons.wifi_off_outlined,
                        title: 'Could not load catalog',
                        message: error.toString(),
                        actionLabel: 'Retry',
                        isError: true,
                        onAction: () =>
                            ref.read(productsProvider.notifier).refresh(),
                      ),
                    ),
                  ),
                ],
                data: (products) {
                  if (products.isEmpty) {
                    return <Widget>[
                      SliverPadding(
                        padding: const EdgeInsets.all(AppSpacing.pageMargin),
                        sliver: SliverToBoxAdapter(
                          child: EmptyErrorState(
                            icon: Icons.search_off_outlined,
                            title: 'No matching products',
                            message:
                                'Try clearing your search or adjusting filter criteria.',
                            actionLabel: 'Reset Filters',
                            onAction: () {
                              _searchController.clear();
                              final bounds =
                                  ref.read(productPriceBoundsProvider);
                              ref.read(productFilterProvider.notifier).reset(
                                    minPrice: bounds.min,
                                    maxPrice: bounds.max,
                                  );
                            },
                          ),
                        ),
                      ),
                    ];
                  }

                  return <Widget>[
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.pageMargin,
                      ),
                      sliver: SliverLayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.crossAxisExtent;
                          final crossAxisCount = width >= 900
                              ? 4
                              : width >= 600
                                  ? 3
                                  : 2;
                          final textScale = MediaQuery.textScalerOf(context)
                              .scale(1.0)
                              .clamp(1.0, 1.5);
                          final cardWidth = (width -
                                  (AppSpacing.md * (crossAxisCount - 1))) /
                              crossAxisCount;
                          final estimatedHeight =
                              cardWidth + 160 * textScale;

                          return SliverGrid(
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: crossAxisCount,
                              crossAxisSpacing: AppSpacing.md,
                              mainAxisSpacing: AppSpacing.md,
                              mainAxisExtent: estimatedHeight,
                            ),
                            delegate: SliverChildBuilderDelegate(
                              (context, index) => IosStaggeredEntrance(
                                index: index,
                                child: _ProductGridCard(
                                  product: products[index],
                                ),
                              ),
                              childCount: products.length,
                            ),
                          );
                        },
                      ),
                    ),
                  ];
                },
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.pageMargin),
                  child: _RepairSpotlightCard(
                    onBookTap: () => context.go(AppRoutes.services),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.sm),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        materialTapTargetSize: MaterialTapTargetSize.padded,
        labelStyle: theme.textTheme.labelMedium?.copyWith(
          color: selected ? AppColors.onSecondary : AppColors.onSurface,
        ),
        selectedColor: AppColors.secondary,
        backgroundColor: AppColors.surfaceCard,
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _ProductGridCard extends ConsumerWidget {
  const _ProductGridCard({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final discount = product.discountPercent;
    final firstSpec = product.keySpecs.entries.isNotEmpty
        ? '${product.keySpecs.entries.first.key}: ${product.keySpecs.entries.first.value}'
        : product.brand;

    return PrecisionCard(
      padding: EdgeInsets.zero,
      onTap: () => context.push(AppRoutes.productDetailPath(product.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                Container(
                  color: AppColors.surfaceLow,
                  child: Hero(
                    tag: 'product-hero-${product.id}',
                    child: AppNetworkImage(
                      imageUrl:
                          product.images.isNotEmpty ? product.images.first : null,
                      borderRadius: 0,
                      semanticLabel: product.name,
                    ),
                  ),
                ),
                if (discount > 0)
                  Positioned(
                    top: AppSpacing.sm,
                    left: AppSpacing.sm,
                    child: PrecisionBadge(
                      label: '-$discount%',
                      backgroundColor: AppColors.primaryContainer,
                      textColor: AppColors.onPrimaryContainer,
                      useMono: true,
                    ),
                  ),
                if (!product.isAvailable)
                  Positioned(
                    bottom: AppSpacing.sm,
                    left: AppSpacing.sm,
                    child: const PrecisionBadge(
                      label: 'OUT OF STOCK',
                      backgroundColor: AppColors.secondary,
                      textColor: AppColors.onSecondary,
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  product.brand.toUpperCase(),
                  style: theme.textTheme.labelSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  product.name,
                  style: theme.textTheme.titleSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  firstSpec,
                  style: theme.textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            Formatters.inr(product.salePrice),
                            style: AppTheme.monoStyle(
                              fontSize: 15,
                              lineHeight: 20,
                              color: AppColors.primary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (product.mrp > product.salePrice)
                            Text(
                              Formatters.inr(product.mrp),
                              style: AppTheme.monoStyle(
                                fontSize: 11,
                                lineHeight: 14,
                                fontWeight: FontWeight.w400,
                                color: AppColors.onSurfaceVariant,
                              ).copyWith(
                                decoration: TextDecoration.lineThrough,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.secondary,
                        foregroundColor: AppColors.onSecondary,
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                        ),
                      ),
                      onPressed: product.isAvailable
                          ? () {
                              ref
                                  .read(cartProvider.notifier)
                                  .addItem(product);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Added ${product.name} to cart.',
                                  ),
                                ),
                              );
                            }
                          : null,
                      child: const Text('+ Add'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RepairSpotlightCard extends StatelessWidget {
  const _RepairSpotlightCard({required this.onBookTap});

  final VoidCallback onBookTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PrecisionCard(
      backgroundColor: AppColors.secondary,
      borderColor: AppColors.secondary,
      borderRadius: AppRadii.md,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const PrecisionBadge(
            label: 'CERTIFIED HOME REPAIR',
            backgroundColor: AppColors.primary,
            textColor: AppColors.onPrimary,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'TV, AC & Motherboard Diagnostics at Home',
            style: theme.textTheme.headlineSmall?.copyWith(
              color: AppColors.onSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Same-day technician visit (${Formatters.inr(AppConfig.defaultVisitingCharge)} visiting fee) with 90-day repair warranty.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.secondaryContainer,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: onBookTap,
            icon: const Icon(Icons.home_repair_service_outlined),
            label: const Text('Book Repair'),
          ),
        ],
      ),
    );
  }
}
