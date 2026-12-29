import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:circuitry_shop/core/config/app_config.dart';
import 'package:circuitry_shop/core/theme/app_theme.dart';
import 'package:circuitry_shop/data/models/app_user.dart';
import 'package:circuitry_shop/data/models/order.dart';
import 'package:circuitry_shop/data/models/product.dart';
import 'package:circuitry_shop/data/providers/app_providers.dart';
import 'package:circuitry_shop/data/providers/auth_provider.dart';
import 'package:circuitry_shop/data/providers/cart_provider.dart';
import 'package:circuitry_shop/data/services/cms_api_client.dart';
import 'package:circuitry_shop/data/services/local_storage_service.dart';
import 'package:circuitry_shop/features/checkout/checkout_screen.dart';
import 'package:circuitry_shop/features/checkout/order_confirmation_view.dart';
import 'package:circuitry_shop/features/settings/settings_sheet.dart';
import 'package:circuitry_shop/main.dart';

class _ComplianceCmsAdapter implements HttpClientAdapter {
  _ComplianceCmsAdapter({
    required this.minSupportedVersion,
    required this.shopOpenTime,
    required this.shopCloseTime,
  });

  final String minSupportedVersion;
  final String shopOpenTime;
  final String shopCloseTime;
  bool deleteCalled = false;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (options.method == 'DELETE' && options.path.startsWith('/items/users/')) {
      deleteCalled = true;
      return ResponseBody.fromString('{}', 204);
    }

