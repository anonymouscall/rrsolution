import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/product.dart';
import '../../data/providers/products_provider.dart';

Future<void> showFilterSortSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surfaceCard,
    builder: (context) => const FilterSortSheet(),
  );
}

class FilterSortSheet extends ConsumerStatefulWidget {
  const FilterSortSheet({super.key});

  @override
  ConsumerState<FilterSortSheet> createState() => _FilterSortSheetState();
}

class _FilterSortSheetState extends ConsumerState<FilterSortSheet> {
  late ProductFilterState _draft;

  @override
  void initState() {
    super.initState();
    final current = ref.read(productFilterProvider);
    final bounds = ref.read(productPriceBoundsProvider);
    final clampedMin = current.minPrice.clamp(bounds.min, bounds.max);
    final clampedMax =
        (current.maxPrice > bounds.max || current.maxPrice < clampedMin)
            ? bounds.max
            : current.maxPrice;
    _draft = current.copyWith(
      minPrice: clampedMin,
      maxPrice: clampedMax,
    );
  }

  int _previewCount(List<Product> products) {
    final query = _draft.searchQuery.trim().toLowerCase();
    return products.where((p) {
      if (_draft.category != null && p.category != _draft.category) {
        return false;
      }
      if (p.salePrice < _draft.minPrice || p.salePrice > _draft.maxPrice) {
        return false;
      }
      if (_draft.selectedBrands.isNotEmpty &&
          !_draft.selectedBrands.contains(p.brand)) {
        return false;
      }
      if (_draft.inStockOnly && !p.isAvailable) {
        return false;
      }
      if (_draft.selectedSpecs.isNotEmpty) {
        for (final entry in _draft.selectedSpecs.entries) {
          final productSpecVal = p.keySpecs[entry.key];
          if (productSpecVal == null || !entry.value.contains(productSpecVal)) {
            return false;
          }
        }
      }
      if (query.isNotEmpty) {
        final haystack = <String>[
          p.name,
          p.brand,
          p.category,
          ...p.keySpecs.values,
        ].join(' ').toLowerCase();
        if (!haystack.contains(query)) {
          return false;
        }
      }
      return true;
    }).length;
  }

  void _toggleDraftBrand(String brand) {
    final next = Set<String>.from(_draft.selectedBrands);
    if (!next.add(brand)) {
      next.remove(brand);
    }
    setState(() {
      _draft = _draft.copyWith(
        selectedBrands: Set<String>.unmodifiable(next),
      );
    });
  }

  void _toggleDraftSpec(String key, String value) {
    final next = <String, Set<String>>{};
    for (final entry in _draft.selectedSpecs.entries) {
      next[entry.key] = Set<String>.from(entry.value);
    }
    final bucket = next.putIfAbsent(key, () => <String>{});
    if (!bucket.add(value)) {
      bucket.remove(value);
      if (bucket.isEmpty) {
        next.remove(key);
      }
    }
    setState(() {
      _draft = _draft.copyWith(
        selectedSpecs: Map<String, Set<String>>.unmodifiable(
          next.map((k, v) => MapEntry(k, Set<String>.unmodifiable(v))),
        ),
      );
    });
  }

  void _handleReset(({double min, double max}) bounds) {
    setState(() {
      _draft = ProductFilterState(
        searchQuery: _draft.searchQuery,
        minPrice: bounds.min,
        maxPrice: bounds.max,
      );
    });
  }

