import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:circuitry_shop/core/config/app_config.dart';
import 'package:circuitry_shop/core/router/app_router.dart';
import 'package:circuitry_shop/core/theme/app_theme.dart';
import 'package:circuitry_shop/core/utils/formatters.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('AppConfig constants & compliance placeholders', () {
    test('exposes centralized placeholder branding and business rules', () {
      expect(AppConfig.appName, '[PLACEHOLDER_SHOP_NAME]');
      expect(AppConfig.logoAssetPath, 'assets/images/logo_placeholder.png');
      expect(AppConfig.merchantUpiId, '[PLACEHOLDER_MERCHANT_UPI_ID]');
      expect(AppConfig.merchantName, '[PLACEHOLDER_MERCHANT_NAME]');
      expect(AppConfig.supportPhone, '+91[PLACEHOLDER_PHONE]');
      expect(AppConfig.supportWhatsApp, '91[PLACEHOLDER_WHATSAPP]');
      expect(AppConfig.shopHours, '10:00 AM - 8:00 PM');
      expect(AppConfig.tokenAdvanceAmount, 200);
      expect(
        AppConfig.serviceablePincodes,
        equals(<String>['462001', '462003', '462016']),
      );
    });

    test('exposes valid parseable HTTPS legal URLs', () {
      final urls = <String>[
        AppConfig.legalUrls.privacy,
        AppConfig.legalUrls.terms,
        AppConfig.legalUrls.deleteAccount,
        AppConfig.playStoreUrl,
      ];

      for (final raw in urls) {
        final uri = Uri.tryParse(raw);
        expect(uri, isNotNull, reason: 'Failed to parse $raw');
        expect(uri!.scheme, 'https');
        expect(uri.host, isNotEmpty);
        expect(uri.host.contains('['), isFalse);
      }
    });

    test('exposes Indian Consumer Protection & reviewer credentials', () {
      expect(AppConfig.legalBusinessName, isNotEmpty);
      expect(AppConfig.registeredAddress, isNotEmpty);
      expect(AppConfig.gstin, isNotEmpty);
      expect(AppConfig.grievanceOfficerName, isNotEmpty);
      expect(AppConfig.grievanceOfficerEmail, contains('@'));
      expect(AppConfig.grievanceOfficerPhone, startsWith('+91'));

      expect(AppConfig.reviewerTestPhone, '9999999999');
      expect(AppConfig.reviewerStaticOtp, '123456');
    });
  });

  group('AppConfig deep-link builders', () {
    test('buildUpiPaymentUri constructs upi://pay with ₹200 INR defaults', () {
      final uri = AppConfig.buildUpiPaymentUri();
      expect(uri.scheme, 'upi');
      expect(uri.host, 'pay');
      expect(uri.queryParameters['pa'], AppConfig.merchantUpiId);
      expect(uri.queryParameters['pn'], AppConfig.merchantName);
      expect(uri.queryParameters['am'], '200');
      expect(uri.queryParameters['cu'], 'INR');
      expect(uri.queryParameters.containsKey('tn'), isFalse);

      final notedUri = AppConfig.buildUpiPaymentUri(
        amount: 200,
        note: 'Order #ORD-101',
      );
      expect(notedUri.queryParameters['tn'], 'Order #ORD-101');
      expect(notedUri.toString(), startsWith('upi://pay?'));
    });

    test('buildWhatsAppUri uses single 91 prefix and optional message', () {
      final uri = AppConfig.buildWhatsAppUri(message: 'Need order help');
      expect(uri.scheme, 'https');
      expect(uri.host, 'wa.me');
      expect(uri.path, startsWith('/91'));
      expect(uri.path, isNot(startsWith('/9191')));
      expect(uri.queryParameters['text'], 'Need order help');

      final plainUri = AppConfig.buildWhatsAppUri();
      expect(plainUri.queryParameters, isEmpty);
    });

    test('buildTelUri constructs tel URI without whitespace', () {
      final uri = AppConfig.buildTelUri();
      expect(uri.scheme, 'tel');
      final decodedPath = Uri.decodeComponent(uri.path);
      expect(decodedPath, AppConfig.supportPhone.replaceAll(RegExp(r'\s+'), ''));
      expect(decodedPath, isNot(contains(' ')));
    });
  });

  group('Formatters', () {
    test('inr formats whole, grouped, decimal, and negative INR amounts', () {
      expect(Formatters.inr(0), '₹0');
      expect(Formatters.inr(200), '₹200');
      expect(Formatters.inr(1299), '₹1,299');
      expect(Formatters.inr(125000), '₹1,25,000');
      expect(Formatters.inr(199.5), '₹199.50');
      expect(Formatters.inr(-200), '-₹200');
    });

    test('normalizeTenDigitPhone & isValidIndianPhone handle Indian formats', () {
      final validInputs = <String, String>{
        '9999999999': '9999999999',
        '+91 98765 43210': '9876543210',
        '91-8123456789': '8123456789',
        '07012345678': '7012345678',
        '6000000001': '6000000001',
      };
      validInputs.forEach((input, expected) {
        expect(Formatters.normalizeTenDigitPhone(input), expected);
        expect(Formatters.isValidIndianPhone(input), isTrue);
      });

      final invalidInputs = <String>[
        '',
        '5123456789',
        '1234567890',
        '987654321',
        '+9198765432100',
        'abcdefghij',
      ];
      for (final input in invalidInputs) {
        expect(
          Formatters.isValidIndianPhone(input),
          isFalse,
          reason: 'Expected $input to be invalid',
        );
      }
    });

    test('isValidPincode validates 6-digit Indian PIN codes', () {
      expect(Formatters.isValidPincode('462001'), isTrue);
      expect(Formatters.isValidPincode(' 462016 '), isTrue);
      expect(Formatters.isValidPincode('46200'), isFalse);
      expect(Formatters.isValidPincode('4620011'), isFalse);
      expect(Formatters.isValidPincode('46200A'), isFalse);
      expect(Formatters.isValidPincode(''), isFalse);
    });

    test('isValidUtr requires exactly 12 numeric digits', () {
      expect(Formatters.isValidUtr('123456789012'), isTrue);
      expect(Formatters.isValidUtr(' 000111222333 '), isTrue);
      expect(Formatters.isValidUtr('12345678901'), isFalse);
      expect(Formatters.isValidUtr('1234567890123'), isFalse);
      expect(Formatters.isValidUtr('12345678901A'), isFalse);
      expect(Formatters.isValidUtr('1234 5678 9012'), isFalse);
    });

    test('isVersionLower compares semver and ignores +build suffixes', () {
      final cases = <(String, String, bool)>[
        ('1.0.0', '1.0.1', true),
        ('1.0.0+1', '1.0.1+1', true),
        ('1.0.0+99', '1.0.0+100', false),
        ('1.0.0+10', '1.0.0+1', false),
        ('1.2.0', '1.2.0', false),
        ('1.9.9+5', '2.0.0+1', true),
        ('2.0.0', '1.9.9', false),
        ('1.10.0', '1.2.0', false),
        ('1.0.0-beta+1', '1.0.1', true),
        ('', '1.0.0', false),
        ('invalid', '1.0.0', false),
      ];

      for (final (current, minSupported, expected) in cases) {
        expect(
          Formatters.isVersionLower(current, minSupported),
          expected,
          reason: '$current vs $minSupported',
        );
      }
    });

    test('isWithinShopHours checks 24h and 12h shop windows', () {
      final beforeOpen = DateTime(2026, 1, 15, 9, 59);
      final atOpen = DateTime(2026, 1, 15, 10, 0);
      final midDay = DateTime(2026, 1, 15, 15, 30);
      final beforeClose = DateTime(2026, 1, 15, 19, 59);
      final atClose = DateTime(2026, 1, 15, 20, 0);
      final lateNight = DateTime(2026, 1, 15, 22, 15);

      for (final (open, close) in <(String, String)>[
        ('10:00', '20:00'),
        ('10:00 AM', '8:00 PM'),
      ]) {
        expect(Formatters.isWithinShopHours(beforeOpen, open, close), isFalse);
        expect(Formatters.isWithinShopHours(atOpen, open, close), isTrue);
        expect(Formatters.isWithinShopHours(midDay, open, close), isTrue);
        expect(Formatters.isWithinShopHours(beforeClose, open, close), isTrue);
        expect(Formatters.isWithinShopHours(atClose, open, close), isFalse);
        expect(Formatters.isWithinShopHours(lateNight, open, close), isFalse);
      }

      expect(Formatters.isWithinShopHours(midDay, 'bad', '20:00'), isFalse);
    });
  });

  group('AppRoutes & createAppRouter', () {
    test('defines expected route strings and path builders', () {
      expect(AppRoutes.explore, '/explore');
      expect(AppRoutes.services, '/services');
      expect(AppRoutes.cart, '/cart');
      expect(AppRoutes.orders, '/orders');
      expect(AppRoutes.productDetail, '/product/:id');
      expect(AppRoutes.checkout, '/checkout');
      expect(AppRoutes.orderDetail, '/order/:id');
      expect(AppRoutes.forceUpdate, '/force-update');

      expect(AppRoutes.productDetailPath('prod-42'), '/product/prod-42');
      expect(
        AppRoutes.orderDetailPath('ord-9'),
        '/order/ord-9?type=order',
      );
      expect(
        AppRoutes.orderDetailPath('bkg-3', type: 'booking'),
        '/order/bkg-3?type=booking',
      );
    });

    Future<GoRouter> pumpRouterApp(
      WidgetTester tester, {
      String initialLocation = AppRoutes.explore,
      ValueNotifier<int>? cartCount,
      Future<void> Function(BuildContext)? onBeforeSelectOrdersTab,
    }) async {
      final router = createAppRouter(
        initialLocation: initialLocation,
        cartCountListenable: cartCount,
        onBeforeSelectOrdersTab: onBeforeSelectOrdersTab,
        builders: AppRouteBuilders(
          exploreBuilder: (_) => const Scaffold(body: Text('screen:explore')),
          servicesBuilder: (_) => const Scaffold(body: Text('screen:services')),
          cartBuilder: (_) => const Scaffold(body: Text('screen:cart')),
          ordersBuilder: (_) => const Scaffold(body: Text('screen:orders')),
          productDetailBuilder: (_, id) =>
              Scaffold(body: Text('screen:product:$id')),
          checkoutBuilder: (_) => const Scaffold(body: Text('screen:checkout')),
          orderDetailBuilder: (_, id, type) =>
              Scaffold(body: Text('screen:order:$id:$type')),
          forceUpdateBuilder: (_) =>
              const Scaffold(body: Text('screen:force-update')),
        ),
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      );
      await tester.pumpAndSettle();
      return router;
    }

    testWidgets('redirects / to /explore', (tester) async {
      final router = await pumpRouterApp(tester, initialLocation: '/');
      expect(router.routeInformationProvider.value.uri.path, AppRoutes.explore);
      expect(find.text('screen:explore'), findsOneWidget);
    });

    testWidgets('resolves 4 shell tabs, cart badge, and orders pre-hook',
        (tester) async {
      final cartCount = ValueNotifier<int>(3);
      addTearDown(cartCount.dispose);
      var ordersHookCalled = 0;

      final router = await pumpRouterApp(
        tester,
        cartCount: cartCount,
        onBeforeSelectOrdersTab: (_) async {
          ordersHookCalled++;
        },
      );

      expect(find.text('Explore'), findsOneWidget);
      expect(find.text('Services'), findsOneWidget);
      expect(find.text('Cart'), findsOneWidget);
      expect(find.text('Orders'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('screen:explore'), findsOneWidget);

      await tester.tap(find.text('Services'));
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, AppRoutes.services);
      expect(find.text('screen:services'), findsOneWidget);

      await tester.tap(find.text('Cart'));
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, AppRoutes.cart);
      expect(find.text('screen:cart'), findsOneWidget);

      await tester.tap(find.text('Orders'));
      await tester.pumpAndSettle();
      expect(ordersHookCalled, 1);
      expect(router.routeInformationProvider.value.uri.path, AppRoutes.orders);
      expect(find.text('screen:orders'), findsOneWidget);
    });

    testWidgets('resolves 3 stack routes and /force-update cleanly',
        (tester) async {
      final router = await pumpRouterApp(tester);

      router.go(AppRoutes.productDetailPath('sku-101'));
      await tester.pumpAndSettle();
      expect(find.text('screen:product:sku-101'), findsOneWidget);

      router.go(AppRoutes.checkout);
      await tester.pumpAndSettle();
      expect(find.text('screen:checkout'), findsOneWidget);

      router.go(AppRoutes.orderDetailPath('bkg-77', type: 'booking'));
      await tester.pumpAndSettle();
      expect(find.text('screen:order:bkg-77:booking'), findsOneWidget);

      router.go(AppRoutes.forceUpdate);
      await tester.pumpAndSettle();
      expect(find.text('screen:force-update'), findsOneWidget);
    });
  });
}
