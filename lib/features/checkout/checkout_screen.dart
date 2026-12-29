import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/app_settings.dart';
import '../../data/models/app_user.dart';
import '../../data/models/order.dart';
import '../../data/providers/app_providers.dart';
import '../../data/providers/auth_provider.dart';
import '../../data/providers/cart_provider.dart';
import '../../data/providers/orders_provider.dart';
import '../../data/services/image_compression_service.dart';
import '../auth/lazy_login_sheet.dart';
import '../shared/widgets/app_network_image.dart';
import '../shared/widgets/empty_error_state.dart';
import '../shared/widgets/precision_card.dart';
import 'order_confirmation_view.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _pincodeController = TextEditingController();
  final _utrController = TextEditingController();

  CompressedImageResult? _paymentScreenshot;
  bool _isCompressing = false;
  bool _isSubmitting = false;
  bool _prefilled = false;
  Order? _createdOrder;

  @override
  void initState() {
    super.initState();
    _prefillFields();
    _utrController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _pincodeController.dispose();
    _utrController.dispose();
    super.dispose();
  }

  void _prefillFields() {
    final user = ref.read(authProvider).valueOrNull;
    final checkedPin = ref.read(cartProvider).checkedPincode;
    if (_pincodeController.text.isEmpty &&
        checkedPin != null &&
        checkedPin.isNotEmpty) {
      _pincodeController.text = checkedPin;
    }
    if (user == null || _prefilled) return;
    _prefilled = true;

    final addr = user.defaultAddress;
    if (_nameController.text.isEmpty) {
      _nameController.text =
          addr?.recipientName.isNotEmpty == true ? addr!.recipientName : user.name;
    }
    if (_phoneController.text.isEmpty) {
      final ten = Formatters.normalizeTenDigitPhone(
        addr?.phone.isNotEmpty == true ? addr!.phone : user.phone,
      );
      if (ten.length == 10) {
        _phoneController.text = ten;
      }
    }
    if (_addressController.text.isEmpty && addr != null) {
      _addressController.text = addr.addressLine;
    }
    if (_pincodeController.text.isEmpty && addr != null) {
      _pincodeController.text = addr.pincode;
    }
  }

  bool get _hasValidProof =>
      _paymentScreenshot != null ||
      Formatters.isValidUtr(_utrController.text);

  Future<void> _launchUpiIntent() async {
    final uri = AppConfig.buildUpiPaymentUri(
      amount: AppConfig.tokenAdvanceAmount,
      note: 'Token Advance - ${AppConfig.appName}',
    );
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No UPI app found. Use the QR Code option or pay via another phone.',
          ),
        ),
      );
    }
  }

  Future<void> _pickPaymentScreenshot() async {
    setState(() => _isCompressing = true);
    try {
      final compressor = ref.read(imageCompressionServiceProvider);
      final result = await compressor.pickAndCompress(
        source: ImageSource.gallery,
      );
      if (!mounted) return;
      if (result != null) {
        setState(() => _paymentScreenshot = result);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to compress screenshot: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isCompressing = false);
      }
    }
  }

  Future<void> _handleConfirmOrder() async {
    final cart = ref.read(cartProvider);
    if (cart.isEmpty || !_hasValidProof) {
      return;
    }

    var user = ref.read(authProvider).valueOrNull;
    if (user == null) {
      final ok = await showLazyLoginSheet(
        context,
        ref,
        contextTitle: 'Confirm Order Request',
        contextAmountText: Formatters.inr(cart.totalAmount),
      );
      if (!ok || !mounted) {
        return;
      }
      user = ref.read(authProvider).valueOrNull;
      if (user == null) return;
      _prefillFields();
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      if (user.savedAddresses.isEmpty) {
        await ref.read(authProvider.notifier).updateSavedAddress(
              SavedAddress(
                id: 'addr-${DateTime.now().millisecondsSinceEpoch}',
                label: 'Home',
                recipientName: _nameController.text.trim(),
                phone: _phoneController.text.trim().isNotEmpty
                    ? _phoneController.text.trim()
                    : user.phone,
                addressLine: _addressController.text.trim(),
                pincode: _pincodeController.text.trim(),
                isDefault: true,
              ),
              name: _nameController.text.trim(),
            );
      }

      final created = await ref.read(ordersProvider.notifier).submitOrder(
            customerName: _nameController.text.trim(),
            phone: _phoneController.text.trim().isNotEmpty
                ? _phoneController.text.trim()
                : user.phone,
            address: _addressController.text.trim(),
            pincode: _pincodeController.text.trim(),
            cartItems: cart.items,
            totalAmount: cart.totalAmount,
            advancePaid: cart.effectiveAdvance,
            codBalance: cart.codBalance,
            utrNumber: _utrController.text.trim().isNotEmpty
                ? _utrController.text.trim()
                : null,
            paymentScreenshot: _paymentScreenshot,
          );

      await ref.read(cartProvider.notifier).clear();
      if (!mounted) return;
      setState(() => _createdOrder = created);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order submission failed: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults();
    ref.listen(authProvider, (_, next) {
      if (next.valueOrNull != null) {
        _prefillFields();
      }
    });
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(_createdOrder != null ? 'Order Confirmed' : 'Checkout'),
        leading: IconButton(
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.cart);
            }
          },
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
        ),
        actions: const <Widget>[
          Padding(
            padding: EdgeInsets.only(right: AppSpacing.pageMargin),
            child: Row(
              children: <Widget>[
                Icon(Icons.lock_outline, size: 16, color: AppColors.success),
                SizedBox(width: 4),
                PrecisionBadge(
                  label: 'VERIFIED COD',
                  backgroundColor: AppColors.tertiaryContainer,
                  textColor: AppColors.onTertiaryContainer,
                ),
              ],
            ),
          ),
        ],
      ),
      body: _createdOrder != null
          ? SafeArea(
              child: OrderConfirmationView.order(order: _createdOrder!),
            )
          : cart.isEmpty
              ? SafeArea(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.pageMargin),
                      child: EmptyErrorState(
                        icon: Icons.shopping_bag_outlined,
                        title: 'Nothing to checkout',
                        message:
                            'Your cart is empty. Add items before placing an order request.',
                        actionLabel: 'Back to Explore',
                        onAction: () => context.go(AppRoutes.explore),
                      ),
                    ),
                  ),
                )
              : SafeArea(
                  child: Form(
                    key: _formKey,
                    child: SingleChildScrollView(
                      key: const Key('checkout_list_view'),
                      padding: const EdgeInsets.all(AppSpacing.pageMargin),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                        Text(
                          '1. Delivery Details',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        PrecisionCard(
                          child: Column(
                            children: <Widget>[
                              TextFormField(
                                key: const Key('checkout_name_field'),
                                controller: _nameController,
                                decoration: const InputDecoration(
                                  labelText: 'Full Name',
                                  hintText: 'Recipient full name',
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().length < 2)
                                        ? 'Enter recipient name'
                                        : null,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              TextFormField(
                                key: const Key('checkout_phone_field'),
                                controller: _phoneController,
                                keyboardType: TextInputType.phone,
                                inputFormatters: <TextInputFormatter>[
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(10),
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Mobile Number (+91)',
                                  hintText: '10-digit mobile for verification call',
                                ),
                                validator: (v) =>
                                    Formatters.isValidIndianPhone(v ?? '')
                                        ? null
                                        : 'Enter a valid 10-digit Indian mobile',
                              ),
                              const SizedBox(height: AppSpacing.md),
                              TextFormField(
                                key: const Key('checkout_address_field'),
                                controller: _addressController,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  labelText: 'Delivery Address',
                                  hintText: 'House/Flat, street, area, landmark',
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().length < 6)
                                        ? 'Enter complete delivery address'
                                        : null,
                              ),
                              const SizedBox(height: AppSpacing.md),
                              TextFormField(
                                key: const Key('checkout_pincode_field'),
                                controller: _pincodeController,
                                keyboardType: TextInputType.number,
                                inputFormatters: <TextInputFormatter>[
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(6),
                                ],
                                decoration: InputDecoration(
                                  labelText: 'Pincode',
                                  hintText:
                                      'Serviceable: ${settings.serviceablePincodes.join(', ')}',
                                ),
                                validator: (v) {
                                  final raw = (v ?? '').trim();
                                  if (!Formatters.isValidPincode(raw)) {
                                    return 'Enter valid 6-digit pincode';
                                  }
                                  if (!settings.isPincodeServiceable(raw)) {
                                    return 'Delivery available in: ${settings.serviceablePincodes.join(', ')}';
                                  }
                                  return null;
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        Text(
                          '2. Price Breakdown',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        PrecisionCard(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            children: <Widget>[
                              _BreakdownRow(
                                label:
                                    'Items Total (${cart.totalItems} ${cart.totalItems == 1 ? 'item' : 'items'})',
                                value: Formatters.inr(cart.totalAmount),
                              ),
                              _BreakdownRow(
                                label:
                                    'Token Advance (-${Formatters.inr(cart.effectiveAdvance)} Adjusted in Final Bill)',
                                value:
                                    '-${Formatters.inr(cart.effectiveAdvance)}',
                                valueColor: AppColors.tertiary,
                              ),
                              const Divider(height: AppSpacing.lg),
                              _BreakdownRow(
                                label: 'Remaining Cash on Delivery (COD)',
                                value: Formatters.inr(cart.codBalance),
                                bold: true,
                                valueColor: AppColors.primary,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        Text(
                          '3. Pay ${Formatters.inr(AppConfig.tokenAdvanceAmount)} Token Advance',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'To prevent fake COD orders, pay a refundable ${Formatters.inr(AppConfig.tokenAdvanceAmount)} token advance via UPI (adjusted in your final bill).',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        PrecisionCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              FilledButton.icon(
                                key: const Key('checkout_pay_upi_btn'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.secondary,
                                  foregroundColor: AppColors.onSecondary,
                                ),
                                onPressed: _launchUpiIntent,
                                icon: const Icon(Icons.account_balance_wallet_outlined),
                                label: Text(
                                  'Pay ${Formatters.inr(AppConfig.tokenAdvanceAmount)} via UPI App',
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Theme(
                                data: theme.copyWith(
                                  dividerColor: Colors.transparent,
                                ),
                                child: ExpansionTile(
                                  key: const Key('checkout_qr_expansion'),
                                  tilePadding: EdgeInsets.zero,
                                  title: Text(
                                    'Paying from another phone? Show QR Code',
                                    style: theme.textTheme.titleSmall,
                                  ),
                                  children: <Widget>[
                                    Container(
                                      width: double.infinity,
                                      padding:
                                          const EdgeInsets.all(AppSpacing.md),
                                      decoration: BoxDecoration(
                                        color: AppColors.surfaceLow,
                                        borderRadius: BorderRadius.circular(
                                          AppRadii.card,
                                        ),
                                        border: Border.all(
                                          color: AppColors.outlineVariant,
                                        ),
                                      ),
                                      child: Column(
                                        children: <Widget>[
                                          if (settings.upiQrImageUrl != null &&
                                              settings.upiQrImageUrl!
                                                  .isNotEmpty)
                                            AppNetworkImage(
                                              imageUrl: settings.upiQrImageUrl,
                                              width: 180,
                                              height: 180,
                                              fit: BoxFit.contain,
                                              semanticLabel: 'Merchant UPI QR',
                                            )
                                          else
                                            Container(
                                              width: 160,
                                              height: 160,
                                              alignment: Alignment.center,
                                              decoration: BoxDecoration(
                                                color: AppColors.surfaceCard,
                                                borderRadius:
                                                    BorderRadius.circular(
                                                  AppRadii.card,
                                                ),
                                                border: Border.all(
                                                  color:
                                                      AppColors.outlineVariant,
                                                ),
                                              ),
                                              child: const Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: <Widget>[
                                                  Icon(
                                                    Icons.qr_code_2,
                                                    size: 72,
                                                    color: AppColors.secondary,
                                                  ),
                                                  SizedBox(
                                                    height: AppSpacing.xs,
                                                  ),
                                                  Text('Scan at Store / UPI'),
                                                ],
                                              ),
                                            ),
                                          const SizedBox(height: AppSpacing.sm),
                                          Text(
                                            'UPI ID: ${AppConfig.merchantUpiId}',
                                            style: AppTheme.monoStyle(
                                              fontSize: 12,
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Merchant: ${AppConfig.merchantName} · Amount: ${Formatters.inr(AppConfig.tokenAdvanceAmount)}',
                                            style: theme.textTheme.bodySmall,
                                            textAlign: TextAlign.center,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xl),
                        Text(
                          '4. Payment Proof Gate (Required)',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Attach your UPI payment screenshot OR enter the 12-digit UTR reference number to enable order submission.',
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        PrecisionCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              if (_paymentScreenshot != null) ...<Widget>[
                                Row(
                                  children: <Widget>[
                                    ClipRRect(
                                      borderRadius:
                                          BorderRadius.circular(AppRadii.sm),
                                      child: Image.memory(
                                        _paymentScreenshot!.bytes,
                                        width: 56,
                                        height: 56,
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.md),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            _paymentScreenshot!.fileName,
                                            style: theme.textTheme.titleSmall,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          Text(
                                            'Compressed: ${(_paymentScreenshot!.sizeBytes / 1024).toStringAsFixed(1)} KB',
                                            style: AppTheme.monoStyle(
                                              fontSize: 11,
                                              color: AppColors.tertiary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () => setState(
                                        () => _paymentScreenshot = null,
                                      ),
                                      tooltip: 'Remove screenshot',
                                      icon: const Icon(Icons.delete_outline),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.sm),
                              ],
                              OutlinedButton.icon(
                                key: const Key('checkout_upload_proof_btn'),
                                onPressed: _isCompressing
                                    ? null
                                    : _pickPaymentScreenshot,
                                icon: _isCompressing
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.upload_file_outlined),
                                label: Text(
                                  _isCompressing
                                      ? 'Compressing Screenshot...'
                                      : (_paymentScreenshot == null
                                          ? 'Upload Payment Screenshot'
                                          : 'Replace Screenshot'),
                                ),
                              ),
                              const Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: AppSpacing.md,
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Expanded(child: Divider()),
                                    Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: AppSpacing.sm,
                                      ),
                                      child: Text('OR'),
                                    ),
                                    Expanded(child: Divider()),
                                  ],
                                ),
                              ),
                              TextFormField(
                                key: const Key('checkout_utr_field'),
                                controller: _utrController,
                                keyboardType: TextInputType.number,
                                inputFormatters: <TextInputFormatter>[
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(12),
                                ],
                                style: AppTheme.monoStyle(
                                  fontSize: 14,
                                  lineHeight: 18,
                                ),
                                decoration: InputDecoration(
                                  labelText: '12-Digit UPI UTR Number',
                                  hintText: 'e.g. 412345678901',
                                  suffixIcon: Formatters.isValidUtr(
                                    _utrController.text,
                                  )
                                      ? const Icon(
                                          Icons.check_circle,
                                          color: AppColors.success,
                                        )
                                      : null,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],
                    ),
                  ),
                ),
              ),
      bottomNavigationBar: (_createdOrder != null || cart.isEmpty)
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
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (!_hasValidProof)
                        Padding(
                          padding:
                              const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: Text(
                            'Attach screenshot or enter 12-digit UTR to unlock order request.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.warning,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      FilledButton(
                        key: const Key('checkout_confirm_btn'),
                        onPressed: (_hasValidProof && !_isSubmitting)
                            ? _handleConfirmOrder
                            : null,
                        child: _isSubmitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.onPrimary,
                                ),
                              )
                            : const Text('Confirm Order Request'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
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
