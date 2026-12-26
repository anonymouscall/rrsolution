import 'dart:convert';

import '../../core/config/app_config.dart';

enum OrderStatus {
  pendingCall('pending_call', 'Pending Call'),
  confirmedPaid('confirmed_paid', 'Confirmed & Paid'),
  packed('packed', 'Packed'),
  outForDelivery('out_for_delivery', 'Out for Delivery'),
  delivered('delivered', 'Delivered'),
  cancelled('cancelled', 'Cancelled');

  const OrderStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static OrderStatus fromApiValue(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final status in OrderStatus.values) {
      if (status.apiValue == normalized) {
        return status;
      }
    }
    return OrderStatus.pendingCall;
  }
}

class OrderItem {
  const OrderItem({
    required this.productId,
    required this.productName,
    required this.unitPrice,
    required this.quantity,
    this.imageUrl,
  });

  final String productId;
  final String productName;
  final double unitPrice;
  final int quantity;
  final String? imageUrl;

  double get lineTotal => unitPrice * quantity;

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    return OrderItem(
      productId: (json['product_id'] ?? json['productId'] ?? '').toString(),
      productName:
          (json['product_name'] ?? json['productName'] ?? json['name'] ?? '')
              .toString(),
      unitPrice: _parseDouble(
        json['unit_price'] ?? json['unitPrice'] ?? json['price'],
      ),
      quantity: _parseInt(json['quantity'], fallback: 1),
      imageUrl: (json['image_url'] ?? json['imageUrl'])?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'product_id': productId,
      'product_name': productName,
      'unit_price': unitPrice,
      'quantity': quantity,
      if (imageUrl != null && imageUrl!.isNotEmpty) 'image_url': imageUrl,
    };
  }

  static double _parseDouble(dynamic value, {double fallback = 0}) {
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      return double.tryParse(value.trim()) ?? fallback;
    }
    return fallback;
  }

  static int _parseInt(dynamic value, {int fallback = 0}) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    if (value is String) {
      return int.tryParse(value.trim()) ?? fallback;
    }
    return fallback;
  }
}

class Order {
  const Order({
    required this.id,
    required this.orderCode,
    required this.userId,
    required this.customerName,
    required this.phone,
    required this.address,
    required this.pincode,
    required this.items,
    required this.totalAmount,
    required this.advancePaid,
    required this.codBalance,
    this.paymentProofUrl,
    this.utrNumber,
    this.status = OrderStatus.pendingCall,
    this.serialNumberImei,
    this.invoicePdfUrl,
    required this.createdAt,
    this.isLocalDemo = false,
  });

  final String id;
  final String orderCode;
  final String userId;
  final String customerName;
  final String phone;
  final String address;
  final String pincode;
  final List<OrderItem> items;
  final double totalAmount;
  final double advancePaid;
  final double codBalance;
  final String? paymentProofUrl;
  final String? utrNumber;
  final OrderStatus status;
  final String? serialNumberImei;
  final String? invoicePdfUrl;
  final DateTime createdAt;
  final bool isLocalDemo;

