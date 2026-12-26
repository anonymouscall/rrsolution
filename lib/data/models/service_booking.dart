import '../../core/config/app_config.dart';

enum BookingStatus {
  pendingCall('pending_call', 'Pending Call'),
  scheduled('scheduled', 'Scheduled'),
  completed('completed', 'Completed'),
  cancelled('cancelled', 'Cancelled');

  const BookingStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static BookingStatus fromApiValue(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    for (final status in BookingStatus.values) {
      if (status.apiValue == normalized) {
        return status;
      }
    }
    return BookingStatus.pendingCall;
  }
}

class ServiceBooking {
  const ServiceBooking({
    required this.id,
    required this.bookingCode,
    required this.userId,
    required this.customerName,
    required this.phone,
    required this.address,
    required this.pincode,
    required this.deviceType,
    required this.issueDescription,
    this.photoUrl,
    required this.preferredSlot,
    required this.visitingCharge,
    this.status = BookingStatus.pendingCall,
    required this.createdAt,
    this.isLocalDemo = false,
  });

  final String id;
  final String bookingCode;
  final String userId;
  final String customerName;
  final String phone;
  final String address;
  final String pincode;
  final String deviceType;
  final String issueDescription;
  final String? photoUrl;
  final String preferredSlot;
  final double visitingCharge;
  final BookingStatus status;
  final DateTime createdAt;
  final bool isLocalDemo;

  factory ServiceBooking.fromJson(Map<String, dynamic> json) {
    return ServiceBooking(
      id: (json['id'] ?? '').toString(),
      bookingCode:
          (json['booking_code'] ?? json['bookingCode'] ?? '').toString(),
      userId: (json['user_id'] ?? json['userId'] ?? '').toString(),
      customerName:
          (json['customer_name'] ?? json['customerName'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      pincode: (json['pincode'] ?? '').toString(),
      deviceType: (json['device_type'] ?? json['deviceType'] ?? '').toString(),
      issueDescription:
          (json['issue_description'] ?? json['issueDescription'] ?? '')
              .toString(),
      photoUrl: _nonEmptyOrNull(json['photo_url'] ?? json['photoUrl']),
      preferredSlot:
          (json['preferred_slot'] ?? json['preferredSlot'] ?? '').toString(),
      visitingCharge: _parseDouble(
        json['visiting_charge'] ?? json['visitingCharge'],
        fallback: AppConfig.defaultVisitingCharge.toDouble(),
      ),
      status: BookingStatus.fromApiValue(json['status']?.toString()),
      createdAt: _parseDateTime(json['created_at'] ?? json['createdAt']),
      isLocalDemo: json['is_local_demo'] == true,
    );
  }

  /// Write payload for creating a new booking in Directus/PostgreSQL.
  /// Deliberately omits DB-generated columns (`call_link`, `whatsapp_link`,
  /// `created_at`, `updated_at`) and server-generated `id`.
  Map<String, dynamic> toCreatePayload() {
    return <String, dynamic>{
      'booking_code': bookingCode,
      if (userId.isNotEmpty) 'user_id': userId,
      'customer_name': customerName,
      'phone': phone,
      'address': address,
      'pincode': pincode,
      'device_type': deviceType,
      'issue_description': issueDescription,
      if (photoUrl != null && photoUrl!.isNotEmpty) 'photo_url': photoUrl,
      'preferred_slot': preferredSlot,
      'visiting_charge': visitingCharge,
      'status': status.apiValue,
    };
  }

  /// Local cache / serialization representation.
  /// Deliberately omits DB-generated `call_link` and `whatsapp_link`.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'booking_code': bookingCode,
      'user_id': userId,
      'customer_name': customerName,
      'phone': phone,
      'address': address,
      'pincode': pincode,
      'device_type': deviceType,
      'issue_description': issueDescription,
      if (photoUrl != null) 'photo_url': photoUrl,
      'preferred_slot': preferredSlot,
      'visiting_charge': visitingCharge,
      'status': status.apiValue,
      'created_at': createdAt.toIso8601String(),
      if (isLocalDemo) 'is_local_demo': true,
    };
  }

  ServiceBooking copyWith({
    String? id,
    String? bookingCode,
    String? userId,
    String? customerName,
    String? phone,
    String? address,
    String? pincode,
    String? deviceType,
    String? issueDescription,
    String? photoUrl,
    String? preferredSlot,
    double? visitingCharge,
    BookingStatus? status,
    DateTime? createdAt,
    bool? isLocalDemo,
  }) {
    return ServiceBooking(
      id: id ?? this.id,
      bookingCode: bookingCode ?? this.bookingCode,
      userId: userId ?? this.userId,
      customerName: customerName ?? this.customerName,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      pincode: pincode ?? this.pincode,
      deviceType: deviceType ?? this.deviceType,
      issueDescription: issueDescription ?? this.issueDescription,
      photoUrl: photoUrl ?? this.photoUrl,
      preferredSlot: preferredSlot ?? this.preferredSlot,
      visitingCharge: visitingCharge ?? this.visitingCharge,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      isLocalDemo: isLocalDemo ?? this.isLocalDemo,
    );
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
