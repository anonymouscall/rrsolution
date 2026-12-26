import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/app_settings.dart';
import '../../data/models/order.dart';
import '../../data/models/service_booking.dart';
import '../../data/providers/app_providers.dart';
import '../shared/widgets/precision_card.dart';

class OrderConfirmationView extends ConsumerWidget {
  const OrderConfirmationView.order({
    super.key,
    required Order this.order,
    this.onDone,
  }) : booking = null;

  const OrderConfirmationView.booking({
    super.key,
    required ServiceBooking this.booking,
    this.onDone,
  }) : order = null;

  final Order? order;
  final ServiceBooking? booking;
  final VoidCallback? onDone;

  String _buildConfirmationMessage(AppSettings settings) {
    final openNow = Formatters.isWithinShopHours(
      DateTime.now(),
      settings.shopOpenTime,
      settings.shopCloseTime,
    );
    if (openNow) {
      return 'Request Received — we will verify and call you within 15 minutes.';
    }
    return 'Request Received — our shop is currently closed (${settings.formattedShopHours}). We will verify and call you after ${settings.shopOpenTime} tomorrow.';
  }

  Future<void> _openWhatsApp(BuildContext context, String code) async {
    final isBooking = booking != null;
    final message = isBooking
        ? 'Hello ${AppConfig.appName}, I just submitted repair booking #$code.'
        : 'Hello ${AppConfig.appName}, I just placed order request #$code and would like to confirm.';
    final uri = AppConfig.buildWhatsAppUri(message: message);
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open WhatsApp on this device.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(appSettingsProvider).valueOrNull ?? AppSettings.defaults();
    final theme = Theme.of(context);
    final isOrder = order != null;
    final code = isOrder ? order!.orderCode : booking!.bookingCode;
    final confirmationMessage = _buildConfirmationMessage(settings);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.pageMargin),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              PrecisionCard(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: AppColors.tertiaryContainer,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                      ),
                      child: const Icon(
                        Icons.check_circle_outline,
                        size: 34,
                        color: AppColors.tertiary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    PrecisionBadge(
                      label: isOrder
                          ? 'ORDER REQUEST #$code'
                          : 'REPAIR BOOKING #$code',
                      backgroundColor: AppColors.secondary,
                      textColor: AppColors.onSecondary,
                      useMono: true,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      confirmationMessage,
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Shop Hours: ${settings.formattedShopHours}',
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              PrecisionCard(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isOrder ? 'Order & Payment Summary' : 'Booking Summary',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (isOrder) ...<Widget>[
                      _SummaryRow(
                        label: 'Items Total',
                        value: Formatters.inr(order!.totalAmount),
                      ),
                      _SummaryRow(
                        label: 'Token Advance (Adjusted in Final Bill)',
                        value: '-${Formatters.inr(order!.advancePaid)}',
                        highlightColor: AppColors.tertiary,
                      ),
                      const Divider(height: AppSpacing.lg),
                      _SummaryRow(
                        label: 'Remaining Cash on Delivery (COD)',
                        value: Formatters.inr(order!.codBalance),
                        bold: true,
                      ),
                      if (order!.utrNumber != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.sm),
                        _SummaryRow(
                          label: 'Submitted UTR',
                          value: order!.utrNumber!,
                        ),
                      ],
                    ] else ...<Widget>[
                      _SummaryRow(
                        label: 'Device',
                        value: booking!.deviceType,
                      ),
                      _SummaryRow(
                        label: 'Preferred Slot',
                        value: booking!.preferredSlot,
                      ),
                      _SummaryRow(
                        label: 'Visiting Charge (Adjusted in Final Bill)',
                        value: Formatters.inr(booking!.visitingCharge),
                        bold: true,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                key: const Key('confirmation_whatsapp_btn'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.secondary,
                  foregroundColor: AppColors.onSecondary,
                ),
                onPressed: () => _openWhatsApp(context, code),
                icon: const Icon(Icons.chat_outlined),
                label: const Text('Message Us on WhatsApp'),
              ),
              const SizedBox(height: AppSpacing.sm),
              FilledButton(
                onPressed: () => context.go(AppRoutes.orders),
                child: Text(isOrder ? 'View My Orders' : 'View My Bookings'),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton(
                onPressed: onDone ?? () => context.go(AppRoutes.explore),
                child: Text(isOrder ? 'Continue Shopping' : 'Book Another Repair'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.highlightColor,
    this.bold = false,
  });

  final String label;
  final String value;
  final Color? highlightColor;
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
              color: highlightColor ??
                  (bold ? AppColors.primary : AppColors.onSurface),
            ),
          ),
        ],
      ),
    );
  }
}
