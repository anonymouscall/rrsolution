import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/app_config.dart';
import '../models/cart_item.dart';
import '../models/product.dart';
import 'app_providers.dart';

class CartState {
  const CartState({
    this.items = const <CartItem>[],
    this.checkedPincode,
    this.isHydrated = false,
  });

  final List<CartItem> items;
  final String? checkedPincode;
  final bool isHydrated;

  bool get isEmpty => items.isEmpty;

  int get totalItems => items.fold(0, (sum, item) => sum + item.quantity);

  double get totalAmount =>
      items.fold(0.0, (sum, item) => sum + item.lineTotal);

  double get mrpTotal =>
      items.fold(0.0, (sum, item) => sum + item.lineMrpTotal);

  double get totalSavings {
    final diff = mrpTotal - totalAmount;
    return diff > 0 ? diff : 0.0;
  }

  double get effectiveAdvance =>
      min(AppConfig.tokenAdvanceAmount.toDouble(), totalAmount);

  double get codBalance => max(0.0, totalAmount - effectiveAdvance);

  CartState copyWith({
    List<CartItem>? items,
    String? checkedPincode,
    bool clearCheckedPincode = false,
    bool? isHydrated,
  }) {
    return CartState(
      items: items ?? this.items,
      checkedPincode:
          clearCheckedPincode ? null : (checkedPincode ?? this.checkedPincode),
      isHydrated: isHydrated ?? this.isHydrated,
    );
  }
}

class CartNotifier extends Notifier<CartState> {
  bool _hasLocalMutation = false;

  @override
  CartState build() {
    _hydrateFromStorage();
    return const CartState();
  }

  Future<void> _hydrateFromStorage() async {
    final storage = ref.read(localStorageServiceProvider);
    final saved = await storage.loadCart();
    if (_hasLocalMutation) {
      return;
    }
    state = state.copyWith(items: saved, isHydrated: true);
  }

  Future<void> _persist(List<CartItem> items) async {
    final storage = ref.read(localStorageServiceProvider);
    await storage.saveCart(items);
  }

  void addItem(Product product, {int quantity = 1}) {
    if (!product.isAvailable || quantity <= 0) {
      return;
    }
    _hasLocalMutation = true;
    final current = List<CartItem>.from(state.items);
    final index = current.indexWhere((e) => e.product.id == product.id);
    final maxAllowed = product.stockQty > 0 ? product.stockQty : quantity;

    if (index >= 0) {
      final nextQty = min(current[index].quantity + quantity, maxAllowed);
      current[index] = current[index].copyWith(
        product: product,
        quantity: nextQty,
      );
    } else {
      current.add(
        CartItem(
          product: product,
          quantity: min(quantity, maxAllowed),
        ),
      );
    }

    state = state.copyWith(items: List<CartItem>.unmodifiable(current));
    _persist(state.items);
  }

  void ensureProductInCart(Product product) {
    if (!product.isAvailable) {
      return;
    }
    final exists = state.items.any((e) => e.product.id == product.id);
    if (!exists) {
      addItem(product, quantity: 1);
    }
  }

  void updateQuantity(String productId, int quantity) {
    _hasLocalMutation = true;
    if (quantity <= 0) {
      removeItem(productId);
      return;
    }

    final updated = <CartItem>[];
    for (final item in state.items) {
      if (item.product.id == productId) {
        final maxAllowed =
            item.product.stockQty > 0 ? item.product.stockQty : quantity;
        updated.add(item.copyWith(quantity: min(quantity, maxAllowed)));
      } else {
        updated.add(item);
      }
    }

    state = state.copyWith(items: List<CartItem>.unmodifiable(updated));
    _persist(state.items);
  }

  void removeItem(String productId) {
    _hasLocalMutation = true;
    final updated = state.items
        .where((item) => item.product.id != productId)
        .toList(growable: false);
    state = state.copyWith(items: updated);
    _persist(updated);
  }

  void setCheckedPincode(String? pincode) {
    final trimmed = pincode?.trim();
    state = state.copyWith(
      checkedPincode: (trimmed == null || trimmed.isEmpty) ? null : trimmed,
      clearCheckedPincode: trimmed == null || trimmed.isEmpty,
    );
  }

  Future<void> clear() async {
    _hasLocalMutation = true;
    state = state.copyWith(items: const <CartItem>[]);
    final storage = ref.read(localStorageServiceProvider);
    await storage.clearCart();
  }
}

final cartProvider = NotifierProvider<CartNotifier, CartState>(
  CartNotifier.new,
);

final cartTotalItemsProvider = Provider<int>((ref) {
  return ref.watch(cartProvider.select((s) => s.totalItems));
});
