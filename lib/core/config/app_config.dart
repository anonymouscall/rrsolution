class LegalUrls {
  const LegalUrls({
    required this.privacy,
    required this.terms,
    required this.deleteAccount,
  });

  final String privacy;
  final String terms;
  final String deleteAccount;
}

class AppConfig {
  const AppConfig._();

  // Brand & Assets (R2)
  static const String appName = '[PLACEHOLDER_SHOP_NAME]';
  static const String logoAssetPath = 'assets/images/logo_placeholder.png';

  // Payments & Contact (R2)
  static const String merchantUpiId = '[PLACEHOLDER_MERCHANT_UPI_ID]';
  static const String merchantName = '[PLACEHOLDER_MERCHANT_NAME]';
  static const String supportPhone = '+91[PLACEHOLDER_PHONE]';
  static const String supportWhatsApp = '91[PLACEHOLDER_WHATSAPP]';
  static const String shopHours = '10:00 AM - 8:00 PM';
  static const int defaultShopOpenHour = 10;
  static const int defaultShopCloseHour = 20;
  static const int tokenAdvanceAmount = 200;
  static const int defaultVisitingCharge = 199;
  static const List<String> serviceablePincodes = <String>[
    '462001',
    '462003',
    '462016',
  ];

  // Legal URLs (R2) — valid parseable hosts (no '[' in host per RFC 3986)
  static const LegalUrls legalUrls = LegalUrls(
    privacy: 'https://placeholder-shop.example/privacy',
    terms: 'https://placeholder-shop.example/terms',
    deleteAccount: 'https://placeholder-shop.example/delete-account',
  );
  static const String playStoreUrl =
      'https://play.google.com/store/apps/details?id=com.placeholder.shop';

  // Indian Consumer Protection (E-Commerce) Rules, 2020 Placeholders (R5)
  static const String legalBusinessName = '[PLACEHOLDER_LEGAL_ENTITY_NAME]';
  static const String registeredAddress = '[PLACEHOLDER_PHYSICAL_SHOP_ADDRESS]';
  static const String gstin = '[PLACEHOLDER_GSTIN]';
  static const String grievanceOfficerName =
      '[PLACEHOLDER_GRIEVANCE_OFFICER_NAME]';
  static const String grievanceOfficerEmail =
      'grievance@placeholder-shop.example';
  static const String grievanceOfficerPhone =
      '+91[PLACEHOLDER_GRIEVANCE_PHONE]';

  // Headless CMS & Environment Config (--dart-define)
  static const String cmsBaseUrl = String.fromEnvironment(
    'CMS_BASE_URL',
    defaultValue: 'http://10.0.2.2:8055',
  );
  static const String cmsBackendType = String.fromEnvironment(
    'CMS_BACKEND_TYPE',
    defaultValue: 'directus', // 'directus' | 'supabase'
  );
  static const String cmsPublicToken = String.fromEnvironment(
    'CMS_PUBLIC_TOKEN',
    defaultValue: '',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );
  static const bool enableMockFallback = bool.fromEnvironment(
    'ENABLE_MOCK_FALLBACK',
    defaultValue: true,
  );

  // Play Store Reviewer Test Credentials (R5)
  static const String reviewerTestPhone = String.fromEnvironment(
    'REVIEWER_TEST_PHONE',
    defaultValue: '9999999999',
  );
  static const String reviewerStaticOtp = String.fromEnvironment(
    'REVIEWER_STATIC_OTP',
    defaultValue: '123456',
  );

  // Deep-link Builders
  /// `upi://pay?pa=<merchantUpiId>&pn=<merchantName>&am=<amount>&cu=INR&tn=<note>`
  static Uri buildUpiPaymentUri({int amount = tokenAdvanceAmount, String? note}) {
    return Uri(
      scheme: 'upi',
      host: 'pay',
      queryParameters: <String, String>{
        'pa': merchantUpiId,
        'pn': merchantName,
        'am': '$amount',
        'cu': 'INR',
        if (note != null && note.isNotEmpty) 'tn': note,
      },
    );
  }

  /// Normalizes digits to last 10 digits with single `91` country prefix (no double `91`).
  static Uri buildWhatsAppUri({String? message}) {
    final digits = supportWhatsApp.replaceAll(RegExp(r'[^0-9]'), '');
    final String pathNumber;
    if (digits.length >= 10) {
      pathNumber = '91${digits.substring(digits.length - 10)}';
    } else {
      pathNumber = supportWhatsApp.replaceAll(RegExp(r'\s+'), '');
    }
    return Uri.https(
      'wa.me',
      '/$pathNumber',
      message != null && message.isNotEmpty
          ? <String, String>{'text': message}
          : null,
    );
  }

  static Uri buildTelUri() => Uri(
        scheme: 'tel',
        path: supportPhone.replaceAll(RegExp(r'\s+'), ''),
      );
}
