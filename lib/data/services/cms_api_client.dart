import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/config/app_config.dart';
import '../../core/utils/formatters.dart';
import '../models/app_settings.dart';
import '../models/app_user.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/service_booking.dart';
import 'local_storage_service.dart';

class CmsApiException implements Exception {
  const CmsApiException(
    this.message, {
    this.statusCode,
    this.isNetworkError = false,
  });

  final String message;
  final int? statusCode;
  final bool isNetworkError;

  @override
  String toString() => 'CmsApiException($statusCode): $message';
}

class CmsApiClient {
  CmsApiClient({
    Dio? dio,
    this._localStorage,
    String? baseUrl,
    String? backendType,
    String? publicToken,
    String? supabaseAnonKey,
    bool? enableMockFallback,
  })  : _baseUrl = _normalizeBaseUrl(baseUrl ?? AppConfig.cmsBaseUrl),
        _backendType =
            (backendType ?? AppConfig.cmsBackendType).trim().toLowerCase(),
        _publicToken = publicToken ?? AppConfig.cmsPublicToken,
        _supabaseAnonKey = supabaseAnonKey ?? AppConfig.supabaseAnonKey,
        _enableMockFallback =
            enableMockFallback ?? AppConfig.enableMockFallback,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: _normalizeBaseUrl(baseUrl ?? AppConfig.cmsBaseUrl),
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 12),
                sendTimeout: const Duration(seconds: 12),
              ),
            );

  final Dio _dio;
  final LocalStorageService? _localStorage;
  final String _baseUrl;
  final String _backendType;
  final String _publicToken;
  final String _supabaseAnonKey;
  final bool _enableMockFallback;

  bool _lastProductsUsedFallback = false;
  bool get lastProductsUsedFallback => _lastProductsUsedFallback;

  bool get _isSupabase => _backendType == 'supabase';

  static String _normalizeBaseUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.endsWith('/')) {
      return trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  Options _requestOptions({
    String? authToken,
    Map<String, dynamic>? extraHeaders,
  }) {
    final headers = <String, dynamic>{
      'Accept': 'application/json',
      ...?extraHeaders,
    };

    if (_isSupabase) {
      if (_supabaseAnonKey.isNotEmpty) {
        headers['apikey'] = _supabaseAnonKey;
      }
      final token = (authToken != null && authToken.isNotEmpty)
          ? authToken
          : (_supabaseAnonKey.isNotEmpty ? _supabaseAnonKey : _publicToken);
      if (token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
      headers['Prefer'] = 'return=representation';
    } else {
      final token = (authToken != null && authToken.isNotEmpty)
          ? authToken
          : _publicToken;
      if (token.isNotEmpty) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    return Options(headers: headers);
  }

  // ---------------------------------------------------------------------------
  // App Settings
  // ---------------------------------------------------------------------------

  Future<AppSettings> fetchAppSettings() async {
    try {
      final response = await _dio.get<dynamic>(
        _isSupabase ? '/rest/v1/app_settings' : '/items/app_settings/1',
        queryParameters: _isSupabase
            ? const <String, dynamic>{'id': 'eq.1', 'limit': 1}
            : null,
        options: _requestOptions(),
      );

      final item = _unwrapSingleObject(response.data);
      if (item != null) {
        final settings = AppSettings.fromJson(item);
        await _localStorage?.saveCachedAppSettings(settings);
        return settings;
      }
      if (_enableMockFallback) {
        return await _localStorage?.loadCachedAppSettings() ??
            AppSettings.defaults();
      }
      throw const CmsApiException('App settings not found.', statusCode: 404);
    } on DioException catch (e) {
      if (_isClientValidationError(e) && e.response?.statusCode != 404) {
        throw _toApiException(e);
      }
      if (_enableMockFallback) {
        return await _localStorage?.loadCachedAppSettings() ??
            AppSettings.defaults();
      }
      throw _toApiException(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Products
  // ---------------------------------------------------------------------------

  Future<List<Product>> fetchProducts() async {
    try {
      final response = await _dio.get<dynamic>(
        _isSupabase ? '/rest/v1/products' : '/items/products',
        queryParameters: _isSupabase
            ? const <String, dynamic>{
                'is_active': 'eq.true',
                'order': 'created_at.desc',
              }
            : const <String, dynamic>{
                'filter[is_active][_eq]': true,
                'limit': -1,
              },
        options: _requestOptions(),
      );

      final items = _unwrapObjectList(response.data);
      final products = items.map(Product.fromJson).toList(growable: false);
      _lastProductsUsedFallback = false;
      await _localStorage?.saveCachedProducts(products);
      return products;
    } on DioException catch (e) {
      if (_isClientValidationError(e) && e.response?.statusCode != 404) {
        throw _toApiException(e);
      }
      if (_enableMockFallback) {
        _lastProductsUsedFallback = true;
        final cached = await _localStorage?.loadCachedProducts();
        if (cached != null && cached.isNotEmpty) {
          return cached;
        }
        return sampleCatalogProducts;
      }
      throw _toApiException(e);
    }
  }

  Future<Product?> fetchProductById(String id) async {
    try {
      final response = await _dio.get<dynamic>(
        _isSupabase ? '/rest/v1/products' : '/items/products/$id',
        queryParameters: _isSupabase
            ? <String, dynamic>{'id': 'eq.$id', 'limit': 1}
            : null,
        options: _requestOptions(),
      );

      final item = _unwrapSingleObject(response.data);
      if (item != null) {
        return Product.fromJson(item);
      }
      return null;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        if (_enableMockFallback) {
          return _findFallbackProduct(id);
        }
        return null;
      }
      if (_isClientValidationError(e)) {
        throw _toApiException(e);
      }
      if (_enableMockFallback) {
        return _findFallbackProduct(id);
      }
      throw _toApiException(e);
    }
  }

  Future<Product?> _findFallbackProduct(String id) async {
    final cached = await _localStorage?.loadCachedProducts();
    if (cached != null) {
      for (final p in cached) {
        if (p.id == id || p.slug == id) {
          return p;
        }
      }
    }
    for (final p in sampleCatalogProducts) {
      if (p.id == id || p.slug == id) {
        return p;
      }
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // File Upload (/files)
  // ---------------------------------------------------------------------------

  Future<String> uploadFile(
    Uint8List bytes, {
    required String fileName,
    String mimeType = 'image/webp',
    String? authToken,
  }) async {
    try {
      if (_isSupabase) {
        final safeName = '${DateTime.now().millisecondsSinceEpoch}_$fileName';
        final response = await _dio.post<dynamic>(
          '/storage/v1/object/uploads/$safeName',
          data: Stream.fromIterable(<List<int>>[bytes]),
          options: _requestOptions(
            authToken: authToken,
            extraHeaders: <String, dynamic>{
              'Content-Type': mimeType,
            },
          ),
        );
        final data = _unwrapSingleObject(response.data);
        final key = (data?['Key'] ?? data?['key'] ?? 'uploads/$safeName')
            .toString();
        return '$_baseUrl/storage/v1/object/public/$key';
      }

      final formData = FormData.fromMap(<String, dynamic>{
        'file': MultipartFile.fromBytes(
          bytes,
          filename: fileName,
          contentType: DioMediaType.parse(mimeType),
        ),
      });

      final response = await _dio.post<dynamic>(
        '/files',
        data: formData,
        options: _requestOptions(authToken: authToken),
      );

      final item = _unwrapSingleObject(response.data);
      final fileId = item?['id']?.toString();
      if (fileId != null && fileId.isNotEmpty) {
        return '$_baseUrl/assets/$fileId';
      }
      final url = item?['url']?.toString();
      if (url != null && url.isNotEmpty) {
        return url;
      }
      throw const CmsApiException('Upload succeeded without a file ID.');
    } on DioException catch (e) {
      if (_isClientValidationError(e)) {
        throw _toApiException(e);
      }
      if (_enableMockFallback) {
        return 'local-upload://$fileName';
      }
      throw _toApiException(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Orders
  // ---------------------------------------------------------------------------

  Future<Order> createOrder(
    Order order, {
    String? authToken,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        _isSupabase ? '/rest/v1/orders' : '/items/orders',
        data: order.toCreatePayload(),
        options: _requestOptions(authToken: authToken),
      );

      final item = _unwrapSingleObject(response.data);
      final created = item != null ? Order.fromJson(item) : order;
      await _localStorage?.saveLocalOrder(created);
      return created;
    } on DioException catch (e) {
      if (_isClientValidationError(e)) {
        throw _toApiException(e);
      }
      if (_enableMockFallback) {
        final demoOrder = order.copyWith(
          id: order.id.isNotEmpty
              ? order.id
              : 'demo-ord-${DateTime.now().millisecondsSinceEpoch}',
          isLocalDemo: true,
        );
        await _localStorage?.saveLocalOrder(demoOrder);
        return demoOrder;
      }
      throw _toApiException(e);
    }
  }

  Future<List<Order>> fetchUserOrders(
    String userId, {
    String? authToken,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        _isSupabase ? '/rest/v1/orders' : '/items/orders',
        queryParameters: _isSupabase
            ? <String, dynamic>{
                'user_id': 'eq.$userId',
                'order': 'created_at.desc',
              }
            : <String, dynamic>{
                'filter[user_id][_eq]': userId,
                'sort': '-created_at',
              },
        options: _requestOptions(authToken: authToken),
      );

      final remote = _unwrapObjectList(response.data)
          .map(Order.fromJson)
          .toList(growable: false);
      final local =
          await _localStorage?.loadLocalOrders(userId: userId) ?? <Order>[];
      final merged = _mergeById(
        remote,
        local.where((o) => o.isLocalDemo).toList(growable: false),
        (o) => o.orderCode,
      );
      await _localStorage?.saveLocalOrders(merged);
      return merged;
    } on DioException catch (e) {
      if (_isClientValidationError(e) && e.response?.statusCode != 404) {
        throw _toApiException(e);
      }
      if (_enableMockFallback) {
        return await _localStorage?.loadLocalOrders(userId: userId) ??
            const <Order>[];
      }
      throw _toApiException(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Service Bookings
  // ---------------------------------------------------------------------------

  Future<ServiceBooking> createServiceBooking(
    ServiceBooking booking, {
    String? authToken,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        _isSupabase
            ? '/rest/v1/service_bookings'
            : '/items/service_bookings',
        data: booking.toCreatePayload(),
        options: _requestOptions(authToken: authToken),
      );

      final item = _unwrapSingleObject(response.data);
      final created = item != null ? ServiceBooking.fromJson(item) : booking;
      await _localStorage?.saveLocalBooking(created);
      return created;
    } on DioException catch (e) {
      if (_isClientValidationError(e)) {
        throw _toApiException(e);
      }
      if (_enableMockFallback) {
        final demoBooking = booking.copyWith(
          id: booking.id.isNotEmpty
              ? booking.id
              : 'demo-srv-${DateTime.now().millisecondsSinceEpoch}',
          isLocalDemo: true,
        );
        await _localStorage?.saveLocalBooking(demoBooking);
        return demoBooking;
      }
      throw _toApiException(e);
    }
  }

  Future<List<ServiceBooking>> fetchUserBookings(
    String userId, {
    String? authToken,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        _isSupabase
            ? '/rest/v1/service_bookings'
            : '/items/service_bookings',
        queryParameters: _isSupabase
            ? <String, dynamic>{
                'user_id': 'eq.$userId',
                'order': 'created_at.desc',
              }
            : <String, dynamic>{
                'filter[user_id][_eq]': userId,
                'sort': '-created_at',
              },
        options: _requestOptions(authToken: authToken),
      );

      final remote = _unwrapObjectList(response.data)
          .map(ServiceBooking.fromJson)
          .toList(growable: false);
      final local =
          await _localStorage?.loadLocalBookings(userId: userId) ??
              <ServiceBooking>[];
      final merged = _mergeById(
        remote,
        local.where((b) => b.isLocalDemo).toList(growable: false),
        (b) => b.bookingCode,
      );
      await _localStorage?.saveLocalBookings(merged);
      return merged;
    } on DioException catch (e) {
      if (_isClientValidationError(e) && e.response?.statusCode != 404) {
        throw _toApiException(e);
      }
      if (_enableMockFallback) {
        return await _localStorage?.loadLocalBookings(userId: userId) ??
            const <ServiceBooking>[];
      }
      throw _toApiException(e);
    }
  }

  // ---------------------------------------------------------------------------
  // Phone OTP Auth & User Profile
  // ---------------------------------------------------------------------------

  Future<void> sendOtp(String phone) async {
    if (!Formatters.isValidIndianPhone(phone)) {
      throw const CmsApiException(
        'Enter a valid 10-digit Indian mobile number.',
        statusCode: 400,
      );
    }
    final normalized = Formatters.normalizeTenDigitPhone(phone);

    // Play Store reviewer test account skips external SMS gateway.
    if (normalized == AppConfig.reviewerTestPhone) {
      return;
    }

    try {
      await _dio.post<dynamic>(
        _isSupabase ? '/auth/v1/otp' : '/auth/send-otp',
        data: <String, dynamic>{'phone': '+91$normalized'},
        options: _requestOptions(),
      );
    } on DioException catch (e) {
      if (_isClientValidationError(e) && e.response?.statusCode != 404) {
        throw _toApiException(e);
      }
      if (_enableMockFallback) {
        return;
      }
      throw _toApiException(e);
    }
  }

  Future<AppUser> verifyOtp(String phone, String otp) async {
    if (!Formatters.isValidIndianPhone(phone)) {
      throw const CmsApiException(
        'Enter a valid 10-digit Indian mobile number.',
        statusCode: 400,
      );
    }
    final normalized = Formatters.normalizeTenDigitPhone(phone);
    final trimmedOtp = otp.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(trimmedOtp)) {
      throw const CmsApiException(
        'Enter a valid 6-digit OTP.',
        statusCode: 400,
      );
    }

    if (normalized == AppConfig.reviewerTestPhone) {
      if (trimmedOtp != AppConfig.reviewerStaticOtp) {
        throw const CmsApiException(
          'Invalid OTP. Please verify and try again.',
          statusCode: 401,
        );
      }
      final reviewerUser = AppUser(
        id: '00000000-0000-4000-8000-999999999999',
        phone: '+91$normalized',
        name: 'Play Store Reviewer',
        createdAt: DateTime.now(),
        authToken: 'reviewer-session-token',
      );
      await _localStorage?.saveUser(reviewerUser);
      return reviewerUser;
    }

    try {
      final response = await _dio.post<dynamic>(
        _isSupabase ? '/auth/v1/verify' : '/auth/verify-otp',
        data: <String, dynamic>{
          'phone': '+91$normalized',
          'token': trimmedOtp,
          'otp': trimmedOtp,
          if (_isSupabase) 'type': 'sms',
        },
        options: _requestOptions(),
      );

      final payload = _unwrapSingleObject(response.data);
      final userMap = payload?['user'] is Map
          ? Map<String, dynamic>.from(payload!['user'] as Map)
          : payload;
      if (userMap != null && (userMap['id'] != null || userMap['phone'] != null)) {
        final token =
            (payload?['access_token'] ?? payload?['auth_token'] ?? '')
                .toString();
        final parsed = AppUser.fromJson(userMap).copyWith(
          authToken: token.isNotEmpty ? token : null,
        );
        if (parsed.isBlocked) {
          throw const CmsApiException(
            'Your account has been suspended. Please contact support.',
            statusCode: 403,
          );
        }
        await _localStorage?.saveUser(parsed);
        return parsed;
      }
      throw const CmsApiException('Unexpected authentication response.');
    } on DioException catch (e) {
      if (_isClientValidationError(e) && e.response?.statusCode != 404) {
        throw _toApiException(e);
      }
      if (_enableMockFallback) {
        final existing = await _localStorage?.loadUser();
        final mockUser = (existing != null &&
                Formatters.normalizeTenDigitPhone(existing.phone) == normalized)
            ? existing
            : AppUser(
                id: '00000000-0000-4000-8000-00$normalized',
                phone: '+91$normalized',
                name: 'Customer',
                createdAt: DateTime.now(),
                authToken: 'dev-session-$normalized',
              );
        if (mockUser.isBlocked) {
          throw const CmsApiException(
            'Your account has been suspended. Please contact support.',
            statusCode: 403,
          );
        }
        await _localStorage?.saveUser(mockUser);
        return mockUser;
      }
      throw _toApiException(e);
    }
  }

  Future<AppUser> updateUserAddresses(
    String userId,
    List<SavedAddress> addresses, {
    String? name,
    String? authToken,
  }) async {
    final payload = <String, dynamic>{
      'saved_addresses': addresses.map((e) => e.toJson()).toList(),
      'name': ?name,
    };

    try {
      final response = await _dio.patch<dynamic>(
        _isSupabase ? '/rest/v1/users' : '/items/users/$userId',
        queryParameters:
            _isSupabase ? <String, dynamic>{'id': 'eq.$userId'} : null,
        data: payload,
        options: _requestOptions(authToken: authToken),
      );
      final updatedMap = _unwrapSingleObject(response.data);
      if (updatedMap != null) {
        final user = AppUser.fromJson(updatedMap).copyWith(authToken: authToken);
        await _localStorage?.saveUser(user);
        return user;
      }
    } on DioException catch (e) {
      if (_isClientValidationError(e) && e.response?.statusCode != 404) {
        throw _toApiException(e);
      }
      if (!_enableMockFallback) {
        throw _toApiException(e);
      }
    }

    final existing = await _localStorage?.loadUser();
    final updated = (existing ??
            AppUser(
              id: userId,
              phone: '',
              createdAt: DateTime.now(),
              authToken: authToken,
            ))
        .copyWith(
      savedAddresses: addresses,
      name: name ?? existing?.name,
    );
    await _localStorage?.saveUser(updated);
    return updated;
  }

  Future<void> updateFcmToken(
    String userId,
    String fcmToken, {
    String? authToken,
  }) async {
    try {
      await _dio.patch<dynamic>(
        _isSupabase ? '/rest/v1/users' : '/items/users/$userId',
        queryParameters:
            _isSupabase ? <String, dynamic>{'id': 'eq.$userId'} : null,
        data: <String, dynamic>{'fcm_token': fcmToken},
        options: _requestOptions(authToken: authToken),
      );
    } on DioException catch (e) {
      if (_isClientValidationError(e) && e.response?.statusCode != 404) {
        throw _toApiException(e);
      }
      if (!_enableMockFallback) {
        throw _toApiException(e);
      }
    }
  }

  Future<void> deleteAccount(
    String userId, {
    String? authToken,
  }) async {
    try {
      await _dio.delete<dynamic>(
        _isSupabase ? '/rest/v1/users' : '/items/users/$userId',
        queryParameters:
            _isSupabase ? <String, dynamic>{'id': 'eq.$userId'} : null,
        options: _requestOptions(authToken: authToken),
      );
      await _localStorage?.clearSessionOnAccountDelete();
    } on DioException catch (e) {
      if (_isClientValidationError(e) && e.response?.statusCode != 404) {
        throw _toApiException(e);
      }
      if (!_enableMockFallback && e.response?.statusCode != 404) {
        throw _toApiException(e);
      }
      await _localStorage?.clearSessionOnAccountDelete();
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers & Deterministic Offline Sample Catalog
  // ---------------------------------------------------------------------------

  bool _isClientValidationError(DioException e) {
    final code = e.response?.statusCode;
    return code != null && code >= 400 && code < 500;
  }

  CmsApiException _toApiException(DioException e) {
    final code = e.response?.statusCode;
    final data = e.response?.data;
    String? serverMsg;
    if (data is Map) {
      if (data['errors'] is List && (data['errors'] as List).isNotEmpty) {
        final first = (data['errors'] as List).first;
        if (first is Map && first['message'] != null) {
          serverMsg = first['message'].toString();
        }
      }
      serverMsg ??= (data['message'] ?? data['error'] ?? data['hint'])?.toString();
    } else if (data is String && data.trim().isNotEmpty) {
      serverMsg = data.trim();
    }

    final isNetwork = code == null &&
        (e.type == DioExceptionType.connectionError ||
            e.type == DioExceptionType.connectionTimeout ||
            e.type == DioExceptionType.receiveTimeout ||
            e.type == DioExceptionType.sendTimeout ||
            e.type == DioExceptionType.unknown);

    return CmsApiException(
      serverMsg ??
          (isNetwork
              ? 'Unable to reach store server. Check your internet connection.'
              : 'Request failed (HTTP ${code ?? 'error'}).'),
      statusCode: code,
      isNetworkError: isNetwork,
    );
  }

  Map<String, dynamic>? _unwrapSingleObject(dynamic data) {
    if (data is Map<String, dynamic>) {
      final inner = data['data'];
      if (inner is Map<String, dynamic>) {
        return inner;
      }
      if (inner is Map) {
        return Map<String, dynamic>.from(inner);
      }
      if (inner is List && inner.isNotEmpty && inner.first is Map) {
        return Map<String, dynamic>.from(inner.first as Map);
      }
      return data;
    }
    if (data is Map) {
      return _unwrapSingleObject(Map<String, dynamic>.from(data));
    }
    if (data is List && data.isNotEmpty && data.first is Map) {
      return Map<String, dynamic>.from(data.first as Map);
    }
    return null;
  }

  List<Map<String, dynamic>> _unwrapObjectList(dynamic data) {
    if (data is Map && data['data'] is List) {
      return (data['data'] as List)
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
    }
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
    }
    return const <Map<String, dynamic>>[];
  }

  List<T> _mergeById<T>(
    List<T> primary,
    List<T> secondary,
    String Function(T item) keyFn,
  ) {
    final seen = <String>{};
    final result = <T>[];
    for (final item in primary) {
      final k = keyFn(item);
      if (seen.add(k)) {
        result.add(item);
      }
    }
    for (final item in secondary) {
      final k = keyFn(item);
      if (seen.add(k)) {
        result.add(item);
      }
    }
    return result;
  }

  static const List<Product> sampleCatalogProducts = <Product>[
    Product(
      id: '11111111-1111-4111-8111-111111111101',
      name: 'Keychron K2 Pro Hot-Swappable Mechanical Keyboard',
      slug: 'keychron-k2-pro-mechanical-keyboard',
      category: 'Peripherals',
      brand: 'Keychron',
      mrp: 11499,
      salePrice: 8999,
      stockQty: 12,
      inStock: true,
      keySpecs: <String, String>{
        'Layout': '75% (84 Keys)',
        'Switches': 'Gateron G Pro Red',
        'Connectivity': 'Bluetooth 5.1 / USB-C',
        'Battery': '4000 mAh',
      },
      fullSpecs: <String, String>{
        'Layout': '75% Compact 84-Key',
        'Keycaps': 'Double-shot PBT OSA Profile',
        'Firmware': 'QMK / VIA Programmable',
        'Polling Rate': '1000 Hz Wired / 90 Hz BT',
        'Compatibility': 'Windows, macOS, Linux',
        'Weight': '1070 g',
      },
      boxContents: <String>[
        'Keychron K2 Pro Keyboard',
        'Braided USB-C Cable',
        'Keycap & Switch Puller',
        'Extra macOS/Windows Keycaps',
        'User Manual',
      ],
      warrantyText: '1 Year Official India Warranty',
      countryOfOrigin: 'China',
      images: <String>[],
      isActive: true,
    ),
    Product(
      id: '11111111-1111-4111-8111-111111111102',
      name: 'Samsung 990 EVO 1TB NVMe M.2 PCIe 4.0 SSD',
      slug: 'samsung-990-evo-1tb-nvme-ssd',
      category: 'Storage',
      brand: 'Samsung',
      mrp: 11999,
      salePrice: 7499,
      stockQty: 18,
      inStock: true,
      keySpecs: <String, String>{
        'Capacity': '1 TB',
        'Interface': 'PCIe 4.0 x4 / 5.0 x2',
        'Read Speed': '5000 MB/s',
        'Form Factor': 'M.2 2280',
      },
      fullSpecs: <String, String>{
        'Sequential Read': 'Up to 5,000 MB/s',
        'Sequential Write': 'Up to 4,200 MB/s',
        'NAND Type': 'Samsung V-NAND TLC',
        'Controller': 'Samsung Piccolo',
        'Encryption': 'AES 256-bit Full Disk',
        'TBW': '600 TBW',
      },
      boxContents: <String>[
        'Samsung 990 EVO 1TB SSD',
        'Warranty & Installation Leaflet',
      ],
      warrantyText: '5 Years Samsung India Warranty',
      countryOfOrigin: 'South Korea',
      images: <String>[],
      isActive: true,
    ),
    Product(
      id: '11111111-1111-4111-8111-111111111103',
      name: 'Anker 735 GaNPrime 65W 3-Port Fast Charger',
      slug: 'anker-735-ganprime-65w-charger',
      category: 'Accessories',
      brand: 'Anker',
      mrp: 4999,
      salePrice: 3499,
      stockQty: 25,
      inStock: true,
      keySpecs: <String, String>{
        'Output': '65W Max PD 3.0',
        'Ports': '2x USB-C, 1x USB-A',
        'Technology': 'GaNPrime ActiveShield 2.0',
        'Plug': 'Indian BIS 2-Pin',
      },
      fullSpecs: <String, String>{
        'Input': '100-240V ~ 1.8A 50-60Hz',
        'Single USB-C Max': '65W PPS',
        'Dual Port Split': '45W + 20W',
        'Dimensions': '38 x 29 x 66 mm',
        'Weight': '132 g',
        'BIS Certified': 'Yes (IS 13252)',
      },
      boxContents: <String>[
        'Anker 735 65W GaN Charger',
        'Welcome Guide',
      ],
      warrantyText: '18 Months Anker India Replacement Warranty',
      countryOfOrigin: 'Vietnam',
      images: <String>[],
      isActive: true,
    ),
    Product(
      id: '11111111-1111-4111-8111-111111111104',
      name: 'Sony WH-CH720N Wireless Noise Cancelling Headphones',
      slug: 'sony-wh-ch720n-anc-headphones',
      category: 'Audio',
      brand: 'Sony',
      mrp: 14990,
      salePrice: 9490,
      stockQty: 9,
      inStock: true,
      keySpecs: <String, String>{
        'ANC': 'Dual Noise Sensor V1',
        'Battery': 'Up to 35 Hrs (ANC On)',
        'Weight': '192 g',
        'Multipoint': '2 Devices Bluetooth 5.2',
      },
      fullSpecs: <String, String>{
        'Driver Unit': '30 mm Dynamic',
        'Processor': 'Integrated Processor V1',
        'Quick Charge': '3 min = 1 hr playback',
        'Voice Assistant': 'Google / Alexa / Siri',
        'Wired Mode': '3.5 mm Audio Cable Included',
      },
      boxContents: <String>[
        'Sony WH-CH720N Headphones',
        'USB-C Charging Cable',
        '3.5 mm Aux Cable',
        'Warranty Card',
      ],
      warrantyText: '1 Year Sony India Warranty',
      countryOfOrigin: 'Vietnam',
      images: <String>[],
      isActive: true,
    ),
    Product(
      id: '11111111-1111-4111-8111-111111111105',
      name: 'APC Back-UPS BX600C-IN 600VA / 360W Power Backup',
      slug: 'apc-bx600c-in-600va-ups',
      category: 'Power',
      brand: 'APC',
      mrp: 4299,
      salePrice: 3199,
      stockQty: 7,
      inStock: true,
      keySpecs: <String, String>{
        'Capacity': '600VA / 360W',
        'Sockets': '3x Indian 6A Outlets',
        'AVR': 'Automatic Voltage Regulation',
        'Backup': '15-25 min Router/PC',
      },
      fullSpecs: <String, String>{
        'Input Voltage': '145 - 290V AC',
        'Transfer Time': '6 ms typical',
        'Battery Type': '12V 7Ah Sealed Lead-Acid',
        'Surge Protection': '156 Joules',
        'Net Weight': '4.5 kg',
      },
      boxContents: <String>[
        'APC BX600C-IN UPS Unit',
        'User Manual & Warranty Card',
      ],
      warrantyText: '2 Years On-Site APC India Warranty',
      countryOfOrigin: 'India',
      images: <String>[],
      isActive: true,
    ),
    Product(
      id: '11111111-1111-4111-8111-111111111106',
      name: 'TP-Link Archer AX53 AX3000 Dual-Band Wi-Fi 6 Router',
      slug: 'tp-link-archer-ax53-wifi6-router',
      category: 'Networking',
      brand: 'TP-Link',
      mrp: 6999,
      salePrice: 4499,
      stockQty: 0,
      inStock: false,
      keySpecs: <String, String>{
        'Wi-Fi Standard': 'Wi-Fi 6 (802.11ax)',
        'Speed': 'AX3000 Dual-Band',
        'Ports': '1x Gigabit WAN + 4x LAN',
        'Antennas': '4x High-Gain External',
      },
      fullSpecs: <String, String>{
        '5 GHz Band': '2402 Mbps (160 MHz)',
        '2.4 GHz Band': '574 Mbps',
        'Security': 'WPA3 + HomeShield',
        'Mesh Support': 'OneMesh Compatible',
        'Processor': 'Dual-Core CPU',
      },
      boxContents: <String>[
        'Archer AX53 Router',
        'Power Adapter',
        'RJ45 Ethernet Cable',
        'Quick Installation Guide',
      ],
      warrantyText: '3 Years TP-Link India Warranty',
      countryOfOrigin: 'India',
      images: <String>[],
      isActive: true,
    ),
  ];
}
