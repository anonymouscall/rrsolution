import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:circuitry_shop/core/config/app_config.dart';
import 'package:circuitry_shop/data/models/app_settings.dart';
import 'package:circuitry_shop/data/models/cart_item.dart';
import 'package:circuitry_shop/data/models/product.dart';
import 'package:circuitry_shop/data/providers/app_providers.dart';
import 'package:circuitry_shop/data/providers/cart_provider.dart';
import 'package:circuitry_shop/data/providers/products_provider.dart';
import 'package:circuitry_shop/data/services/cms_api_client.dart';
import 'package:circuitry_shop/data/services/local_storage_service.dart';

class _StubProductAdapter implements HttpClientAdapter {
  _StubProductAdapter(this.productsPayload);

  final List<Map<String, dynamic>> productsPayload;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.path.contains('products')) {
      return ResponseBody.fromString(
        jsonEncode(<String, dynamic>{'data': productsPayload}),
        200,
        headers: <String, List<String>>{
          Headers.contentTypeHeader: <String>[Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode(<String, dynamic>{'data': <String, dynamic>{}}),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }
}

void main() {
  const keyboard = Product(
    id: 'p-1',
    name: 'Keychron K2 Pro Mechanical Keyboard',
    slug: 'keychron-k2-pro',
    category: 'Peripherals',
    brand: 'Keychron',
    mrp: 10000,
    salePrice: 8000, // 20% discount
    stockQty: 3,
    inStock: true,
    keySpecs: <String, String>{
      'Switch': 'Brown',
      'Connectivity': 'Wireless',
      'Layout': '75%',
    },
  );

  const budgetCable = Product(
    id: 'p-2',
    name: 'Anker USB-C Braided Cable',
    slug: 'anker-usbc-cable',
    category: 'Accessories',
    brand: 'Anker',
    mrp: 150,
    salePrice: 120, // 20% discount (< ₹200 token advance)
    stockQty: 10,
    inStock: true,
    keySpecs: <String, String>{
      'Length': '1.8m',
      'Wattage': '100W',
    },
  );

  const mouse = Product(
    id: 'p-3',
    name: 'Logitech MX Master 3S Mouse',
    slug: 'logitech-mx-master-3s',
    category: 'Peripherals',
    brand: 'Logitech',
    mrp: 10000,
    salePrice: 5000, // 50% discount
    stockQty: 5,
    inStock: true,
    keySpecs: <String, String>{
      'Switch': 'Silent',
      'Connectivity': 'Wireless',
    },
  );

  const outOfStockWebcam = Product(
    id: 'p-4',
    name: 'Logitech Brio 4K Webcam',
    slug: 'logitech-brio-4k',
    category: 'Peripherals',
    brand: 'Logitech',
    mrp: 18000,
    salePrice: 15000,
    stockQty: 0,
    inStock: false,
    keySpecs: <String, String>{
      'Switch': 'N/A',
      'Connectivity': 'Wired',
    },
  );

  Future<ProviderContainer> createContainer({
    List<Product> products = const <Product>[
      keyboard,
      budgetCable,
      mouse,
      outOfStockWebcam,
    ],
  }) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final storage = LocalStorageService(preferences: prefs);
    final dio = Dio(BaseOptions(baseUrl: 'https://cms.example.test'));
    dio.httpClientAdapter = _StubProductAdapter(
      products.map((p) => p.toJson()).toList(),
    );
    final apiClient = CmsApiClient(
      dio: dio,
      localStorage: storage,
      baseUrl: 'https://cms.example.test',
      enableMockFallback: false,
    );

    final container = ProviderContainer(
      overrides: <Override>[
        localStorageServiceProvider.overrideWithValue(storage),
        cmsApiClientProvider.overrideWithValue(apiClient),
      ],
    );
    return container;
  }

  group('CartItem & CartState checkout math', () {
    test('CartItem computes line totals and savings', () {
      const item = CartItem(product: keyboard, quantity: 2);
      expect(item.lineMrpTotal, 20000.0);
      expect(item.lineTotal, 16000.0);
      expect(item.lineSavings, 4000.0);
    });

    test('effectiveAdvance is min(200, total) and codBalance is remaining', () {
      const emptyState = CartState();
      expect(emptyState.totalAmount, 0.0);
      expect(emptyState.effectiveAdvance, 0.0);
      expect(emptyState.codBalance, 0.0);

      const belowAdvanceState = CartState(
        items: <CartItem>[CartItem(product: budgetCable, quantity: 1)],
      );
      expect(belowAdvanceState.totalAmount, 120.0);
      expect(belowAdvanceState.effectiveAdvance, 120.0);
      expect(belowAdvanceState.codBalance, 0.0);

      const normalState = CartState(
        items: <CartItem>[
          CartItem(product: keyboard, quantity: 1),
          CartItem(product: budgetCable, quantity: 2),
        ],
      );
      expect(normalState.totalItems, 3);
      expect(normalState.totalAmount, 8240.0);
      expect(normalState.mrpTotal, 10300.0);
      expect(normalState.totalSavings, 2060.0);
      expect(normalState.effectiveAdvance, AppConfig.tokenAdvanceAmount.toDouble());
      expect(normalState.codBalance, 8040.0);
    });
  });

  group('CartNotifier operations & pincode validation', () {
    test('add, increment capped by stock, decrement, remove, clear, and ensureProductInCart',
        () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final notifier = container.read(cartProvider.notifier);

      // Out-of-stock product cannot be added
      notifier.addItem(outOfStockWebcam);
      expect(container.read(cartProvider).isEmpty, isTrue);

      // Add & cap at stockQty = 3
      notifier.addItem(keyboard, quantity: 2);
      expect(container.read(cartTotalItemsProvider), 2);
      notifier.addItem(keyboard, quantity: 5);
      expect(container.read(cartProvider).items.single.quantity, 3);

      // ensureProductInCart does not increment existing product
      notifier.ensureProductInCart(keyboard);
      expect(container.read(cartProvider).items.single.quantity, 3);

      // ensureProductInCart adds new available product
      notifier.ensureProductInCart(budgetCable);
      expect(container.read(cartTotalItemsProvider), 4);

      // updateQuantity decrements and removes when <= 0
      notifier.updateQuantity(keyboard.id, 1);
      expect(container.read(cartTotalItemsProvider), 2);
      notifier.updateQuantity(keyboard.id, 0);
      expect(container.read(cartProvider).items.length, 1);
      expect(container.read(cartProvider).items.single.product.id, budgetCable.id);

      // removeItem & clear
      notifier.addItem(mouse);
      expect(container.read(cartProvider).items.length, 2);
      notifier.removeItem(budgetCable.id);
      expect(container.read(cartProvider).items.single.product.id, mouse.id);
      await notifier.clear();
      expect(container.read(cartProvider).isEmpty, isTrue);
    });

    test('pincode check validates against AppSettings serviceablePincodes',
        () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final notifier = container.read(cartProvider.notifier);
      notifier.setCheckedPincode(' 462001 ');
      expect(container.read(cartProvider).checkedPincode, '462001');

      final settings = AppSettings.defaults();
      expect(settings.isPincodeServiceable('462001'), isTrue);
      expect(settings.isPincodeServiceable(' 462016 '), isTrue);
      expect(settings.isPincodeServiceable('110001'), isFalse);

      notifier.setCheckedPincode('');
      expect(container.read(cartProvider).checkedPincode, isNull);
    });
  });

  group('ProductFilterNotifier & filteredProductsProvider', () {
    test('filters by search, category, price range, brand, stock, keySpecs, and sorts',
        () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      await container.read(productsProvider.future);
      final filter = container.read(productFilterProvider.notifier);

      // Initial list contains all 4 active products
      expect(container.read(filteredProductsProvider).requireValue.length, 4);

      // Search matches name / brand / keySpecs
      filter.setSearchQuery('Brown');
      expect(
        container.read(filteredProductsProvider).requireValue.map((p) => p.id),
        <String>['p-1'],
      );
      filter.setSearchQuery('');

      // Category & dynamic categorySpecOptionsProvider (up to 2 facets)
      filter.setCategory('Peripherals');
      expect(
        container.read(filteredProductsProvider).requireValue.length,
        3,
      );
      final specOptions = container.read(categorySpecOptionsProvider);
      expect(specOptions.keys.length, lessThanOrEqualTo(2));
      expect(specOptions['Switch'], containsAll(<String>['Brown', 'Silent']));

      // Spec toggle
      filter.toggleSpec('Switch', 'Silent');
      expect(
        container.read(filteredProductsProvider).requireValue.map((p) => p.id),
        <String>['p-3'],
      );

      // Reset clears all filters including category & specs
      filter.reset();
      expect(container.read(productFilterProvider).activeFilterCount, 0);
      expect(container.read(filteredProductsProvider).requireValue.length, 4);

      // In-stock toggle + brand + price range (even if arguments inverted)
      filter.setInStockOnly(true);
      filter.toggleBrand('Logitech');
      filter.setPriceRange(6000, 1000); // normalizes to 1000..6000
      expect(
        container.read(filteredProductsProvider).requireValue.map((p) => p.id),
        <String>['p-3'],
      );

      filter.reset();

      // Sort modes
      filter.setInStockOnly(true);
      filter.setSortMode(ProductSortMode.priceAsc);
      expect(
        container
            .read(filteredProductsProvider)
            .requireValue
            .map((p) => p.id)
            .toList(),
        <String>['p-2', 'p-3', 'p-1'], // 120, 5000, 8000
      );

      filter.setSortMode(ProductSortMode.discountDesc);
      expect(
        container.read(filteredProductsProvider).requireValue.first.id,
        'p-3', // 50% discount
      );

      // 'All' clears category
      filter.setCategory('Peripherals');
      expect(container.read(productFilterProvider).category, 'Peripherals');
      filter.setCategory('All');
      expect(container.read(productFilterProvider).category, isNull);
    });
  });
}
