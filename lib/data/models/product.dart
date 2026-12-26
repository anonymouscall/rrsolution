import 'dart:convert';

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.slug,
    required this.category,
    required this.brand,
    required this.mrp,
    required this.salePrice,
    required this.stockQty,
    required this.inStock,
    this.keySpecs = const <String, String>{},
    this.fullSpecs = const <String, String>{},
    this.boxContents = const <String>[],
    this.warrantyText = '1 Year Manufacturer Warranty',
    this.countryOfOrigin = 'India',
    this.images = const <String>[],
    this.isActive = true,
  });

  final String id;
  final String name;
  final String slug;
  final String category;
  final String brand;
  final double mrp;
  final double salePrice;
  final int stockQty;
  final bool inStock;
  final Map<String, String> keySpecs;
  final Map<String, String> fullSpecs;
  final List<String> boxContents;
  final String warrantyText;
  final String countryOfOrigin;
  final List<String> images;
  final bool isActive;

  int get discountPercent {
    if (mrp <= 0 || salePrice >= mrp) {
      return 0;
    }
    return (((mrp - salePrice) / mrp) * 100).round();
  }

  bool get isAvailable => isActive && inStock && stockQty > 0;

  factory Product.fromJson(Map<String, dynamic> json) {
    final stock = _parseInt(json['stock_qty'] ?? json['stockQty'], fallback: 0);
    final inStockFlag = _parseBool(
      json['in_stock'] ?? json['inStock'],
      fallback: stock > 0,
    );

    return Product(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      category: (json['category'] ?? 'Electronics').toString(),
      brand: (json['brand'] ?? 'Generic').toString(),
      mrp: _parseDouble(json['mrp'], fallback: 0),
      salePrice: _parseDouble(
        json['sale_price'] ?? json['salePrice'] ?? json['mrp'],
        fallback: 0,
      ),
      stockQty: stock,
      inStock: inStockFlag,
      keySpecs: _parseStringMap(json['key_specs'] ?? json['keySpecs']),
      fullSpecs: _parseStringMap(json['full_specs'] ?? json['fullSpecs']),
      boxContents: _parseStringList(
        json['box_contents'] ?? json['boxContents'],
        splitNewlines: true,
      ),
      warrantyText:
          (json['warranty_text'] ??
                  json['warrantyText'] ??
                  '1 Year Manufacturer Warranty')
              .toString(),
      countryOfOrigin:
          (json['country_of_origin'] ?? json['countryOfOrigin'] ?? 'India')
              .toString(),
      images: _parseStringList(json['images']),
      isActive: _parseBool(
        json['is_active'] ?? json['isActive'],
        fallback: true,
      ),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'slug': slug,
      'category': category,
      'brand': brand,
      'mrp': mrp,
      'sale_price': salePrice,
      'stock_qty': stockQty,
      'in_stock': inStock,
      'key_specs': keySpecs,
      'full_specs': fullSpecs,
      'box_contents': boxContents,
      'warranty_text': warrantyText,
      'country_of_origin': countryOfOrigin,
      'images': images,
      'is_active': isActive,
    };
  }

  Product copyWith({
    String? id,
    String? name,
    String? slug,
    String? category,
    String? brand,
    double? mrp,
    double? salePrice,
    int? stockQty,
    bool? inStock,
    Map<String, String>? keySpecs,
    Map<String, String>? fullSpecs,
    List<String>? boxContents,
    String? warrantyText,
    String? countryOfOrigin,
    List<String>? images,
    bool? isActive,
  }) {
    return Product(
      id: id ?? this.id,
      name: name ?? this.name,
      slug: slug ?? this.slug,
      category: category ?? this.category,
      brand: brand ?? this.brand,
      mrp: mrp ?? this.mrp,
      salePrice: salePrice ?? this.salePrice,
      stockQty: stockQty ?? this.stockQty,
      inStock: inStock ?? this.inStock,
      keySpecs: keySpecs ?? this.keySpecs,
      fullSpecs: fullSpecs ?? this.fullSpecs,
      boxContents: boxContents ?? this.boxContents,
      warrantyText: warrantyText ?? this.warrantyText,
      countryOfOrigin: countryOfOrigin ?? this.countryOfOrigin,
      images: images ?? this.images,
      isActive: isActive ?? this.isActive,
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

  static bool _parseBool(dynamic value, {bool fallback = false}) {
    if (value is bool) {
      return value;
    }
    if (value is num) {
      return value != 0;
    }
    if (value is String) {
      final lower = value.trim().toLowerCase();
      if (lower == 'true' || lower == '1') {
        return true;
      }
      if (lower == 'false' || lower == '0') {
        return false;
      }
    }
    return fallback;
  }

  static Map<String, String> _parseStringMap(dynamic value) {
    dynamic decoded = value;
    if (decoded is String) {
      final trimmed = decoded.trim();
      if (trimmed.isEmpty) {
        return const <String, String>{};
      }
      try {
        decoded = jsonDecode(trimmed);
      } catch (_) {
        return const <String, String>{};
      }
    }
    if (decoded is Map) {
      return decoded.map<String, String>(
        (key, val) => MapEntry(key.toString(), val?.toString() ?? ''),
      );
    }
    return const <String, String>{};
  }

  static List<String> _parseStringList(
    dynamic value, {
    bool splitNewlines = false,
  }) {
    if (value == null) {
      return const <String>[];
    }
    if (value is List) {
      return value
          .map((e) => e?.toString().trim() ?? '')
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    }
    if (value is String) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) {
        return const <String>[];
      }
      if (trimmed.startsWith('[')) {
        try {
          final parsed = jsonDecode(trimmed);
          if (parsed is List) {
            return parsed
                .map((e) => e?.toString().trim() ?? '')
                .where((e) => e.isNotEmpty)
                .toList(growable: false);
          }
        } catch (_) {
          // Fall through to delimiter splitting.
        }
      }
      if (splitNewlines) {
        return trimmed
            .split(RegExp(r'\r?\n'))
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(growable: false);
      }
      return trimmed
          .split(RegExp(r'[\r\n,]+'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(growable: false);
    }
    return const <String>[];
  }
}
