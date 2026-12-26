import 'product.dart';

class CartItem {
  const CartItem({
    required this.product,
    required this.quantity,
  });

  final Product product;
  final int quantity;

  double get lineTotal => product.salePrice * quantity;
  double get lineMrpTotal => product.mrp * quantity;
  double get lineSavings {
    final savings = lineMrpTotal - lineTotal;
    return savings > 0 ? savings : 0;
  }

  factory CartItem.fromJson(Map<String, dynamic> json) {
    final productMap = json['product'];
    final qty = json['quantity'];
    return CartItem(
      product: productMap is Map<String, dynamic>
          ? Product.fromJson(productMap)
          : productMap is Map
              ? Product.fromJson(Map<String, dynamic>.from(productMap))
              : Product.fromJson(const <String, dynamic>{}),
      quantity: qty is int
          ? qty
          : qty is num
              ? qty.toInt()
              : int.tryParse(qty?.toString() ?? '') ?? 1,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'product': product.toJson(),
      'quantity': quantity,
    };
  }

  CartItem copyWith({
    Product? product,
    int? quantity,
  }) {
    return CartItem(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
    );
  }
}