    Object payload;
    if (options.path == '/items/app_settings/1') {
      payload = <String, dynamic>{
        'data': <String, dynamic>{
          'min_supported_version': minSupportedVersion,
          'serviceable_pincodes': AppConfig.serviceablePincodes,
          'shop_open_time': shopOpenTime,
          'shop_close_time': shopCloseTime,
          'store_banner_text': 'Test Banner',
        },
      };
    } else if (options.path == '/items/products') {
      payload = <String, dynamic>{'data': <Map<String, dynamic>>[]};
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

List<String> _installUrlLauncherMock() {
  final launchedUrls = <String>[];
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  // Mock legacy/default MethodChannel (plugins.flutter.io/url_launcher)
  const methodChannel = MethodChannel('plugins.flutter.io/url_launcher');
  messenger.setMockMethodCallHandler(methodChannel, (call) async {
    if (call.method == 'canLaunch') {
      return true;
    }
    if (call.method == 'launch' || call.method == 'launchUrl') {
      final args = call.arguments;
      if (args is Map && args['url'] is String) {
        launchedUrls.add(args['url'] as String);
      } else if (args is String) {
        launchedUrls.add(args);
      }
      return true;
    }
    return null;
  });

  // Mock url_launcher_android Pigeon channels
  const androidLaunchChannel = BasicMessageChannel<Object?>(
    'dev.flutter.pigeon.url_launcher_android.UrlLauncherApi.launchUrl',
    StandardMessageCodec(),
  );
  const androidCanLaunchChannel = BasicMessageChannel<Object?>(
    'dev.flutter.pigeon.url_launcher_android.UrlLauncherApi.canLaunchUrl',
    StandardMessageCodec(),
  );
  messenger.setMockDecodedMessageHandler<Object?>(
    androidLaunchChannel,
    (message) async {
      if (message is List && message.isNotEmpty && message.first is String) {
        launchedUrls.add(message.first as String);
      }
      return <Object?>[true];
    },
  );
  messenger.setMockDecodedMessageHandler<Object?>(
    androidCanLaunchChannel,
    (_) async => <Object?>[true],
  );

  // Mock url_launcher_linux Pigeon channels (launchUrl returns null on success)
  const linuxLaunchChannel = BasicMessageChannel<Object?>(
    'dev.flutter.pigeon.url_launcher_linux.UrlLauncherApi.launchUrl',
    StandardMessageCodec(),
  );
  const linuxCanLaunchChannel = BasicMessageChannel<Object?>(
    'dev.flutter.pigeon.url_launcher_linux.UrlLauncherApi.canLaunchUrl',
    StandardMessageCodec(),
  );
  messenger.setMockDecodedMessageHandler<Object?>(
    linuxLaunchChannel,
    (message) async {
      if (message is List && message.isNotEmpty && message.first is String) {
        launchedUrls.add(message.first as String);
      }
      return <Object?>[null];
    },
  );
  messenger.setMockDecodedMessageHandler<Object?>(
    linuxCanLaunchChannel,
    (_) async => <Object?>[true],
  );

  addTearDown(() {
    messenger.setMockMethodCallHandler(methodChannel, null);
    messenger.setMockDecodedMessageHandler<Object?>(androidLaunchChannel, null);
    messenger.setMockDecodedMessageHandler<Object?>(
      androidCanLaunchChannel,
      null,
    );
    messenger.setMockDecodedMessageHandler<Object?>(linuxLaunchChannel, null);
    messenger.setMockDecodedMessageHandler<Object?>(
      linuxCanLaunchChannel,
      null,
    );
  });

  return launchedUrls;
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const testProduct = Product(
    id: 'p-1',
    name: 'Samsung 990 PRO 1TB NVMe SSD',
    slug: 'samsung-990-pro',
    category: 'Storage',
    brand: 'Samsung',
    mrp: 12000,
    salePrice: 9500,
    stockQty: 4,
    inStock: true,
  );

  Future<({ProviderContainer container, _ComplianceCmsAdapter adapter})>
      createTestScope({
    AppUser? seedUser,
    String minSupportedVersion = '1.0.0',
    String shopOpenTime = '10:00',
    String shopCloseTime = '20:00',
  }) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final storage = LocalStorageService(preferences: prefs);
    if (seedUser != null) {
      await storage.saveUser(seedUser);
    }

    final adapter = _ComplianceCmsAdapter(
      minSupportedVersion: minSupportedVersion,
      shopOpenTime: shopOpenTime,
      shopCloseTime: shopCloseTime,
    );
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
    return (container: container, adapter: adapter);
  }

  group('Checkout UPI intent, collapsible QR, and 12-digit UTR proof gate', () {
    testWidgets(
      'displays ₹200 breakdown, launches UPI intent, expands QR, and gates Confirm Order Request on 12-digit UTR',
      (tester) async {
        final launchedUrls = _installUrlLauncherMock();
        final scope = await createTestScope();
        addTearDown(scope.container.dispose);

        scope.container.read(cartProvider.notifier).addItem(testProduct);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: scope.container,
            child: MaterialApp(
              theme: AppTheme.light(),
              home: const CheckoutScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // ₹200 advance & ₹9,300 COD balance breakdown
        expect(find.text('₹9,500'), findsOneWidget);
        expect(find.text('-₹200'), findsOneWidget);
        expect(find.text('₹9,300'), findsOneWidget);

        // Confirm Order Request starts disabled without proof
        FilledButton confirmButton() => tester.widget<FilledButton>(
              find.byKey(const Key('checkout_confirm_btn')),
            );
        expect(confirmButton().onPressed, isNull);

        final checkoutScrollable = find
            .descendant(
              of: find.byKey(const Key('checkout_list_view')),
              matching: find.byType(Scrollable),
            )
            .first;

        // Tap Pay ₹200 via UPI App -> launches upi://pay?pa=...&am=200&cu=INR
        final upiBtn = find.byKey(const Key('checkout_pay_upi_btn'));
        await tester.scrollUntilVisible(
          upiBtn,
          250,
          scrollable: checkoutScrollable,
        );
        await tester.tap(upiBtn);
        await tester.pumpAndSettle();

        expect(launchedUrls, isNotEmpty);
        final launchedUri = Uri.parse(launchedUrls.last);
        expect(launchedUri.scheme, 'upi');
        expect(launchedUri.host, 'pay');
        expect(launchedUri.queryParameters['pa'], AppConfig.merchantUpiId);
        expect(launchedUri.queryParameters['am'], '200');
        expect(launchedUri.queryParameters['cu'], 'INR');

        // Collapsible QR code expands to reveal merchant UPI ID
        expect(find.text('UPI ID: ${AppConfig.merchantUpiId}'), findsNothing);
        final qrTile = find.byKey(const Key('checkout_qr_expansion'));
        await tester.scrollUntilVisible(
          qrTile,
          250,
          scrollable: checkoutScrollable,
        );
        await tester.tap(find.text('Paying from another phone? Show QR Code'));
        await tester.pumpAndSettle();
        expect(find.text('UPI ID: ${AppConfig.merchantUpiId}'), findsOneWidget);

        // Short (<12 digit) UTR keeps Confirm button disabled
        final utrField = find.byKey(const Key('checkout_utr_field'));
        await tester.scrollUntilVisible(
          utrField,
          250,
          scrollable: checkoutScrollable,
        );
        await tester.enterText(utrField, '12345678901');
        await tester.pumpAndSettle();
        expect(confirmButton().onPressed, isNull);

        // Valid 12-digit UTR unlocks Confirm Order Request
        await tester.enterText(utrField, '412345678901');
        await tester.pumpAndSettle();
        expect(confirmButton().onPressed, isNotNull);
      },
    );
  });

  group('Shop-hours-aware OrderConfirmationView', () {
    Order sampleOrder() => Order(
          id: 'o-1',
          orderCode: 'ORD-26901',
          userId: 'u-1',
          customerName: 'Aarav',
          phone: '+919876543210',
          address: 'Bhopal',
          pincode: '462001',
          items: const <OrderItem>[],
          totalAmount: 9500,
          advancePaid: 200,
          codBalance: 9300,
          utrNumber: '412345678901',
          createdAt: DateTime(2026, 1, 15, 12),
        );

    testWidgets(
      'shows 15-minute callback message inside shop hours & launches WhatsApp',
      (tester) async {
        final launchedUrls = _installUrlLauncherMock();
        final now = DateTime.now();
        final openHour = (now.hour + 23) % 24; // 1h ago (wrap-safe)
        final closeHour = (now.hour + 2) % 24; // 2h ahead (wrap-safe)
        final scope = await createTestScope(
          shopOpenTime: '${openHour.toString().padLeft(2, '0')}:00',
          shopCloseTime: '${closeHour.toString().padLeft(2, '0')}:00',
        );
        addTearDown(scope.container.dispose);

        await tester.runAsync(
          () => scope.container.read(appSettingsProvider.future),
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: scope.container,
            child: MaterialApp(
              theme: AppTheme.light(),
              home: Scaffold(
                body: OrderConfirmationView.order(order: sampleOrder()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Request Received — we will verify and call you within 15 minutes.',
          ),
          findsOneWidget,
        );

        final waBtn = find.byKey(const Key('confirmation_whatsapp_btn'));
        await tester.scrollUntilVisible(
          waBtn,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(waBtn);
        await tester.pumpAndSettle();

        expect(launchedUrls, isNotEmpty);
        expect(launchedUrls.last, startsWith('https://wa.me/91'));
      },
    );

    testWidgets('shows next-day opening message outside shop hours',
        (tester) async {
      final now = DateTime.now();
      final outsideStart = (now.hour + 12) % 24;
      final outsideEnd = (outsideStart + 1) % 24;
      final openStr = '${outsideStart.toString().padLeft(2, '0')}:00';
      final closeStr = '${outsideEnd.toString().padLeft(2, '0')}:00';

      final scope = await createTestScope(
        shopOpenTime: openStr,
        shopCloseTime: closeStr,
      );
      addTearDown(scope.container.dispose);

      await tester.runAsync(
        () => scope.container.read(appSettingsProvider.future),
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: scope.container,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Scaffold(
              body: OrderConfirmationView.order(order: sampleOrder()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('currently closed'),
        findsOneWidget,
      );
      expect(
        find.textContaining('after $openStr tomorrow'),
        findsOneWidget,
      );
    });
  });

  group('SettingsSheet Indian E-Commerce compliance & Delete Account', () {
    testWidgets(
      'displays Consumer Protection fields and Delete Account wipes auth + cart',
      (tester) async {
        final seedUser = AppUser(
          id: 'u-77',
          phone: '+919876543210',
          name: 'Aarav',
          createdAt: DateTime(2026, 1, 1),
          authToken: 'tok-77',
        );
        final scope = await createTestScope(seedUser: seedUser);
        addTearDown(scope.container.dispose);

        await tester.runAsync(() => scope.container.read(authProvider.future));
        scope.container.read(cartProvider.notifier).addItem(testProduct);
        expect(scope.container.read(cartProvider).isEmpty, isFalse);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: scope.container,
            child: MaterialApp(
              theme: AppTheme.light(),
              home: Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: ElevatedButton(
                      onPressed: () => showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => const SettingsSheet(),
                      ),
                      child: const Text('Open Settings'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Settings'));
        await tester.pumpAndSettle();

        // Indian Consumer Protection Rules fields (rendered in RichText)
        expect(
          find.textContaining(AppConfig.legalBusinessName, findRichText: true),
          findsOneWidget,
        );
        expect(
          find.textContaining(AppConfig.registeredAddress, findRichText: true),
          findsOneWidget,
        );
        expect(
          find.textContaining(AppConfig.grievanceOfficerName, findRichText: true),
          findsOneWidget,
        );
        expect(find.text('Privacy Policy'), findsOneWidget);
        expect(find.text('Terms of Service'), findsOneWidget);

        // Delete Account flow with confirmation dialog
        final deleteBtn = find.text('Delete Account');
        await tester.scrollUntilVisible(
          deleteBtn,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();

        expect(find.text('Confirm Account Deletion'), findsOneWidget);
        await tester.tap(find.text('Delete Permanently'));
        await tester.pumpAndSettle();

        expect(scope.adapter.deleteCalled, isTrue);
        expect(scope.container.read(authProvider).valueOrNull, isNull);
        expect(scope.container.read(cartProvider).isEmpty, isTrue);
      },
    );
  });

  group('Startup ForceUpdateScreen gate', () {
    testWidgets(
      'blocks app navigation when installed version < minSupportedVersion',
      (tester) async {
        final scope = await createTestScope(minSupportedVersion: '2.0.0');
        addTearDown(scope.container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: scope.container,
            child: const CircuitryShopApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Update Required'), findsOneWidget);
        expect(find.text('v1.0.0'), findsOneWidget);
        expect(find.text('v2.0.0'), findsOneWidget);
        expect(find.text('Update on Play Store'), findsOneWidget);
        expect(find.text('Explore Gear & Deals'), findsNothing);
      },
    );
  });
}