  void _handleApply() {
    final notifier = ref.read(productFilterProvider.notifier);
    notifier
      ..setCategory(_draft.category)
      ..setPriceRange(_draft.minPrice, _draft.maxPrice)
      ..setInStockOnly(_draft.inStockOnly)
      ..setSortMode(_draft.sortMode);

    final current = ref.read(productFilterProvider);
    for (final b in current.selectedBrands) {
      if (!_draft.selectedBrands.contains(b)) {
        notifier.toggleBrand(b);
      }
    }
    for (final b in _draft.selectedBrands) {
      if (!current.selectedBrands.contains(b)) {
        notifier.toggleBrand(b);
      }
    }

    for (final entry in current.selectedSpecs.entries) {
      for (final val in entry.value) {
        if (!(_draft.selectedSpecs[entry.key]?.contains(val) ?? false)) {
          notifier.toggleSpec(entry.key, val);
        }
      }
    }
    for (final entry in _draft.selectedSpecs.entries) {
      for (final val in entry.value) {
        if (!(current.selectedSpecs[entry.key]?.contains(val) ?? false)) {
          notifier.toggleSpec(entry.key, val);
        }
      }
    }

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final products =
        ref.watch(productsProvider).valueOrNull ?? const <Product>[];
    final bounds = ref.watch(productPriceBoundsProvider);
    final brands = ref.watch(availableBrandsProvider);
    final specOptions = ref.watch(categorySpecOptionsProvider);
    final count = _previewCount(products);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    final sliderMin = bounds.min;
    final sliderMax = bounds.max > bounds.min ? bounds.max : bounds.min + 1000;
    final rangeValues = RangeValues(
      _draft.minPrice.clamp(sliderMin, sliderMax),
      _draft.maxPrice.clamp(sliderMin, sliderMax),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const SizedBox(height: AppSpacing.sm),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.outlineVariant,
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.pageMargin,
              AppSpacing.sm,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Filter & Sort',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                TextButton(
                  onPressed: () => _handleReset(bounds),
                  child: const Text('Reset'),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Close Filter Sheet',
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.pageMargin),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text('Sort By', style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: ProductSortMode.values.map((mode) {
                      final selected = _draft.sortMode == mode;
                      return ChoiceChip(
                        label: Text(mode.label),
                        selected: selected,
                        showCheckmark: false,
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        labelStyle: theme.textTheme.labelMedium?.copyWith(
                          color: selected
                              ? AppColors.onSecondary
                              : AppColors.onSurface,
                        ),
                        selectedColor: AppColors.secondary,
                        backgroundColor: AppColors.surfaceCard,
                        onSelected: (_) {
                          setState(() {
                            _draft = _draft.copyWith(sortMode: mode);
                          });
                        },
                      );
                    }).toList(growable: false),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text('Price Range', style: theme.textTheme.titleSmall),
                      Text(
                        '${Formatters.inr(rangeValues.start)} – ${Formatters.inr(rangeValues.end)}',
                        style: AppTheme.monoStyle(
                          fontSize: 12,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  RangeSlider(
                    values: rangeValues,
                    min: sliderMin,
                    max: sliderMax,
                    divisions: 20,
                    activeColor: AppColors.primary,
                    inactiveColor: AppColors.surfaceHigh,
                    onChanged: (values) {
                      setState(() {
                        _draft = _draft.copyWith(
                          minPrice: values.start,
                          maxPrice: values.end,
                        );
                      });
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        Formatters.inr(sliderMin),
                        style: theme.textTheme.bodySmall,
                      ),
                      Text(
                        Formatters.inr(sliderMax),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                  if (brands.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.lg),
                    Text('Brand', style: theme.textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: brands.map((brand) {
                        final selected = _draft.selectedBrands.contains(brand);
                        return FilterChip(
                          label: Text(brand),
                          selected: selected,
                          showCheckmark: false,
                          materialTapTargetSize: MaterialTapTargetSize.padded,
                          labelStyle: theme.textTheme.labelMedium?.copyWith(
                            color: selected
                                ? AppColors.onSecondary
                                : AppColors.onSurface,
                          ),
                          selectedColor: AppColors.secondary,
                          backgroundColor: AppColors.surfaceCard,
                          onSelected: (_) => _toggleDraftBrand(brand),
                        );
                      }).toList(growable: false),
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLow,
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      border: Border.all(color: AppColors.outlineVariant),
                    ),
                    child: SwitchListTile(
                      title: Text(
                        'In-Stock Only',
                        style: theme.textTheme.titleSmall,
                      ),
                      subtitle: Text(
                        'Show products ready for immediate dispatch',
                        style: theme.textTheme.bodySmall,
                      ),
                      value: _draft.inStockOnly,
                      activeThumbColor: AppColors.primary,
                      onChanged: (val) {
                        setState(() {
                          _draft = _draft.copyWith(inStockOnly: val);
                        });
                      },
                    ),
                  ),
                  for (final entry in specOptions.entries) ...<Widget>[
                    const SizedBox(height: AppSpacing.lg),
                    Text(entry.key, style: theme.textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: entry.value.map((val) {
                        final selected = _draft.isSpecSelected(entry.key, val);
                        return FilterChip(
                          label: Text(val),
                          selected: selected,
                          showCheckmark: false,
                          materialTapTargetSize: MaterialTapTargetSize.padded,
                          labelStyle: theme.textTheme.labelMedium?.copyWith(
                            color: selected
                                ? AppColors.onSecondary
                                : AppColors.onSurface,
                          ),
                          selectedColor: AppColors.secondary,
                          backgroundColor: AppColors.surfaceCard,
                          onSelected: (_) => _toggleDraftSpec(entry.key, val),
                        );
                      }).toList(growable: false),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(AppSpacing.pageMargin),
            decoration: const BoxDecoration(
              color: AppColors.surfaceCard,
              border: Border(top: BorderSide(color: AppColors.outlineVariant)),
            ),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _handleApply,
                child: Text('Show $count Matching Items'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
