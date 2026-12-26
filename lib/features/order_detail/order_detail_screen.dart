import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/order.dart';
import '../../data/models/service_booking.dart';
import '../../data/providers/orders_provider.dart';
import '../shared/widgets/app_network_image.dart';
import '../shared/widgets/empty_error_state.dart';
import '../shared/widgets/precision_card.dart';
import '../shared/widgets/skeleton_box.dart';

class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({
    super.key,
    required this.recordId,
    this.type = 'order',
  });

  final String recordId;
  final String type;

  Future<void> _launchExternal(
    BuildContext context,
    Uri uri,
    String errorMessage,
  ) async {
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage)),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ordersAsync = ref.watch(ordersProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          type == 'booking' ? 'Repair Booking Detail' : 'Order Detail',
        ),
        leading: IconButton(
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRoutes.orders);
            }
          },
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: ordersAsync.when(
        loading: () => const Padding(
          padding: EdgeInsets.all(AppSpacing.pageMargin),
          child: OrderListSkeleton(itemCount: 2),
        ),
        error: (err, _) => Padding(
          padding: const EdgeInsets.all(AppSpacing.pageMargin),
          child: Center(
            child: EmptyErrorState(
              icon: Icons.error_outline,
              title: 'Unable to load details',
              message: err.toString(),
              isError: true,
              actionLabel: 'Retry',
              onAction: () => ref.read(ordersProvider.notifier).refresh(),
            ),
          ),
        ),
        data: (state) {
          final order = type == 'booking'
              ? null
              : (state.findOrderByIdOrCode(recordId));
          final booking = type == 'booking'
              ? state.findBookingByIdOrCode(recordId)
              : (order == null ? state.findBookingByIdOrCode(recordId) : null);
          final resolvedOrder = order ??
              (booking == null ? state.findOrderByIdOrCode(recordId) : null);

          if (resolvedOrder != null) {
            return _OrderDetailContent(
              order: resolvedOrder,
              onLaunchUri: (uri, msg) => _launchExternal(context, uri, msg),
            );
          }
          if (booking != null) {
            return _BookingDetailContent(
              booking: booking,
              onLaunchUri: (uri, msg) => _launchExternal(context, uri, msg),
            );
          }
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.pageMargin),
            child: Center(
              child: EmptyErrorState(
                icon: Icons.search_off_outlined,
                title: 'Record not found',
                message: 'Could not find order or booking #$recordId.',
                actionLabel: 'Back to Orders',
                onAction: () => context.go(AppRoutes.orders),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _OrderDetailContent extends StatelessWidget {
  const _OrderDetailContent({
    required this.order,
    required this.onLaunchUri,
  });

  final Order order;
  final void Function(Uri uri, String errorMessage) onLaunchUri;

  static const List<({OrderStatus status, String title, String subtitle})>
      _timelineSteps = <({OrderStatus status, String title, String subtitle})>[
    (
      status: OrderStatus.pendingCall,
      title: 'Request Received (Pending Verification Call)',
      subtitle: 'Our desk will verify your ₹${AppConfig.tokenAdvanceAmount} token advance & confirm dispatch.',
    ),
    (
      status: OrderStatus.confirmedPaid,
      title: 'Advance Verified & Order Confirmed',
      subtitle: 'Order queued at our electronics store.',
    ),
    (
      status: OrderStatus.packed,
      title: 'Packed & QC Checked',
      subtitle: 'Serial/IMEI recorded and sealed for delivery.',
    ),
    (
      status: OrderStatus.outForDelivery,
      title: 'Out for Delivery',
      subtitle: 'Pay remaining COD via cash or UPI on doorstep inspection.',
    ),
    (
      status: OrderStatus.delivered,
      title: 'Delivered',
      subtitle: 'GST Tax Invoice & warranty active.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateStr = DateFormat('dd MMM yyyy, hh:mm a').format(order.createdAt);
    final activeStepIndex = _timelineSteps
        .indexWhere((s) => s.status == order.status);
    final isCancelled = order.status == OrderStatus.cancelled;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.pageMargin),
        children: <Widget>[
          PrecisionCard(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '#${order.orderCode}',
                      style: AppTheme.monoStyle(fontSize: 16, lineHeight: 20),
                    ),
                    const SizedBox(height: 2),
                    Text(dateStr, style: theme.textTheme.bodySmall),
                  ],
                ),
                PrecisionBadge(
                  label: order.status.label.toUpperCase(),
                  backgroundColor: isCancelled
                      ? AppColors.errorContainer
                      : AppColors.primaryContainer,
                  textColor: isCancelled
                      ? AppColors.onErrorContainer
                      : AppColors.onPrimaryContainer,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PrecisionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Ordered Items', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.md),
                for (var i = 0; i < order.items.length; i++) ...<Widget>[
                  Row(
                    children: <Widget>[
                      AppNetworkImage(
                        imageUrl: order.items[i].imageUrl,
                        width: 52,
                        height: 52,
                        semanticLabel: order.items[i].productName,
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              order.items[i].productName,
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(
                              'Qty ${order.items[i].quantity} · ${Formatters.inr(order.items[i].unitPrice)}',
                              style: AppTheme.monoStyle(
                                fontSize: 12,
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        Formatters.inr(order.items[i].lineTotal),
                        style: AppTheme.monoStyle(fontSize: 13),
                      ),
                    ],
                  ),
                  if (i < order.items.length - 1)
                    const Divider(height: AppSpacing.lg),
                ],
                const Divider(height: AppSpacing.xl),
                _DetailPriceRow(
                  label: 'Items Total',
                  value: Formatters.inr(order.totalAmount),
                ),
                _DetailPriceRow(
                  label: 'Token Advance Paid',
                  value: '-${Formatters.inr(order.advancePaid)}',
                  color: AppColors.tertiary,
                ),
                _DetailPriceRow(
                  label: 'Remaining COD Balance',
                  value: Formatters.inr(order.codBalance),
                  bold: true,
                  color: AppColors.primary,
                ),
                if (order.utrNumber != null)
                  _DetailPriceRow(
                    label: 'UTR Reference',
                    value: order.utrNumber!,
                  ),
                if (order.serialNumberImei != null)
                  _DetailPriceRow(
                    label: 'Serial / IMEI',
                    value: order.serialNumberImei!,
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PrecisionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Delivery Address', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(order.customerName, style: theme.textTheme.titleSmall),
                Text(
                  '${order.address} — ${order.pincode}',
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  order.phone,
                  style: AppTheme.monoStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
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
                Text('Order Timeline', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.md),
                if (isCancelled)
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.errorContainer,
                      borderRadius: BorderRadius.circular(AppRadii.card),
                    ),
                    child: Text(
                      'This order was cancelled. Reach out on WhatsApp or Call for token advance refund status.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.onErrorContainer,
                      ),
                    ),
                  )
                else
                  Column(
                    children: List<Widget>.generate(_timelineSteps.length, (i) {
                      final step = _timelineSteps[i];
                      final completed =
                          activeStepIndex >= 0 && i <= activeStepIndex;
                      final isLast = i == _timelineSteps.length - 1;
                      return _TimelineTile(
                        title: step.title,
                        subtitle: step.subtitle,
                        completed: completed,
                        isLast: isLast,
                      );
                    }),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (order.invoicePdfUrl != null && order.invoicePdfUrl!.isNotEmpty)
            PrecisionCard(
              child: Row(
                children: <Widget>[
                  const Icon(Icons.description_outlined),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'GST Tax Invoice (PDF)',
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          'Includes serial number & warranty details',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    key: const Key('order_detail_invoice_btn'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: AppColors.onSecondary,
                    ),
                    onPressed: () => onLaunchUri(
                      Uri.parse(order.invoicePdfUrl!),
                      'Unable to open GST Invoice PDF.',
                    ),
                    icon: const Icon(Icons.download, size: 18),
                    label: const Text('Download'),
                  ),
                ],
              ),
            )
          else
            PrecisionCard(
              backgroundColor: AppColors.surfaceLow,
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.description_outlined,
                    color: AppColors.outline,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Text(
                      'GST Tax Invoice PDF will appear here once uploaded by the store.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => onLaunchUri(
                    AppConfig.buildTelUri(),
                    'Unable to start phone call.',
                  ),
                  icon: const Icon(Icons.call_outlined),
                  label: const Text('Call Support'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.secondary,
                    foregroundColor: AppColors.onSecondary,
                  ),
                  onPressed: () => onLaunchUri(
                    AppConfig.buildWhatsAppUri(
                      message:
                          'Hello ${AppConfig.appName}, I need help with Order #${order.orderCode}.',
                    ),
                    'Unable to open WhatsApp.',
                  ),
                  icon: const Icon(Icons.chat_outlined),
                  label: const Text('WhatsApp'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BookingDetailContent extends StatelessWidget {
  const _BookingDetailContent({
    required this.booking,
    required this.onLaunchUri,
  });

  final ServiceBooking booking;
  final void Function(Uri uri, String errorMessage) onLaunchUri;

  static const List<({BookingStatus status, String title, String subtitle})>
      _bookingSteps = <({BookingStatus status, String title, String subtitle})>[
    (
      status: BookingStatus.pendingCall,
      title: 'Request Received (Pending Verification Call)',
      subtitle: 'Our repair desk will confirm your preferred technician slot.',
    ),
    (
      status: BookingStatus.scheduled,
      title: 'Technician Scheduled',
      subtitle: 'Assigned certified technician will arrive in the booked slot.',
    ),
    (
      status: BookingStatus.completed,
      title: 'Repair Completed',
      subtitle: '90-day component/repair warranty active.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateStr =
        DateFormat('dd MMM yyyy, hh:mm a').format(booking.createdAt);
    final isCancelled = booking.status == BookingStatus.cancelled;
    final activeIndex =
        _bookingSteps.indexWhere((s) => s.status == booking.status);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.pageMargin),
        children: <Widget>[
          PrecisionCard(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '#${booking.bookingCode}',
                      style: AppTheme.monoStyle(fontSize: 16, lineHeight: 20),
                    ),
                    const SizedBox(height: 2),
                    Text(dateStr, style: theme.textTheme.bodySmall),
                  ],
                ),
                PrecisionBadge(
                  label: booking.status.label.toUpperCase(),
                  backgroundColor: isCancelled
                      ? AppColors.errorContainer
                      : AppColors.tertiaryContainer,
                  textColor: isCancelled
                      ? AppColors.onErrorContainer
                      : AppColors.onTertiaryContainer,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PrecisionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(booking.deviceType, style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  booking.issueDescription,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                const Divider(height: AppSpacing.lg),
                _DetailPriceRow(
                  label: 'Preferred Slot',
                  value: booking.preferredSlot,
                ),
                _DetailPriceRow(
                  label: 'Visiting Charge',
                  value: Formatters.inr(booking.visitingCharge),
                  bold: true,
                  color: AppColors.primary,
                ),
                if (booking.photoUrl != null &&
                    booking.photoUrl!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.md),
                  AppNetworkImage(
                    imageUrl: booking.photoUrl,
                    width: double.infinity,
                    height: 160,
                    semanticLabel: 'Uploaded device fault photo',
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PrecisionCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('Service Address', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.xs),
                Text(booking.customerName, style: theme.textTheme.titleSmall),
                Text(
                  '${booking.address} — ${booking.pincode}',
                  style: theme.textTheme.bodySmall,
                ),
                Text(
                  booking.phone,
                  style: AppTheme.monoStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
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
                Text('Booking Timeline', style: theme.textTheme.titleMedium),
                const SizedBox(height: AppSpacing.md),
                if (isCancelled)
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: AppColors.errorContainer,
                      borderRadius: BorderRadius.circular(AppRadii.card),
                    ),
                    child: Text(
                      'This repair booking was cancelled.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.onErrorContainer,
                      ),
                    ),
                  )
                else
                  Column(
                    children: List<Widget>.generate(_bookingSteps.length, (i) {
                      final step = _bookingSteps[i];
                      final completed =
                          activeIndex >= 0 && i <= activeIndex;
                      return _TimelineTile(
                        title: step.title,
                        subtitle: step.subtitle,
                        completed: completed,
                        isLast: i == _bookingSteps.length - 1,
                      );
                    }),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => onLaunchUri(
                    AppConfig.buildTelUri(),
                    'Unable to start phone call.',
                  ),
                  icon: const Icon(Icons.call_outlined),
                  label: const Text('Call Support'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.secondary,
                    foregroundColor: AppColors.onSecondary,
                  ),
                  onPressed: () => onLaunchUri(
                    AppConfig.buildWhatsAppUri(
                      message:
                          'Hello ${AppConfig.appName}, I need help with Repair Booking #${booking.bookingCode}.',
                    ),
                    'Unable to open WhatsApp.',
                  ),
                  icon: const Icon(Icons.chat_outlined),
                  label: const Text('WhatsApp'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailPriceRow extends StatelessWidget {
  const _DetailPriceRow({
    required this.label,
    required this.value,
    this.color,
    this.bold = false,
  });

  final String label;
  final String value;
  final Color? color;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: bold
                  ? theme.textTheme.titleSmall
                  : theme.textTheme.bodySmall,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            value,
            style: AppTheme.monoStyle(
              fontSize: bold ? 14 : 12,
              lineHeight: 16,
              color: color ?? AppColors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimelineTile extends StatelessWidget {
  const _TimelineTile({
    required this.title,
    required this.subtitle,
    required this.completed,
    required this.isLast,
  });

  final String title;
  final String subtitle;
  final bool completed;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dotColor = completed ? AppColors.primary : AppColors.surfaceHigh;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(
            width: 24,
            child: Column(
              children: <Widget>[
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      color: completed
                          ? AppColors.primary
                          : AppColors.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                bottom: isLast ? 0 : AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: completed
                          ? AppColors.onSurface
                          : AppColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
