import 'dart:convert';

class SavedAddress {
  const SavedAddress({
    required this.id,
    required this.label,
    required this.recipientName,
    required this.phone,
    required this.addressLine,
    required this.pincode,
    this.isDefault = false,
  });

  final String id;
  final String label;
  final String recipientName;
  final String phone;
  final String addressLine;
  final String pincode;
  final bool isDefault;

  factory SavedAddress.fromJson(Map<String, dynamic> json) {
    return SavedAddress(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? 'Home').toString(),
      recipientName:
          (json['recipient_name'] ?? json['recipientName'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      addressLine:
          (json['address_line'] ?? json['addressLine'] ?? json['address'] ?? '')
              .toString(),
      pincode: (json['pincode'] ?? '').toString(),
      isDefault: json['is_default'] == true || json['isDefault'] == true,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'label': label,
      'recipient_name': recipientName,
      'phone': phone,
      'address_line': addressLine,
      'pincode': pincode,
      'is_default': isDefault,
    };
  }

  SavedAddress copyWith({
    String? id,
    String? label,
    String? recipientName,
    String? phone,
    String? addressLine,
    String? pincode,
    bool? isDefault,
  }) {
    return SavedAddress(
      id: id ?? this.id,
      label: label ?? this.label,
      recipientName: recipientName ?? this.recipientName,
      phone: phone ?? this.phone,
      addressLine: addressLine ?? this.addressLine,
      pincode: pincode ?? this.pincode,
      isDefault: isDefault ?? this.isDefault,
    );
  }
}

class AppUser {
  const AppUser({
    required this.id,
    required this.phone,
    this.name = '',
    this.savedAddresses = const <SavedAddress>[],
    this.isBlocked = false,
    required this.createdAt,
    this.authToken,
    this.fcmToken,
  });

  final String id;
  final String phone;
  final String name;
  final List<SavedAddress> savedAddresses;
  final bool isBlocked;
  final DateTime createdAt;
  final String? authToken;
  final String? fcmToken;

  SavedAddress? get defaultAddress {
    if (savedAddresses.isEmpty) {
      return null;
    }
    for (final addr in savedAddresses) {
      if (addr.isDefault) {
        return addr;
      }
    }
    return savedAddresses.first;
  }

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: (json['id'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      savedAddresses: _parseAddresses(
        json['saved_addresses'] ?? json['savedAddresses'],
      ),
      isBlocked: json['is_blocked'] == true || json['isBlocked'] == true,
      createdAt: _parseDateTime(json['created_at'] ?? json['createdAt']),
      authToken: (json['auth_token'] ?? json['authToken'])?.toString(),
      fcmToken: (json['fcm_token'] ?? json['fcmToken'])?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'phone': phone,
      'name': name,
      'saved_addresses':
          savedAddresses.map((e) => e.toJson()).toList(growable: false),
      'is_blocked': isBlocked,
      'created_at': createdAt.toIso8601String(),
      if (authToken != null) 'auth_token': authToken,
      if (fcmToken != null) 'fcm_token': fcmToken,
    };
  }

  AppUser copyWith({
    String? id,
    String? phone,
    String? name,
    List<SavedAddress>? savedAddresses,
    bool? isBlocked,
    DateTime? createdAt,
    String? authToken,
    String? fcmToken,
  }) {
    return AppUser(
      id: id ?? this.id,
      phone: phone ?? this.phone,
      name: name ?? this.name,
      savedAddresses: savedAddresses ?? this.savedAddresses,
      isBlocked: isBlocked ?? this.isBlocked,
      createdAt: createdAt ?? this.createdAt,
      authToken: authToken ?? this.authToken,
      fcmToken: fcmToken ?? this.fcmToken,
    );
  }

  static List<SavedAddress> _parseAddresses(dynamic raw) {
    dynamic decoded = raw;
    if (decoded is String && decoded.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(decoded);
      } catch (_) {
        return const <SavedAddress>[];
      }
    }
    if (decoded is List) {
      return decoded
          .whereType<Map>()
          .map((e) => SavedAddress.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    }
    return const <SavedAddress>[];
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
