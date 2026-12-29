import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:circuitry_shop/core/config/app_config.dart';
import 'package:circuitry_shop/data/models/product.dart';
import 'package:circuitry_shop/data/providers/app_providers.dart';
import 'package:circuitry_shop/data/services/cms_api_client.dart';
import 'package:circuitry_shop/data/services/local_storage_service.dart';
import 'package:circuitry_shop/main.dart';

class _TestCmsAdapter implements HttpClientAdapter {
  _TestCmsAdapter(this.products);

  final List<Product> products;
  Map<String, dynamic>? lastOrderPayload;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final chunks = <int>[];
    if (requestStream != null) {
      await for (final chunk in requestStream) {
        chunks.addAll(chunk);
      }
    }
    final bodyMap = chunks.isEmpty
        ? const <String, dynamic>{}
        : jsonDecode(utf8.decode(chunks)) as Map<String, dynamic>;

    Object payload;
    if (options.path == '/items/products') {
      payload = <String, dynamic>{
        'data': products.map((p) => p.toJson()).toList(),
      };
    } else if (options.path.startsWith('/items/products/')) {
      final id = options.path.split('/').last;
      final match = products.where((p) => p.id == id || p.slug == id).firstOrNull;
      payload = <String, dynamic>{'data': match?.toJson()};
    } else if (options.path == '/items/app_settings/1') {
      payload = <String, dynamic>{
        'data': <String, dynamic>{
          'min_supported_version': '1.0.0',
          'serviceable_pincodes': AppConfig.serviceablePincodes,
          'shop_open_time': '10:00',
          'shop_close_time': '20:00',
          'store_banner_text': 'Test Banner',
        },
      };
    } else if (options.method == 'POST' && options.path == '/items/orders') {
      lastOrderPayload = bodyMap;
      payload = <String, dynamic>{
        'data': <String, dynamic>{
          ...bodyMap,
          'id': 'ord-srv-1',
          'created_at': '2026-01-15T10:00:00Z',
        },
      };
    } else if (options.method == 'PATCH' &&
        options.path.startsWith('/items/users/')) {
      payload = <String, dynamic>{
        'data': <String, dynamic>{
          'id': options.path.split('/').last,
          'phone': '+919999999999',
          ...bodyMap,
        },
      };
    } else {
      payload = <String, dynamic>{'data': <String, dynamic>{}};
    }

    return ResponseBody.fromString(
      jsonEncode(payload),
      200,
      headers: <String, List<String>>{
        Headers.contentTypeHeader: <String>[Headers.jsonContentType],
      },
    );
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const sampleProduct = Product(
    id: 'prod-101',
    name: 'Keychron K2 Pro Keyboard',
    slug: 'keychron-k2-pro',
    category: 'Peripherals',
    brand: 'Keychron',
    mrp: 9999,
    salePrice: 8499,
    stockQty: 5,
    inStock: true,
    keySpecs: <String, String>{
      'Switch': 'Brown',
      'Connectivity': 'Wireless',
    },
    fullSpecs: <String, String>{
      'Battery': '4000mAh',
    },
    boxContents: <String>['Keyboard', 'USB-C Cable'],
  );

