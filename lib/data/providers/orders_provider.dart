import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../../core/utils/formatters.dart';
import '../models/cart_item.dart';
import '../models/order.dart';
import '../models/service_booking.dart';
import '../services/image_compression_service.dart';
import 'app_providers.dart';
import 'auth_provider.dart';

class OrdersAndBookingsState {
  const OrdersAndBookingsState({
    this.orders = const <Order>[],
    this.bookings = const <ServiceBooking>[],
  });

  final List<Order> orders;
  final List<ServiceBooking> bookings;

  Order? findOrderByIdOrCode(String idOrCode) {
    for (final o in orders) {
      if (o.id == idOrCode || o.orderCode == idOrCode) {
        return o;
      }
    }
    return null;
  }

  ServiceBooking? findBookingByIdOrCode(String idOrCode) {
    for (final b in bookings) {
      if (b.id == idOrCode || b.bookingCode == idOrCode) {
        return b;
      }
    }
    return null;
  }

  OrdersAndBookingsState copyWith({
    List<Order>? orders,
    List<ServiceBooking>? bookings,
  }) {
    return OrdersAndBookingsState(
      orders: orders ?? this.orders,
      bookings: bookings ?? this.bookings,
    );
  }
}

class OrdersNotifier extends AsyncNotifier<OrdersAndBookingsState> {
  @override
  Future<OrdersAndBookingsState> build() async {
    final user = await ref.watch(authProvider.future);
    if (user == null) {
      return const OrdersAndBookingsState();
    }
    final apiClient = ref.watch(cmsApiClientProvider);
    final results = await Future.wait<dynamic>(<Future<dynamic>>[
      apiClient.fetchUserOrders(user.id, authToken: user.authToken),
      apiClient.fetchUserBookings(user.id, authToken: user.authToken),
    ]);
    return OrdersAndBookingsState(
      orders: results[0] as List<Order>,
      bookings: results[1] as List<ServiceBooking>,
    );
  }

  Future<void> refresh() async {
    final user = ref.read(authProvider).valueOrNull;
    if (user == null) {
      state = const AsyncData(OrdersAndBookingsState());
      return;
    }
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final apiClient = ref.read(cmsApiClientProvider);
      final results = await Future.wait<dynamic>(<Future<dynamic>>[
        apiClient.fetchUserOrders(user.id, authToken: user.authToken),
        apiClient.fetchUserBookings(user.id, authToken: user.authToken),
      ]);
      return OrdersAndBookingsState(
        orders: results[0] as List<Order>,
        bookings: results[1] as List<ServiceBooking>,
      );
    });
  }

  Future<Order> submitOrder({
    required String customerName,
    required String phone,
    required String address,
    required String pincode,
    required List<CartItem> cartItems,
    required double totalAmount,
    double? advancePaid,
    double? codBalance,
    String? utrNumber,
    CompressedImageResult? paymentScreenshot,
    String? existingProofUrl,
  }) async {
    final user = ref.read(authProvider).valueOrNull;
    if (user == null) {
      throw StateError('Authentication is required before placing an order.');
    }

    final apiClient = ref.read(cmsApiClientProvider);
    String? proofUrl = existingProofUrl;
    if (paymentScreenshot != null) {
      proofUrl = await apiClient.uploadFile(
        paymentScreenshot.bytes,
        fileName: paymentScreenshot.fileName,
        mimeType: paymentScreenshot.mimeType,
        authToken: user.authToken,
      );
    }

    final effectiveAdvance = advancePaid ??
        min(AppConfig.tokenAdvanceAmount.toDouble(), totalAmount);
    final remainingCod =
        codBalance ?? max(0.0, totalAmount - effectiveAdvance);

    final orderItems = cartItems
        .map(
          (c) => OrderItem(
            productId: c.product.id,
            productName: c.product.name,
            unitPrice: c.product.salePrice,
            quantity: c.quantity,
            imageUrl: c.product.images.isNotEmpty ? c.product.images.first : null,
          ),
        )
        .toList(growable: false);

    final normalizedPhone = Formatters.normalizeTenDigitPhone(phone);
    final formattedPhone = normalizedPhone.length == 10
        ? '+91$normalizedPhone'
        : phone.trim();

    final order = Order(
      id: '',
      orderCode: _generateCode('ORD'),
      userId: user.id,
      customerName: customerName.trim(),
      phone: formattedPhone,
      address: address.trim(),
      pincode: pincode.trim(),
      items: orderItems,
      totalAmount: totalAmount,
      advancePaid: effectiveAdvance,
      codBalance: remainingCod,
      paymentProofUrl: proofUrl,
      utrNumber: (utrNumber != null && utrNumber.trim().isNotEmpty)
          ? utrNumber.trim()
          : null,
      status: OrderStatus.pendingCall,
      createdAt: DateTime.now(),
    );

    final created = await apiClient.createOrder(
      order,
      authToken: user.authToken,
    );

    final current = state.valueOrNull ?? const OrdersAndBookingsState();
    state = AsyncData(
      current.copyWith(
        orders: <Order>[created, ...current.orders],
      ),
    );
    return created;
  }

  Future<ServiceBooking> submitBooking({
    required String customerName,
    required String phone,
    required String address,
    required String pincode,
    required String deviceType,
    required String issueDescription,
    required String preferredSlot,
    double? visitingCharge,
    CompressedImageResult? devicePhoto,
    String? existingPhotoUrl,
  }) async {
    final user = ref.read(authProvider).valueOrNull;
    if (user == null) {
      throw StateError(
        'Authentication is required before booking a technician.',
      );
    }

    final apiClient = ref.read(cmsApiClientProvider);
    String? photoUrl = existingPhotoUrl;
    if (devicePhoto != null) {
      photoUrl = await apiClient.uploadFile(
        devicePhoto.bytes,
        fileName: devicePhoto.fileName,
        mimeType: devicePhoto.mimeType,
        authToken: user.authToken,
      );
    }

    final normalizedPhone = Formatters.normalizeTenDigitPhone(phone);
    final formattedPhone = normalizedPhone.length == 10
        ? '+91$normalizedPhone'
        : phone.trim();

    final booking = ServiceBooking(
      id: '',
      bookingCode: _generateCode('SRV'),
      userId: user.id,
      customerName: customerName.trim(),
      phone: formattedPhone,
      address: address.trim(),
      pincode: pincode.trim(),
      deviceType: deviceType.trim(),
      issueDescription: issueDescription.trim(),
      photoUrl: photoUrl,
      preferredSlot: preferredSlot.trim(),
      visitingCharge:
          visitingCharge ?? AppConfig.defaultVisitingCharge.toDouble(),
      status: BookingStatus.pendingCall,
      createdAt: DateTime.now(),
    );

    final created = await apiClient.createServiceBooking(
      booking,
      authToken: user.authToken,
    );

    final current = state.valueOrNull ?? const OrdersAndBookingsState();
    state = AsyncData(
      current.copyWith(
        bookings: <ServiceBooking>[created, ...current.bookings],
      ),
    );
    return created;
  }

  static String _generateCode(String prefix) {
    final now = DateTime.now();
    final suffix = (now.millisecondsSinceEpoch % 100000).toString().padLeft(5, '0');
    return '$prefix-${now.year % 100}$suffix';
  }
}

final ordersProvider =
    AsyncNotifierProvider<OrdersNotifier, OrdersAndBookingsState>(
  OrdersNotifier.new,
);
