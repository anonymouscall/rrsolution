import 'dart:convert';

import '../../core/config/app_config.dart';

class AppSettings {
  const AppSettings({
    required this.minSupportedVersion,
    required this.serviceablePincodes,
    required this.shopOpenTime,
    required this.shopCloseTime,
    required this.storeBannerText,
    this.upiQrImageUrl,
  });

  final String minSupportedVersion;
  final List<String> serviceablePincodes;
  final String shopOpenTime;
  final String shopCloseTime;
  final String storeBannerText;
  final String? upiQrImageUrl;

  String get formattedShopHours {
    if (shopOpenTime == _formatHour24(AppConfig.defaultShopOpenHour) &&
        shopCloseTime == _formatHour24(AppConfig.defaultShopCloseHour)) {
      return AppConfig.shopHours;
    }
    return '$shopOpenTime - $shopCloseTime';
  }

  factory AppSettings.defaults() {
    return AppSettings(
      minSupportedVersion: '1.0.0',
      serviceablePincodes: List<String>.unmodifiable(
        AppConfig.serviceablePincodes,
      ),
      shopOpenTime: _formatHour24(AppConfig.defaultShopOpenHour),
      shopCloseTime: _formatHour24(AppConfig.defaultShopCloseHour),
      storeBannerText:
          'Pay ₹${AppConfig.tokenAdvanceAmount} UPI token advance & rest Cash on Delivery.',
    );
  }

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final defaults = AppSettings.defaults();
    final pincodes = _parsePincodes(
      json['serviceable_pincodes'] ?? json['serviceablePincodes'],
    );
    final qr = (json['upi_qr_image_url'] ?? json['upiQrImageUrl'])?.toString();

    return AppSettings(
      minSupportedVersion:
          (json['min_supported_version'] ??
                  json['minSupportedVersion'] ??
                  defaults.minSupportedVersion)
              .toString(),
      serviceablePincodes:
          pincodes.isNotEmpty ? pincodes : defaults.serviceablePincodes,
      shopOpenTime:
          (json['shop_open_time'] ??
                  json['shopOpenTime'] ??
                  defaults.shopOpenTime)
              .toString(),
      shopCloseTime:
          (json['shop_close_time'] ??
                  json['shopCloseTime'] ??
                  defaults.shopCloseTime)
              .toString(),
      storeBannerText:
          (json['store_banner_text'] ??
                  json['storeBannerText'] ??
                  defaults.storeBannerText)
              .toString(),
      upiQrImageUrl: (qr == null || qr.trim().isEmpty) ? null : qr.trim(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'min_supported_version': minSupportedVersion,
      'serviceable_pincodes': serviceablePincodes,
      'shop_open_time': shopOpenTime,
      'shop_close_time': shopCloseTime,
      'store_banner_text': storeBannerText,
      if (upiQrImageUrl != null) 'upi_qr_image_url': upiQrImageUrl,
    };
  }

  bool isPincodeServiceable(String pincode) {
    final normalized = pincode.trim();
    return serviceablePincodes.contains(normalized);
  }

  static String _formatHour24(int hour) =>
      '${hour.toString().padLeft(2, '0')}:00';

  static List<String> _parsePincodes(dynamic raw) {
    dynamic decoded = raw;
    if (decoded is String) {
      final trimmed = decoded.trim();
      if (trimmed.isEmpty) {
        return const <String>[];
      }
      if (trimmed.startsWith('[')) {
        try {
          decoded = jsonDecode(trimmed);
        } catch (_) {
          decoded = trimmed.split(',');
        }
      } else {
        decoded = trimmed.split(',');
      }
    }
    if (decoded is List) {
      return decoded
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    }
    return const <String>[];
  }
}
