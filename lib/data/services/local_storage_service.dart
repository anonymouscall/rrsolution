import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_settings.dart';
import '../models/app_user.dart';
import '../models/cart_item.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/service_booking.dart';

class LocalStorageService {
  LocalStorageService({this._preferences});

  static const String _userKey = 'auth_user_v1';
  static const String _cartKey = 'cart_items_v1';
  static const String _productsKey = 'cached_products_v1';
  static const String _settingsKey = 'cached_app_settings_v1';
  static const String _ordersKey = 'local_orders_v1';
  static const String _bookingsKey = 'local_bookings_v1';

  SharedPreferences? _preferences;

  Future<SharedPreferences> _prefs() async {
    return _preferences ??= await SharedPreferences.getInstance();
  }

  // ---------------------------------------------------------------------------
  // User Session
  // ---------------------------------------------------------------------------

  Future<AppUser?> loadUser() async {
    final prefs = await _prefs();
    final raw = prefs.getString(_userKey);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppUser.fromJson(decoded);
      }
      if (decoded is Map) {
        return AppUser.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> saveUser(AppUser user) async {
    final prefs = await _prefs();
    await prefs.setString(_userKey, jsonEncode(user.toJson()));
  }

  Future<void> clearUser() async {
    final prefs = await _prefs();
    await prefs.remove(_userKey);
  }

  // ---------------------------------------------------------------------------
  // Cart
  // ---------------------------------------------------------------------------

  Future<List<CartItem>> loadCart() async {
    final prefs = await _prefs();
    final raw = prefs.getString(_cartKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <CartItem>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => CartItem.fromJson(Map<String, dynamic>.from(e)))
            .where((item) => item.quantity > 0 && item.product.id.isNotEmpty)
            .toList(growable: false);
      }
    } catch (_) {
      return const <CartItem>[];
    }
    return const <CartItem>[];
  }

  Future<void> saveCart(List<CartItem> items) async {
    final prefs = await _prefs();
    final encoded = jsonEncode(items.map((e) => e.toJson()).toList());
    await prefs.setString(_cartKey, encoded);
  }

  Future<void> clearCart() async {
    final prefs = await _prefs();
    await prefs.remove(_cartKey);
  }

  // ---------------------------------------------------------------------------
  // Cached Catalog & App Settings
  // ---------------------------------------------------------------------------

  Future<List<Product>> loadCachedProducts() async {
    final prefs = await _prefs();
    final raw = prefs.getString(_productsKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <Product>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Product.fromJson(Map<String, dynamic>.from(e)))
            .toList(growable: false);
      }
    } catch (_) {
      return const <Product>[];
    }
    return const <Product>[];
  }

  Future<void> saveCachedProducts(List<Product> products) async {
    final prefs = await _prefs();
    final encoded = jsonEncode(products.map((e) => e.toJson()).toList());
    await prefs.setString(_productsKey, encoded);
  }

  Future<AppSettings?> loadCachedAppSettings() async {
    final prefs = await _prefs();
    final raw = prefs.getString(_settingsKey);
    if (raw == null || raw.trim().isEmpty) {
      return null;
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppSettings.fromJson(decoded);
      }
      if (decoded is Map) {
        return AppSettings.fromJson(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> saveCachedAppSettings(AppSettings settings) async {
    final prefs = await _prefs();
    await prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  // ---------------------------------------------------------------------------
  // Offline / Demo Orders & Service Bookings
  // ---------------------------------------------------------------------------

  Future<List<Order>> loadLocalOrders({String? userId}) async {
    final prefs = await _prefs();
    final raw = prefs.getString(_ordersKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <Order>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final list = decoded
            .whereType<Map>()
            .map((e) => Order.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (userId != null && userId.isNotEmpty) {
          return list
              .where((o) => o.userId == userId || o.userId.isEmpty)
              .toList(growable: false);
        }
        return list;
      }
    } catch (_) {
      return const <Order>[];
    }
    return const <Order>[];
  }

  Future<void> saveLocalOrder(Order order) async {
    final existing = await loadLocalOrders();
    final updated = <Order>[
      order,
      ...existing.where((o) => o.id != order.id && o.orderCode != order.orderCode),
    ];
    await saveLocalOrders(updated);
  }

  Future<void> saveLocalOrders(List<Order> orders) async {
    final prefs = await _prefs();
    await prefs.setString(
      _ordersKey,
      jsonEncode(orders.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<ServiceBooking>> loadLocalBookings({String? userId}) async {
    final prefs = await _prefs();
    final raw = prefs.getString(_bookingsKey);
    if (raw == null || raw.trim().isEmpty) {
      return const <ServiceBooking>[];
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        final list = decoded
            .whereType<Map>()
            .map((e) => ServiceBooking.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (userId != null && userId.isNotEmpty) {
          return list
              .where((b) => b.userId == userId || b.userId.isEmpty)
              .toList(growable: false);
        }
        return list;
      }
    } catch (_) {
      return const <ServiceBooking>[];
    }
    return const <ServiceBooking>[];
  }

  Future<void> saveLocalBooking(ServiceBooking booking) async {
    final existing = await loadLocalBookings();
    final updated = <ServiceBooking>[
      booking,
      ...existing.where(
        (b) => b.id != booking.id && b.bookingCode != booking.bookingCode,
      ),
    ];
    await saveLocalBookings(updated);
  }

  Future<void> saveLocalBookings(List<ServiceBooking> bookings) async {
    final prefs = await _prefs();
    await prefs.setString(
      _bookingsKey,
      jsonEncode(bookings.map((e) => e.toJson()).toList()),
    );
  }

  // ---------------------------------------------------------------------------
  // Account Deletion Wipe
  // ---------------------------------------------------------------------------

  Future<void> clearSessionOnAccountDelete() async {
    final prefs = await _prefs();
    await prefs.remove(_userKey);
    await prefs.remove(_cartKey);
    await prefs.remove(_ordersKey);
    await prefs.remove(_bookingsKey);
  }
}
