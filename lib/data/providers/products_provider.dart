import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/product.dart';
import 'app_providers.dart';

enum ProductSortMode {
  featured('Featured'),
  priceAsc('Price: Low to High'),
  discountDesc('Highest Discount');

  const ProductSortMode(this.label);
  final String label;
}

class ProductFilterState {
  const ProductFilterState({
    this.searchQuery = '',
    this.category,
    this.minPrice = 0,
    this.maxPrice = defaultMaxPrice,
    this.selectedBrands = const <String>{},
    this.inStockOnly = false,
    this.selectedSpecs = const <String, Set<String>>{},
    this.sortMode = ProductSortMode.featured,
  });

  static const double defaultMaxPrice = 50000;

  final String searchQuery;
  final String? category;
  final double minPrice;
  final double maxPrice;
  final Set<String> selectedBrands;
  final bool inStockOnly;
  final Map<String, Set<String>> selectedSpecs;
  final ProductSortMode sortMode;

  int get activeFilterCount {
    var count = 0;
    if (category != null && category!.isNotEmpty) count++;
    if (minPrice > 0 || maxPrice < defaultMaxPrice) count++;
    if (selectedBrands.isNotEmpty) count += selectedBrands.length;
    if (inStockOnly) count++;
    for (final values in selectedSpecs.values) {
      count += values.length;
    }
    if (sortMode != ProductSortMode.featured) count++;
    return count;
  }

  bool isSpecSelected(String specKey, String specValue) {
    return selectedSpecs[specKey]?.contains(specValue) ?? false;
  }

  ProductFilterState copyWith({
    String? searchQuery,
    String? category,
    bool clearCategory = false,
    double? minPrice,
    double? maxPrice,
    Set<String>? selectedBrands,
    bool? inStockOnly,
    Map<String, Set<String>>? selectedSpecs,
    ProductSortMode? sortMode,
  }) {
    return ProductFilterState(
      searchQuery: searchQuery ?? this.searchQuery,
      category: clearCategory ? null : (category ?? this.category),
      minPrice: minPrice ?? this.minPrice,
      maxPrice: maxPrice ?? this.maxPrice,
      selectedBrands: selectedBrands ?? this.selectedBrands,
      inStockOnly: inStockOnly ?? this.inStockOnly,
      selectedSpecs: selectedSpecs ?? this.selectedSpecs,
      sortMode: sortMode ?? this.sortMode,
    );
  }
}

class ProductFilterNotifier extends Notifier<ProductFilterState> {
  @override
  ProductFilterState build() {
    return const ProductFilterState();
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setCategory(String? category) {
    final normalized =
        (category == null || category.trim().isEmpty || category == 'All')
            ? null
            : category.trim();
    if (normalized == state.category) {
      return;
    }
    state = state.copyWith(
      category: normalized,
      clearCategory: normalized == null,
      selectedSpecs: const <String, Set<String>>{},
    );
  }

  void setPriceRange(double minPrice, double maxPrice) {
    final lower = min(minPrice, maxPrice);
    final upper = max(minPrice, maxPrice);
    state = state.copyWith(minPrice: lower, maxPrice: upper);
  }

  void toggleBrand(String brand) {
    final next = Set<String>.from(state.selectedBrands);
    if (!next.add(brand)) {
      next.remove(brand);
    }
    state = state.copyWith(selectedBrands: Set<String>.unmodifiable(next));
  }

  void setInStockOnly(bool value) {
    state = state.copyWith(inStockOnly: value);
  }

  void toggleSpec(String specKey, String specValue) {
    final next = <String, Set<String>>{};
    for (final entry in state.selectedSpecs.entries) {
      next[entry.key] = Set<String>.from(entry.value);
    }
    final bucket = next.putIfAbsent(specKey, () => <String>{});
    if (!bucket.add(specValue)) {
      bucket.remove(specValue);
      if (bucket.isEmpty) {
        next.remove(specKey);
      }
    }
    state = state.copyWith(
      selectedSpecs: Map<String, Set<String>>.unmodifiable(
        next.map((k, v) => MapEntry(k, Set<String>.unmodifiable(v))),
      ),
    );
  }

  void setSortMode(ProductSortMode mode) {
    state = state.copyWith(sortMode: mode);
  }

  void reset({
    double minPrice = 0,
    double maxPrice = ProductFilterState.defaultMaxPrice,
  }) {
    state = ProductFilterState(
      minPrice: minPrice,
      maxPrice: maxPrice,
    );
  }
}

final productFilterProvider =
    NotifierProvider<ProductFilterNotifier, ProductFilterState>(
  ProductFilterNotifier.new,
);

class ProductsNotifier extends AsyncNotifier<List<Product>> {
  @override
  Future<List<Product>> build() async {
    final apiClient = ref.watch(cmsApiClientProvider);
    final products = await apiClient.fetchProducts();
    return products.where((p) => p.isActive).toList(growable: false);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final apiClient = ref.read(cmsApiClientProvider);
      final products = await apiClient.fetchProducts();
      return products.where((p) => p.isActive).toList(growable: false);
    });
  }
}

