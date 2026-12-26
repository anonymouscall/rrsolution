import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/app_settings.dart';
import '../../data/models/cart_item.dart';
import '../../data/providers/app_providers.dart';
import '../../data/providers/cart_provider.dart';
import '../shared/widgets/app_network_image.dart';
import '../shared/widgets/empty_error_state.dart';
import '../shared/widgets/precision_card.dart';

class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({super.key});

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  final TextEditingController _pincodeController = TextEditingController();
  String? _pincodeFeedback;
  bool? _isServiceable;

  @override
  void initState() {
    super.initState();
    final existing = ref.read(cartProvider).checkedPincode;
    if (existing != null && existing.isNotEmpty) {
      _pincodeController.text = existing;
    }
  }

  @override
  void dispose() {
    _pincodeController.dispose();
    super.dispose();
  }

  void _checkPincode(AppSettings settings) {
    final pin = _pincodeController.text.trim();
    if (!Formatters.isValidPincode(pin)) {
      setState(() {
        _isServiceable = false;
        _pincodeFeedback = 'Enter a valid 6-digit Indian PIN code.';
      });
      return;
    }
    ref.read(cartProvider.notifier).setCheckedPincode(pin);
    final ok = settings.isPincodeServiceable(pin);
    setState(() {
      _isServiceable = ok;
      _pincodeFeedback = ok
          ? 'COD & express delivery available at $pin.'
          : 'Currently serviceable in ${settings.serviceablePincodes.join(', ')}.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults();
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Row(
          children: <Widget>[
            const Text('Cart'),
            const SizedBox(width: AppSpacing.sm),
            PrecisionBadge(
              label: '${cart.totalItems} ITEMS',
              useMono: true,
            ),
          ],
        ),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.pageMargin),
            child: Center(
              child: Text(
                AppConfig.appName,
                style: theme.textTheme.labelSmall,
              ),
            ),
          ),
        ],
      ),
      body: cart.isEmpty
          ? SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.pageMargin),
                  child: EmptyErrorState(
                    icon: Icons.shopping_cart_outlined,
                    title: 'Your cart is empty',
                    message:
                        'Add electronics, accessories, or power backup gear from Explore.',
                    actionLabel: 'Browse Electronics',
                    onAction: () => context.go(AppRoutes.explore),
                  ),
                ),
              ),
            )
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.pageMargin),
                children: <Widget>[
                  PrecisionCard(
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.tertiaryContainer,
                            borderRadius: BorderRadius.circular(AppRadii.sm),
                          ),
                          child: const Icon(
                            Icons.local_shipping_outlined,
                            color: AppColors.tertiary,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Same-Day Local Dispatch',
                                style: theme.textTheme.titleSmall,
                              ),
                              Text(
                                'Shop Hours: ${settings.formattedShopHours}',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const PrecisionBadge(
                          label: 'FREE DELIVERY',
                          backgroundColor: AppColors.tertiaryContainer,
                          textColor: AppColors.onTertiaryContainer,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PrecisionCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              'Pincode Serviceability Check',
                              style: theme.textTheme.titleSmall,
                            ),
                            if (_isServiceable != null)
                              PrecisionBadge(
                                label: _isServiceable!
                                    ? 'COD AVAILABLE'
                                    : 'UNSERVICEABLE',
                                backgroundColor: _isServiceable!
                                    ? AppColors.tertiaryContainer
                                    : AppColors.errorContainer,
                                textColor: _isServiceable!
                                    ? AppColors.onTertiaryContainer
                                    : AppColors.onErrorContainer,
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: TextField(
                                controller: _pincodeController,
                                keyboardType: TextInputType.number,
                                inputFormatters: <TextInputFormatter>[
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(6),
                                ],
                                style: AppTheme.monoStyle(
                                  fontSize: 13,
                                  lineHeight: 18,
                                ),
                                decoration: InputDecoration(
                                  hintText:
                                      'Enter 6-digit PIN (e.g. ${settings.serviceablePincodes.first})',
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.secondary,
                                foregroundColor: AppColors.onSecondary,
                              ),
                              onPressed: () => _checkPincode(settings),
                              child: const Text('Check'),
                            ),
                          ],
                        ),
                        if (_pincodeFeedback != null) ...<Widget>[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            _pincodeFeedback!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: _isServiceable == true
                                  ? AppColors.success
                                  : AppColors.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: cart.items.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.md),
                    itemBuilder: (context, index) => _CartItemCard(
                      item: cart.items[index],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  PrecisionCard(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Price Breakdown',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        _PriceRow(
                          label: 'Total MRP',
                          value: Formatters.inr(cart.mrpTotal),
                        ),
                        _PriceRow(
                          label: 'Instant Savings',
                          value: '-${Formatters.inr(cart.totalSavings)}',
                          valueColor: AppColors.success,
                        ),
                        _PriceRow(
                          label: 'Items Total (Incl. GST)',
                          value: Formatters.inr(cart.totalAmount),
                          bold: true,
                        ),
                        const Divider(height: AppSpacing.lg),
                        _PriceRow(
                          label:
                              'Token Advance (-${Formatters.inr(cart.effectiveAdvance)} Adjusted in Final Bill)',
                          value: '-${Formatters.inr(cart.effectiveAdvance)}',
                          valueColor: AppColors.tertiary,
                        ),
                        _PriceRow(
                          label: 'Remaining Cash on Delivery (COD)',
                          value: Formatters.inr(cart.codBalance),
                          bold: true,
                          valueColor: AppColors.primary,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: cart.isEmpty
          ? null
          : Container(
              decoration: const BoxDecoration(
                color: AppColors.surfaceCard,
                border: Border(
                  top: BorderSide(color: AppColors.outlineVariant),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.pageMargin),
                  child: Row(
                    children: <Widget>[
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('Order Total', style: theme.textTheme.bodySmall),
                          Text(
                            Formatters.inr(cart.totalAmount),
                            style: AppTheme.monoStyle(
                              fontSize: 18,
                              lineHeight: 22,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: AppSpacing.lg),
                      Expanded(
                        child: FilledButton.icon(
                          key: const Key('cart_proceed_checkout_btn'),
                          onPressed: () => context.push(AppRoutes.checkout),
                          icon: const Icon(Icons.arrow_forward),
                          label: const Text('Proceed to Checkout'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _CartItemCard extends ConsumerWidget {
  const _CartItemCard({required this.item});

  final CartItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final product = item.product;

    return PrecisionCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AppNetworkImage(
            imageUrl: product.images.isNotEmpty ? product.images.first : null,
            width: 76,
            height: 76,
            semanticLabel: product.name,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            product.name,
                            style: theme.textTheme.titleSmall,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            product.brand,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => ref
                          .read(cartProvider.notifier)
                          .removeItem(product.id),
                      tooltip: 'Remove item',
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Container(
                      decoration: BoxDecoration(
                        color: AppColors.surfaceLow,
                        borderRadius: BorderRadius.circular(AppRadii.card),
                        border: Border.all(color: AppColors.outlineVariant),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          IconButton(
                            onPressed: () => ref
                                .read(cartProvider.notifier)
                                .updateQuantity(product.id, item.quantity - 1),
                            tooltip: 'Decrease quantity',
                            icon: const Icon(Icons.remove, size: 18),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs,
                            ),
                            child: Text(
                              '${item.quantity}',
                              style: AppTheme.monoStyle(
                                fontSize: 13,
                                lineHeight: 16,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => ref
                                .read(cartProvider.notifier)
                                .updateQuantity(product.id, item.quantity + 1),
                            tooltip: 'Increase quantity',
                            icon: const Icon(Icons.add, size: 18),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          Formatters.inr(item.lineTotal),
                          style: AppTheme.monoStyle(
                            fontSize: 15,
                            lineHeight: 20,
                          ),
                        ),
                        if (item.lineMrpTotal > item.lineTotal)
                          Text(
                            Formatters.inr(item.lineMrpTotal),
                            style: AppTheme.monoStyle(
                              fontSize: 11,
                              lineHeight: 14,
                              fontWeight: FontWeight.w400,
                              color: AppColors.onSurfaceVariant,
                            ).copyWith(
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.label,
    required this.value,
    this.valueColor,
    this.bold = false,
  });

  final String label;
  final String value;
  final Color? valueColor;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: bold
                  ? theme.textTheme.titleSmall
                  : theme.textTheme.bodySmall,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Text(
            value,
            style: AppTheme.monoStyle(
              fontSize: bold ? 15 : 13,
              lineHeight: 18,
              color: valueColor ?? AppColors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
