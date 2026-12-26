import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:circuitry_shop/core/config/app_config.dart';
import 'package:circuitry_shop/data/models/app_settings.dart';
import 'package:circuitry_shop/data/models/app_user.dart';
import 'package:circuitry_shop/data/models/cart_item.dart';
import 'package:circuitry_shop/data/models/order.dart';
import 'package:circuitry_shop/data/models/product.dart';
import 'package:circuitry_shop/data/models/service_booking.dart';
import 'package:circuitry_shop/data/providers/app_providers.dart';
import 'package:circuitry_shop/data/providers/auth_provider.dart';
import 'package:circuitry_shop/data/services/cms_api_client.dart';
import 'package:circuitry_shop/data/services/local_storage_service.dart';
import 'package:circuitry_shop/data/services/push_notification_service.dart';

class _CapturedRequest {
  _CapturedRequest({
    required this.method,
    required this.path,
    required this.bodyText,
  });

  final String method;
  final String path;
  final String bodyText;

  Map<String, dynamic> get jsonBody =>
      jsonDecode(bodyText) as Map<String, dynamic>;
}

typedef _AdapterHandler = Future<ResponseBody> Function(
  RequestOptions options,
  String bodyText,
);

class _MockDioAdapter implements HttpClientAdapter {
  _MockDioAdapter(this._handler);

  final _AdapterHandler _handler;
  final List<_CapturedRequest> captured = <_CapturedRequest>[];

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
    final bodyText = chunks.isEmpty ? '' : utf8.decode(chunks);
    captured.add(
      _CapturedRequest(
        method: options.method,
        path: options.path,
        bodyText: bodyText,
      ),
    );
    return _handler(options, bodyText);
  }
}

ResponseBody _jsonResponse(Object data, {int status = 200}) {
  return ResponseBody.fromString(
    jsonEncode(data),
    status,
    headers: <String, List<String>>{
      Headers.contentTypeHeader: <String>[Headers.jsonContentType],
    },
  );
}