final productsProvider =
    AsyncNotifierProvider<ProductsNotifier, List<Product>>(
  ProductsNotifier.new,
);

final productsUsingOfflineFallbackProvider = Provider<bool>((ref) {
  ref.watch(productsProvider);
  return ref.watch(cmsApiClientProvider).lastProductsUsedFallback;
});

final productPriceBoundsProvider = Provider<({double min, double max})>((ref) {
  final products = ref.watch(productsProvider).valueOrNull ?? const <Product>[];
  if (products.isEmpty) {
    return (min: 0.0, max: ProductFilterState.defaultMaxPrice);
  }
  var maxVal = 0.0;
  for (final p in products) {
    if (p.salePrice > maxVal) {
      maxVal = p.salePrice;
    }
  }
  final roundedMax =
      maxVal <= 0 ? ProductFilterState.defaultMaxPrice : (maxVal / 500).ceil() * 500.0;
  return (min: 0.0, max: roundedMax);
});

final availableCategoriesProvider = Provider<List<String>>((ref) {
  final products = ref.watch(productsProvider).valueOrNull ?? const <Product>[];
  final set = <String>{};
  for (final p in products) {
    if (p.category.trim().isNotEmpty) {
      set.add(p.category.trim());
    }
  }
  final sorted = set.toList()..sort();
  return List<String>.unmodifiable(sorted);
});

final availableBrandsProvider = Provider<List<String>>((ref) {
  final products = ref.watch(productsProvider).valueOrNull ?? const <Product>[];
  final category = ref.watch(productFilterProvider.select((s) => s.category));
  final set = <String>{};
  for (final p in products) {
    if (category != null && p.category != category) {
      continue;
    }
    if (p.brand.trim().isNotEmpty) {
      set.add(p.brand.trim());
    }
  }
  final sorted = set.toList()..sort();
  return List<String>.unmodifiable(sorted);
});

/// Derives up to 2 category-relevant spec facets from [Product.keySpecs]
/// for the active category (or overall catalog when no category is chosen).
final categorySpecOptionsProvider = Provider<Map<String, List<String>>>((ref) {
  final products = ref.watch(productsProvider).valueOrNull ?? const <Product>[];
  final category = ref.watch(productFilterProvider.select((s) => s.category));

  final scoped = category == null
      ? products
      : products.where((p) => p.category == category).toList(growable: false);

  final facetValues = <String, Set<String>>{};
  for (final product in scoped) {
    for (final entry in product.keySpecs.entries) {
      final k = entry.key.trim();
      final v = entry.value.trim();
      if (k.isEmpty || v.isEmpty) {
        continue;
      }
      facetValues.putIfAbsent(k, () => <String>{}).add(v);
    }
  }

  final orderedKeys = facetValues.keys.take(2);
  final result = <String, List<String>>{};
  for (final key in orderedKeys) {
    final values = facetValues[key]!.toList()..sort();
    result[key] = List<String>.unmodifiable(values);
  }
  return Map<String, List<String>>.unmodifiable(result);
});

final filteredProductsProvider = Provider<AsyncValue<List<Product>>>((ref) {
  final productsAsync = ref.watch(productsProvider);
  final filter = ref.watch(productFilterProvider);

  return productsAsync.whenData((products) {
    final query = filter.searchQuery.trim().toLowerCase();

    final filtered = products.where((p) {
      if (filter.category != null && p.category != filter.category) {
        return false;
      }
      if (p.salePrice < filter.minPrice || p.salePrice > filter.maxPrice) {
        return false;
      }
      if (filter.selectedBrands.isNotEmpty &&
          !filter.selectedBrands.contains(p.brand)) {
        return false;
      }
      if (filter.inStockOnly && !p.isAvailable) {
        return false;
      }
      if (filter.selectedSpecs.isNotEmpty) {
        for (final entry in filter.selectedSpecs.entries) {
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
    }).toList();

    switch (filter.sortMode) {
      case ProductSortMode.featured:
        break;
      case ProductSortMode.priceAsc:
        filtered.sort((a, b) => a.salePrice.compareTo(b.salePrice));
      case ProductSortMode.discountDesc:
        filtered.sort((a, b) => b.discountPercent.compareTo(a.discountPercent));
    }

    return List<Product>.unmodifiable(filtered);
  });
});

final productByIdProvider =
    FutureProvider.family<Product?, String>((ref, id) async {
  final loaded = ref.watch(productsProvider).valueOrNull;
  if (loaded != null) {
    for (final p in loaded) {
      if (p.id == id || p.slug == id) {
        return p;
      }
    }
  }
  final apiClient = ref.read(cmsApiClientProvider);
  return apiClient.fetchProductById(id);
});
