import '../../core/utils/formatters.dart';
import '../models/order.dart';
import '../models/service_booking.dart';
import 'cms_api_client.dart';

class ShopOwnerAlertPayload {
  const ShopOwnerAlertPayload({
    required this.type,
    required this.code,
    required this.title,
    required this.body,
    required this.customerName,
    required this.phone,
    required this.callLink,
    required this.whatsappLink,
    this.amount,
  });

  final String type; // 'new_order' | 'new_booking'
  final String code;
  final String title;
  final String body;
  final String customerName;
  final String phone;
  final String callLink;
  final String whatsappLink;
  final double? amount;

  Map<String, dynamic> toFcmTopicMessage({
    String topic = 'shop_owner_alerts',
  }) {
    return <String, dynamic>{
      'message': <String, dynamic>{
        'topic': topic,
        'notification': <String, dynamic>{
          'title': title,
          'body': body,
        },
        'data': <String, String>{
          'type': type,
          'code': code,
          'customer_name': customerName,
          'phone': phone,
          'call_link': callLink,
          'whatsapp_link': whatsappLink,
          if (amount != null) 'amount': amount!.toStringAsFixed(0),
        },
      },
    };
  }
}

/// Firebase-free push notification helper.
/// Syncs optional device push tokens through [CmsApiClient] and builds/parses
/// shop-owner alert payloads without requiring `firebase_core` or
/// `google-services.json`.
class PushNotificationService {
  PushNotificationService({required this._apiClient});

  final CmsApiClient _apiClient;
  String? _cachedToken;

  String? get cachedToken => _cachedToken;

  Future<void> syncDeviceToken({
    required String userId,
    required String fcmToken,
    String? authToken,
  }) async {
    final trimmed = fcmToken.trim();
    if (userId.isEmpty || trimmed.isEmpty) {
      return;
    }
    _cachedToken = trimmed;
    await _apiClient.updateFcmToken(
      userId,
      trimmed,
      authToken: authToken,
    );
  }

  ShopOwnerAlertPayload buildOrderAlertPayload(Order order) {
    final normalized10 = Formatters.normalizeTenDigitPhone(order.phone);
    final callLink = 'tel:${order.phone.replaceAll(RegExp(r'\s+'), '')}';
    final whatsappLink = 'https://wa.me/91$normalized10';

    return ShopOwnerAlertPayload(
      type: 'new_order',
      code: order.orderCode,
      title: 'New Order #${order.orderCode}',
      body:
          '${order.customerName} (${order.phone}) — Total ${Formatters.inr(order.totalAmount)} (${Formatters.inr(order.advancePaid)} advance)',
      customerName: order.customerName,
      phone: order.phone,
      callLink: callLink,
      whatsappLink: whatsappLink,
      amount: order.totalAmount,
    );
  }

  ShopOwnerAlertPayload buildBookingAlertPayload(ServiceBooking booking) {
    final normalized10 = Formatters.normalizeTenDigitPhone(booking.phone);
    final callLink = 'tel:${booking.phone.replaceAll(RegExp(r'\s+'), '')}';
    final whatsappLink = 'https://wa.me/91$normalized10';

    return ShopOwnerAlertPayload(
      type: 'new_booking',
      code: booking.bookingCode,
      title: 'New Repair Booking #${booking.bookingCode}',
      body:
          '${booking.customerName} (${booking.phone}) — ${booking.deviceType}, Visiting ${Formatters.inr(booking.visitingCharge)} (${booking.preferredSlot})',
      customerName: booking.customerName,
      phone: booking.phone,
      callLink: callLink,
      whatsappLink: whatsappLink,
      amount: booking.visitingCharge,
    );
  }

  ShopOwnerAlertPayload? parseAlertPayload(Map<String, dynamic> raw) {
    final data = raw['data'] is Map
        ? Map<String, dynamic>.from(raw['data'] as Map)
        : raw;
    final notification = raw['notification'] is Map
        ? Map<String, dynamic>.from(raw['notification'] as Map)
        : const <String, dynamic>{};

    final type = (data['type'] ?? '').toString();
    final code =
        (data['code'] ?? data['order_code'] ?? data['booking_code'] ?? '')
            .toString();
    if (type.isEmpty && code.isEmpty) {
      return null;
    }

    final phone = (data['phone'] ?? '').toString();
    final normalized10 = Formatters.normalizeTenDigitPhone(phone);

    return ShopOwnerAlertPayload(
      type: type.isEmpty ? 'new_order' : type,
      code: code,
      title: (notification['title'] ??
              (type == 'new_booking'
                  ? 'New Repair Booking #$code'
                  : 'New Order #$code'))
          .toString(),
      body: (notification['body'] ?? '').toString(),
      customerName: (data['customer_name'] ?? '').toString(),
      phone: phone,
      callLink: (data['call_link'] ?? 'tel:$phone').toString(),
      whatsappLink: (data['whatsapp_link'] ??
              (normalized10.length == 10 ? 'https://wa.me/91$normalized10' : ''))
          .toString(),
      amount: double.tryParse(
        (data['amount'] ?? data['total_amount'] ?? data['visiting_charge'] ?? '')
            .toString(),
      ),
    );
  }
}