  factory Order.fromJson(Map<String, dynamic> json) {
    final parsedItems = _parseItems(json['items']);
    final total = _parseDouble(json['total_amount'] ?? json['totalAmount']);
    final advance = _parseDouble(
      json['advance_paid'] ?? json['advancePaid'],
      fallback: AppConfig.tokenAdvanceAmount.toDouble(),
    );
    final cod = _parseDouble(
      json['cod_balance'] ?? json['codBalance'],
      fallback: (total - advance) > 0 ? total - advance : 0,
    );

    return Order(
      id: (json['id'] ?? '').toString(),
      orderCode: (json['order_code'] ?? json['orderCode'] ?? '').toString(),
      userId: (json['user_id'] ?? json['userId'] ?? '').toString(),
      customerName:
          (json['customer_name'] ?? json['customerName'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      pincode: (json['pincode'] ?? '').toString(),
      items: parsedItems,
      totalAmount: total,
      advancePaid: advance,
      codBalance: cod,
      paymentProofUrl:
          _nonEmptyOrNull(json['payment_proof_url'] ?? json['paymentProofUrl']),
      utrNumber: _nonEmptyOrNull(json['utr_number'] ?? json['utrNumber']),
      status: OrderStatus.fromApiValue(json['status']?.toString()),
      serialNumberImei:
          _nonEmptyOrNull(json['serial_number_imei'] ?? json['serialNumberImei']),
      invoicePdfUrl:
          _nonEmptyOrNull(json['invoice_pdf_url'] ?? json['invoicePdfUrl']),
      createdAt: _parseDateTime(json['created_at'] ?? json['createdAt']),
      isLocalDemo: json['is_local_demo'] == true,
    );
  }

  /// Write payload for creating a new order in Directus/PostgreSQL.
  /// Deliberately omits DB-generated columns (`call_link`, `whatsapp_link`,
  /// `created_at`, `updated_at`) and server-generated `id`.
  Map<String, dynamic> toCreatePayload() {
    return <String, dynamic>{
      'order_code': orderCode,
      if (userId.isNotEmpty) 'user_id': userId,
      'customer_name': customerName,
      'phone': phone,
      'address': address,
      'pincode': pincode,
      'items': items.map((e) => e.toJson()).toList(growable: false),
      'total_amount': totalAmount,
      'advance_paid': advancePaid,
      'cod_balance': codBalance,
      if (paymentProofUrl != null && paymentProofUrl!.isNotEmpty)
        'payment_proof_url': paymentProofUrl,
      if (utrNumber != null && utrNumber!.isNotEmpty) 'utr_number': utrNumber,
      'status': status.apiValue,
    };
  }

  /// Local cache / serialization representation.
  /// Deliberately omits DB-generated `call_link` and `whatsapp_link`.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'order_code': orderCode,
      'user_id': userId,
      'customer_name': customerName,
      'phone': phone,
      'address': address,
      'pincode': pincode,
      'items': items.map((e) => e.toJson()).toList(growable: false),
      'total_amount': totalAmount,
      'advance_paid': advancePaid,
      'cod_balance': codBalance,
      if (paymentProofUrl != null) 'payment_proof_url': paymentProofUrl,
      if (utrNumber != null) 'utr_number': utrNumber,
      'status': status.apiValue,
      if (serialNumberImei != null) 'serial_number_imei': serialNumberImei,
      if (invoicePdfUrl != null) 'invoice_pdf_url': invoicePdfUrl,
      'created_at': createdAt.toIso8601String(),
      if (isLocalDemo) 'is_local_demo': true,
    };
  }

  Order copyWith({
    String? id,
    String? orderCode,
    String? userId,
    String? customerName,
    String? phone,
    String? address,
    String? pincode,
    List<OrderItem>? items,
    double? totalAmount,
    double? advancePaid,
    double? codBalance,
    String? paymentProofUrl,
    String? utrNumber,
    OrderStatus? status,
    String? serialNumberImei,
    String? invoicePdfUrl,
    DateTime? createdAt,
    bool? isLocalDemo,
  }) {
    return Order(
      id: id ?? this.id,
      orderCode: orderCode ?? this.orderCode,
      userId: userId ?? this.userId,
      customerName: customerName ?? this.customerName,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      pincode: pincode ?? this.pincode,
      items: items ?? this.items,
      totalAmount: totalAmount ?? this.totalAmount,
      advancePaid: advancePaid ?? this.advancePaid,
      codBalance: codBalance ?? this.codBalance,
      paymentProofUrl: paymentProofUrl ?? this.paymentProofUrl,
      utrNumber: utrNumber ?? this.utrNumber,
      status: status ?? this.status,
      serialNumberImei: serialNumberImei ?? this.serialNumberImei,
      invoicePdfUrl: invoicePdfUrl ?? this.invoicePdfUrl,
      createdAt: createdAt ?? this.createdAt,
      isLocalDemo: isLocalDemo ?? this.isLocalDemo,
    );
  }

  static List<OrderItem> _parseItems(dynamic raw) {
    dynamic decoded = raw;
    if (decoded is String && decoded.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(decoded);
      } catch (_) {
        return const <OrderItem>[];
      }
    }
    if (decoded is List) {
      return decoded
          .whereType<Map>()
          .map((e) => OrderItem.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    }
    return const <OrderItem>[];
  }

  static double _parseDouble(dynamic value, {double fallback = 0}) {
    if (value is num) {
      return value.toDouble();
    }
    if (value is String) {
      return double.tryParse(value.trim()) ?? fallback;
    }
    return fallback;
  }

  static String? _nonEmptyOrNull(dynamic value) {
    if (value == null) {
      return null;
    }
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static DateTime _parseDateTime(dynamic value) {
    if (value is DateTime) {
      return value;
    }
    if (value is String && value.trim().isNotEmpty) {
      return DateTime.tryParse(value.trim()) ?? DateTime.now();
    }
    return DateTime.now();
  }
}