  Future<({ProviderContainer container, _TestCmsAdapter adapter})> pumpApp(
    WidgetTester tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final storage = LocalStorageService(preferences: prefs);
    final adapter = _TestCmsAdapter(const <Product>[sampleProduct]);
    final dio = Dio(BaseOptions(baseUrl: 'https://cms.example.test'))
      ..httpClientAdapter = adapter;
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
        appPackageVersionProvider.overrideWith((_) async => '1.0.0'),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const CircuitryShopApp(),
      ),
    );
    await tester.pumpAndSettle();
    return (container: container, adapter: adapter);
  }

  group('4-tab navigation & Lazy Phone OTP Login gating', () {
    testWidgets(
      'ExploreScreen renders cleanly without Container color/decoration assertion',
      (tester) async {
        await pumpApp(tester);
        expect(tester.takeException(), isNull);

        for (final container in tester.widgetList<Container>(
          find.byType(Container),
        )) {
          expect(
            container.color == null || container.decoration == null,
            isTrue,
            reason: 'Container must not specify both color and decoration',
          );
        }
      },
    );
    testWidgets(
      'navigates Explore, Product Detail, Cart, and Checkout without triggering LazyLoginSheet',
      (tester) async {
        await pumpApp(tester);

        // Starts on Explore with 4 bottom nav destinations and no login sheet
        expect(find.text('Explore Gear & Deals'), findsOneWidget);
        expect(find.text('Quick Sign In'), findsNothing);
        expect(find.text('Keychron K2 Pro Keyboard'), findsOneWidget);

        // Switch to Services tab: no login sheet
        await tester.tap(find.text('Services').last);
        await tester.pumpAndSettle();
        expect(find.text('Home Repair'), findsOneWidget);
        expect(find.text('Quick Sign In'), findsNothing);

        // Switch to Cart tab: empty cart, no login sheet
        await tester.tap(find.text('Cart').last);
        await tester.pumpAndSettle();
        expect(find.text('Your cart is empty'), findsOneWidget);
        expect(find.text('Quick Sign In'), findsNothing);

        // Back to Explore -> open Product Detail -> no login sheet
        await tester.tap(find.text('Explore').last);
        await tester.pumpAndSettle();
        final productTitle = find.text('Keychron K2 Pro Keyboard');
        await tester.scrollUntilVisible(
          productTitle,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(productTitle);
        await tester.pumpAndSettle();
        await tester.tap(productTitle);
        await tester.pumpAndSettle();
        expect(find.text('Product Details'), findsOneWidget);
        expect(find.text('Quick Sign In'), findsNothing);

        // Tap Order Now -> adds to cart and pushes Checkout without login sheet
        await tester.tap(find.byKey(const Key('pdp_order_now_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Checkout'), findsOneWidget);
        expect(find.text('Quick Sign In'), findsNothing);

        // Navigate back to Cart -> tap Proceed to Checkout -> still no login sheet
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Back'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Cart').last);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('cart_proceed_checkout_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Checkout'), findsOneWidget);
        expect(find.text('Quick Sign In'), findsNothing);
      },
    );

    testWidgets(
      'triggers LazyLoginSheet on Orders tab when logged out and keeps Settings accessible after dismissal',
      (tester) async {
        await pumpApp(tester);

        // Tapping Orders tab while logged out triggers LazyLoginSheet
        await tester.tap(find.text('Orders').last);
        await tester.pumpAndSettle();
        expect(find.text('Quick Sign In'), findsOneWidget);

        // Dismiss LazyLoginSheet
        await tester.tap(find.byTooltip('Close Sign In'));
        await tester.pumpAndSettle();
        expect(find.text('Quick Sign In'), findsNothing);

        // Orders screen shows logged-out CTA and top-right Settings icon stays accessible
        expect(
          find.text('Sign in to view your orders & repairs'),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('orders_settings_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Settings & Legal'), findsOneWidget);
      },
    );

    testWidgets(
      'triggers LazyLoginSheet on Book Technician in Services when logged out',
      (tester) async {
        await pumpApp(tester);

        await tester.tap(find.text('Services').last);
        await tester.pumpAndSettle();

        // Fill required visit address & contact fields
        final pincodeField = find.byKey(const Key('services_pincode_field'));
        await tester.scrollUntilVisible(
          pincodeField,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.enterText(
          find.byKey(const Key('services_name_field')),
          'Aarav Sharma',
        );
        await tester.enterText(
          find.byKey(const Key('services_phone_field')),
          '9876543210',
        );
        await tester.enterText(
          find.byKey(const Key('services_address_field')),
          '12 MP Nagar, Bhopal',
        );
        await tester.enterText(pincodeField, '462001');
        await tester.pumpAndSettle();

        final bookBtn = find.byKey(const Key('services_book_technician_btn'));
        await tester.ensureVisible(bookBtn);
        await tester.pumpAndSettle();
        await tester.tap(bookBtn);
        await tester.pumpAndSettle();

        expect(find.text('Quick Sign In'), findsOneWidget);
      },
    );

    testWidgets(
      'triggers LazyLoginSheet on Confirm Order Request in Checkout when logged out even with blank phone, then auto-fills AppUser.phone',
      (tester) async {
        final app = await pumpApp(tester);

        // Add item and open Checkout via PDP Order Now
        final productTitle = find.text('Keychron K2 Pro Keyboard');
        await tester.scrollUntilVisible(
          productTitle,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(productTitle);
        await tester.pumpAndSettle();
        await tester.tap(productTitle);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('pdp_order_now_btn')));
        await tester.pumpAndSettle();

        // Fill delivery details EXCEPT phone (leave blank) + 12-digit UTR
        await tester.enterText(
          find.byKey(const Key('checkout_name_field')),
          'Aarav Sharma',
        );
        await tester.enterText(
          find.byKey(const Key('checkout_address_field')),
          '12 MP Nagar, Bhopal',
        );
        await tester.enterText(
          find.byKey(const Key('checkout_pincode_field')),
          '462001',
        );

        final utrField = find.byKey(const Key('checkout_utr_field'));
        await tester.scrollUntilVisible(
          utrField,
          250,
          scrollable: find
              .descendant(
                of: find.byKey(const Key('checkout_list_view')),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.ensureVisible(utrField);
        await tester.pumpAndSettle();
        await tester.enterText(utrField, '412345678901');
        await tester.pumpAndSettle();

        // Tapping Confirm Order Request opens LazyLoginSheet immediately without forcing phone pre-entry
        await tester.tap(find.byKey(const Key('checkout_confirm_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Quick Sign In'), findsOneWidget);

        // Complete OTP verification using reviewer credentials
        await tester.enterText(
          find.byKey(const Key('lazy_login_phone_field')),
          AppConfig.reviewerTestPhone,
        );
        await tester.tap(find.byKey(const Key('lazy_login_send_otp_btn')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('lazy_login_otp_field')),
          AppConfig.reviewerStaticOtp,
        );
        await tester.tap(find.byKey(const Key('lazy_login_verify_btn')));
        await tester.pumpAndSettle();

        // Phone is auto-filled from AppUser.phone and order submits cleanly
        expect(find.text('Order Confirmed'), findsOneWidget);
        expect(app.adapter.lastOrderPayload?['phone'], '+919999999999');
      },
    );
  });
}