void main() {
  group('Product.fromJson tolerant box_contents & model parsing', () {
    test('parses box_contents from List, newline String, and JSON String', () {
      final fromList = Product.fromJson(<String, dynamic>{
        'id': 'p1',
        'name': 'Router',
        'slug': 'router',
        'mrp': 2000,
        'sale_price': 1500,
        'stock_qty': 4,
        'box_contents': <String>['Router', 'Power Adapter'],
      });
      expect(fromList.boxContents, <String>['Router', 'Power Adapter']);
      expect(fromList.discountPercent, 25);
      expect(fromList.isAvailable, isTrue);

      final fromNewlines = Product.fromJson(<String, dynamic>{
        'id': 'p2',
        'name': 'SSD',
        'slug': 'ssd',
        'mrp': 5000,
        'sale_price': 5000,
        'stock_qty': 0,
        'box_contents': 'NVMe Drive\nMounting Screw\r\nQuick Guide',
      });
      expect(
        fromNewlines.boxContents,
        <String>['NVMe Drive', 'Mounting Screw', 'Quick Guide'],
      );
      expect(fromNewlines.discountPercent, 0);
      expect(fromNewlines.isAvailable, isFalse);

      final fromJsonString = Product.fromJson(<String, dynamic>{
        'id': 'p3',
        'name': 'Mouse',
        'slug': 'mouse',
        'mrp': 1000,
        'sale_price': 800,
        'stock_qty': 2,
        'box_contents': '["Mouse","USB Receiver"]',
      });
      expect(fromJsonString.boxContents, <String>['Mouse', 'USB Receiver']);
    });
  });

  group('CmsApiClient with mocked Dio adapter', () {
    Future<({CmsApiClient client, _MockDioAdapter adapter, LocalStorageService storage})>
        buildClient({
      required _AdapterHandler handler,
      bool enableMockFallback = true,
    }) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorageService(preferences: prefs);
      final adapter = _MockDioAdapter(handler);
      final dio = Dio(BaseOptions(baseUrl: 'https://cms.example.test'));
      dio.httpClientAdapter = adapter;
      final client = CmsApiClient(
        dio: dio,
        localStorage: storage,
        baseUrl: 'https://cms.example.test',
        enableMockFallback: enableMockFallback,
      );
      return (client: client, adapter: adapter, storage: storage);
    }

    test('fetchProducts & fetchAppSettings parse Directus data envelopes',
        () async {
      final ctx = await buildClient(
        handler: (options, _) async {
          if (options.path == '/items/products') {
            return _jsonResponse(<String, dynamic>{
              'data': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'prod-1',
                  'name': 'Solder Station',
                  'slug': 'solder-station',
                  'category': 'Tools',
                  'brand': 'Hakko',
                  'mrp': 4000,
                  'sale_price': 3200,
                  'stock_qty': 5,
                  'in_stock': true,
                  'box_contents': 'Iron\nStand',
                },
              ],
            });
          }
          if (options.path == '/items/app_settings/1') {
            return _jsonResponse(<String, dynamic>{
              'data': <String, dynamic>{
                'min_supported_version': '1.2.0',
                'serviceable_pincodes': <String>['462001', '462002'],
                'shop_open_time': '10:00',
                'shop_close_time': '20:00',
                'store_banner_text': 'Festive Offer',
              },
            });
          }
          return _jsonResponse(<String, dynamic>{'data': null}, status: 404);
        },
      );

      final products = await ctx.client.fetchProducts();
      expect(products.length, 1);
      expect(products.single.id, 'prod-1');
      expect(products.single.boxContents, <String>['Iron', 'Stand']);
      expect(ctx.client.lastProductsUsedFallback, isFalse);

      final settings = await ctx.client.fetchAppSettings();
      expect(settings.minSupportedVersion, '1.2.0');
      expect(settings.serviceablePincodes, <String>['462001', '462002']);
      expect(settings.storeBannerText, 'Festive Offer');
    });

    test('createOrder & createServiceBooking omit DB-generated call_link/whatsapp_link',
        () async {
      final ctx = await buildClient(
        handler: (options, bodyText) async {
          final parsed = jsonDecode(bodyText) as Map<String, dynamic>;
          if (options.path == '/items/orders') {
            return _jsonResponse(<String, dynamic>{
              'data': <String, dynamic>{
                ...parsed,
                'id': 'server-ord-1',
                'call_link': 'tel:+919876543210',
                'whatsapp_link': 'https://wa.me/919876543210',
                'created_at': '2026-01-15T10:30:00Z',
              },
            });
          }
          if (options.path == '/items/service_bookings') {
            return _jsonResponse(<String, dynamic>{
              'data': <String, dynamic>{
                ...parsed,
                'id': 'server-srv-1',
                'call_link': 'tel:+919876543210',
                'whatsapp_link': 'https://wa.me/919876543210',
                'created_at': '2026-01-15T11:00:00Z',
              },
            });
          }
          return _jsonResponse(<String, dynamic>{}, status: 404);
        },
      );

      final order = Order(
        id: '',
        orderCode: 'ORD-2600001',
        userId: 'user-1',
        customerName: 'Aarav Sharma',
        phone: '+919876543210',
        address: '12 MP Nagar, Bhopal',
        pincode: '462001',
        items: const <OrderItem>[
          OrderItem(
            productId: 'prod-1',
            productName: 'Solder Station',
            unitPrice: 3200,
            quantity: 1,
          ),
        ],
        totalAmount: 3200,
        advancePaid: 200,
        codBalance: 3000,
        utrNumber: '123456789012',
        createdAt: DateTime(2026, 1, 15),
      );

      final createdOrder = await ctx.client.createOrder(order);
      expect(createdOrder.id, 'server-ord-1');
      final orderPayload = ctx.adapter.captured[0].jsonBody;
      expect(orderPayload.containsKey('call_link'), isFalse);
      expect(orderPayload.containsKey('whatsapp_link'), isFalse);
      expect(orderPayload.containsKey('created_at'), isFalse);
      expect(orderPayload.containsKey('updated_at'), isFalse);
      expect(orderPayload.containsKey('id'), isFalse);
      expect(orderPayload['utr_number'], '123456789012');

      final booking = ServiceBooking(
        id: '',
        bookingCode: 'SRV-2600001',
        userId: 'user-1',
        customerName: 'Aarav Sharma',
        phone: '+919876543210',
        address: '12 MP Nagar, Bhopal',
        pincode: '462001',
        deviceType: 'Laptop',
        issueDescription: 'No display output',
        preferredSlot: 'Tomorrow, 11:00 AM - 1:00 PM',
        visitingCharge: 199,
        createdAt: DateTime(2026, 1, 15),
      );

      final createdBooking = await ctx.client.createServiceBooking(booking);
      expect(createdBooking.id, 'server-srv-1');
      final bookingPayload = ctx.adapter.captured[1].jsonBody;
      expect(bookingPayload.containsKey('call_link'), isFalse);
      expect(bookingPayload.containsKey('whatsapp_link'), isFalse);
      expect(bookingPayload.containsKey('created_at'), isFalse);
      expect(bookingPayload.containsKey('updated_at'), isFalse);
      expect(bookingPayload.containsKey('id'), isFalse);
    });

    test('propagates HTTP 4xx validation error even with mock fallback enabled',
        () async {
      final ctx = await buildClient(
        enableMockFallback: true,
        handler: (_, _) async => _jsonResponse(
          <String, dynamic>{
            'errors': <Map<String, String>>[
              <String, String>{'message': 'Insufficient stock for SKU'},
            ],
          },
          status: 422,
        ),
      );

      final order = Order(
        id: '',
        orderCode: 'ORD-ERR',
        userId: 'user-1',
        customerName: 'Test',
        phone: '+919876543210',
        address: 'Bhopal',
        pincode: '462001',
        items: const <OrderItem>[],
        totalAmount: 500,
        advancePaid: 200,
        codBalance: 300,
        utrNumber: '123456789012',
        createdAt: DateTime(2026, 1, 15),
      );

      await expectLater(
        () => ctx.client.createOrder(order),
        throwsA(
          isA<CmsApiException>()
              .having((e) => e.statusCode, 'statusCode', 422)
              .having(
                (e) => e.message,
                'message',
                'Insufficient stock for SKU',
              ),
        ),
      );
    });

    test('falls back to sample catalog & defaults when CMS is unreachable',
        () async {
      final ctx = await buildClient(
        enableMockFallback: true,
        handler: (options, _) async {
          throw DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
            message: 'Connection refused',
          );
        },
      );

      final products = await ctx.client.fetchProducts();
      expect(products, isNotEmpty);
      expect(ctx.client.lastProductsUsedFallback, isTrue);

      final settings = await ctx.client.fetchAppSettings();
      expect(settings.minSupportedVersion, AppSettings.defaults().minSupportedVersion);
      expect(settings.serviceablePincodes, AppConfig.serviceablePincodes);
    });

    test('reviewer test phone 9999999999 & static OTP 123456 flow skips SMS',
        () async {
      final ctx = await buildClient(
        enableMockFallback: false,
        handler: (options, _) async {
          throw StateError('Should not call HTTP for reviewer test account');
        },
      );

      await ctx.client.sendOtp(AppConfig.reviewerTestPhone);
      expect(ctx.adapter.captured, isEmpty);

      await expectLater(
        () => ctx.client.verifyOtp(AppConfig.reviewerTestPhone, '000000'),
        throwsA(
          isA<CmsApiException>().having((e) => e.statusCode, 'statusCode', 401),
        ),
      );

      final reviewer = await ctx.client.verifyOtp(
        AppConfig.reviewerTestPhone,
        AppConfig.reviewerStaticOtp,
      );
      expect(reviewer.phone, '+919999999999');
      expect(reviewer.authToken, isNotEmpty);
      expect(ctx.adapter.captured, isEmpty);

      final persisted = await ctx.storage.loadUser();
      expect(persisted?.id, reviewer.id);
    });

    test(
        'deleteAccount with enableMockFallback=false throws CmsApiException on HTTP 500 and preserves local session',
        () async {
      final ctx = await buildClient(
        enableMockFallback: false,
        handler: (options, _) async {
          if (options.method == 'DELETE') {
            return _jsonResponse(
              <String, dynamic>{'message': 'Internal server error'},
              status: 500,
            );
          }
          return _jsonResponse(<String, dynamic>{}, status: 200);
        },
      );

      final seedUser = AppUser(
        id: 'u-500',
        phone: '+919876543210',
        name: 'Aarav',
        createdAt: DateTime(2026, 1, 1),
        authToken: 'tok-500',
      );
      await ctx.storage.saveUser(seedUser);
      await ctx.storage.saveCart(<CartItem>[
        const CartItem(
          product: Product(
            id: 'p-500',
            name: 'Cable',
            slug: 'cable',
            category: 'Accessories',
            brand: 'Anker',
            mrp: 500,
            salePrice: 400,
            stockQty: 5,
            inStock: true,
          ),
          quantity: 1,
        ),
      ]);

      await expectLater(
        () => ctx.client.deleteAccount('u-500', authToken: 'tok-500'),
        throwsA(
          isA<CmsApiException>().having((e) => e.statusCode, 'statusCode', 500),
        ),
      );

      expect((await ctx.storage.loadUser())?.id, 'u-500');
      expect((await ctx.storage.loadCart()).length, 1);
    });
  });

  group('AuthNotifier.deleteAccount session & storage wipe', () {
    test('deletes remote user and clears user, cart, orders, and bookings',
        () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final prefs = await SharedPreferences.getInstance();
      final storage = LocalStorageService(preferences: prefs);

      final adapter = _MockDioAdapter((options, _) async {
        if (options.method == 'DELETE' && options.path == '/items/users/u-99') {
          return _jsonResponse(<String, dynamic>{}, status: 204);
        }
        return _jsonResponse(<String, dynamic>{}, status: 200);
      });

      final dio = Dio(BaseOptions(baseUrl: 'https://cms.example.test'));
      dio.httpClientAdapter = adapter;
      final apiClient = CmsApiClient(
        dio: dio,
        localStorage: storage,
        baseUrl: 'https://cms.example.test',
      );

      final seedUser = AppUser(
        id: 'u-99',
        phone: '+919876543210',
        name: 'Aarav',
        createdAt: DateTime(2026, 1, 1),
        authToken: 'tok-99',
      );
      await storage.saveUser(seedUser);
      await storage.saveCart(<CartItem>[
        const CartItem(
          product: Product(
            id: 'p-1',
            name: 'Cable',
            slug: 'cable',
            category: 'Accessories',
            brand: 'Anker',
            mrp: 500,
            salePrice: 400,
            stockQty: 5,
            inStock: true,
          ),
          quantity: 1,
        ),
      ]);
      await storage.saveLocalOrder(
        Order(
          id: 'o-1',
          orderCode: 'ORD-1',
          userId: 'u-99',
          customerName: 'Aarav',
          phone: '+919876543210',
          address: 'Bhopal',
          pincode: '462001',
          items: const <OrderItem>[],
          totalAmount: 400,
          advancePaid: 200,
          codBalance: 200,
          createdAt: DateTime(2026, 1, 1),
        ),
      );
      await storage.saveLocalBooking(
        ServiceBooking(
          id: 'b-1',
          bookingCode: 'SRV-1',
          userId: 'u-99',
          customerName: 'Aarav',
          phone: '+919876543210',
          address: 'Bhopal',
          pincode: '462001',
          deviceType: 'Laptop',
          issueDescription: 'Fan noise',
          preferredSlot: '10:00 AM',
          visitingCharge: 199,
          createdAt: DateTime(2026, 1, 1),
        ),
      );

      final container = ProviderContainer(
        overrides: <Override>[
          localStorageServiceProvider.overrideWithValue(storage),
          cmsApiClientProvider.overrideWithValue(apiClient),
        ],
      );
      addTearDown(container.dispose);

      final loadedUser = await container.read(authProvider.future);
      expect(loadedUser?.id, 'u-99');

      await container.read(authProvider.notifier).deleteAccount();

      expect(container.read(authProvider).valueOrNull, isNull);
      expect(
        adapter.captured.any(
          (r) => r.method == 'DELETE' && r.path == '/items/users/u-99',
        ),
        isTrue,
      );
      expect(await storage.loadUser(), isNull);
      expect(await storage.loadCart(), isEmpty);
      expect(await storage.loadLocalOrders(), isEmpty);
      expect(await storage.loadLocalBookings(), isEmpty);
    });
  });

  group('PushNotificationService payload building & parsing', () {
    test('builds and parses shop-owner FCM payloads for orders and bookings',
        () {
      final apiClient = CmsApiClient(
        dio: Dio(BaseOptions(baseUrl: 'https://cms.example.test')),
      );
      final service = PushNotificationService(apiClient: apiClient);

      final order = Order(
        id: 'o-10',
        orderCode: 'ORD-26010',
        userId: 'u-1',
        customerName: 'Priya Verma',
        phone: '+91 98765 43210',
        address: 'Arera Colony, Bhopal',
        pincode: '462016',
        items: const <OrderItem>[],
        totalAmount: 2499,
        advancePaid: 200,
        codBalance: 2299,
        createdAt: DateTime(2026, 1, 15),
      );

      final orderAlert = service.buildOrderAlertPayload(order);
      expect(orderAlert.type, 'new_order');
      expect(orderAlert.title, 'New Order #ORD-26010');
      expect(orderAlert.callLink, 'tel:+919876543210');
      expect(orderAlert.whatsappLink, 'https://wa.me/919876543210');
      expect(orderAlert.body, contains('₹2,499'));

      final fcmMsg = orderAlert.toFcmTopicMessage();
      final msgBody = fcmMsg['message'] as Map<String, dynamic>;
      expect(msgBody['topic'], 'shop_owner_alerts');

      final parsedOrder = service.parseAlertPayload(msgBody);
      expect(parsedOrder, isNotNull);
      expect(parsedOrder!.type, 'new_order');
      expect(parsedOrder.code, 'ORD-26010');
      expect(parsedOrder.whatsappLink, 'https://wa.me/919876543210');
      expect(parsedOrder.amount, 2499.0);

      final booking = ServiceBooking(
        id: 'b-20',
        bookingCode: 'SRV-26020',
        userId: 'u-1',
        customerName: 'Rohan Das',
        phone: '09123456789',
        address: 'Kolar Road, Bhopal',
        pincode: '462016',
        deviceType: 'Desktop PC',
        issueDescription: 'PSU replacement',
        preferredSlot: 'Tomorrow 11 AM',
        visitingCharge: 199,
        createdAt: DateTime(2026, 1, 15),
      );

      final bookingAlert = service.buildBookingAlertPayload(booking);
      expect(bookingAlert.type, 'new_booking');
      expect(bookingAlert.title, 'New Repair Booking #SRV-26020');
      expect(bookingAlert.whatsappLink, 'https://wa.me/919123456789');
      expect(bookingAlert.body, contains('₹199'));

      expect(service.parseAlertPayload(const <String, dynamic>{}), isNull);
    });
  });
}
