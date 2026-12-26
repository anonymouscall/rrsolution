import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/app_config.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/app_user.dart';
import '../../data/models/order.dart';
import '../../data/models/service_booking.dart';
import '../../data/providers/auth_provider.dart';
import '../../data/providers/orders_provider.dart';
import '../auth/lazy_login_sheet.dart';
import '../settings/settings_sheet.dart';
import '../shared/widgets/app_network_image.dart';
import '../shared/widgets/empty_error_state.dart';
import '../shared/widgets/ios_motion.dart';
import '../shared/widgets/precision_card.dart';
import '../shared/widgets/skeleton_box.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  int _selectedTab = 0; // 0 = Product Orders, 1 = Repair Bookings

  Future<void> _launchExternal(Uri uri, String errorMessage) async {
    final launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errorMessage)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authAsync = ref.watch(authProvider);
    final user = authAsync.valueOrNull;
    final ordersAsync = ref.watch(ordersProvider);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Orders'),
            Text(
              user != null ? user.phone : 'Tracking & Account',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            key: const Key('orders_settings_btn'),
            onPressed: () => showSettingsSheet(context, ref),
            tooltip: 'Account & Legal Settings',
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: user == null
            ? _LoggedOutOrdersView(
                onSignIn: () => showLazyLoginSheet(
                  context,
                  ref,
                  contextTitle: 'Sign In to View Orders',
                ),
                onOpenSettings: () => showSettingsSheet(context, ref),
                onCallSupport: () => _launchExternal(
                  AppConfig.buildTelUri(),
                  'Unable to start phone call.',
                ),
                onWhatsAppSupport: () => _launchExternal(
                  AppConfig.buildWhatsAppUri(
                    message: 'Hello ${AppConfig.appName}, I need order help.',
                  ),
                  'Unable to open WhatsApp.',
                ),
              )
            : RefreshIndicator(
                onRefresh: () => ref.read(ordersProvider.notifier).refresh(),
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.pageMargin),
                  children: <Widget>[
                    IosSegmentedPill(
                      selectedIndex: _selectedTab,
                      labels: const <String>[
                        'Product Orders',
                        'Repair Bookings',
                      ],
                      itemKeys: const <Key?>[
                        Key('orders_tab_products'),
                        Key('orders_tab_repairs'),
                      ],
                      onChanged: (index) =>
                          setState(() => _selectedTab = index),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    ordersAsync.when(
                      loading: () => const OrderListSkeleton(),
                      error: (err, _) => EmptyErrorState(
                        icon: Icons.error_outline,
                        title: 'Could not load orders',
                        message: err.toString(),
                        isError: true,
                        actionLabel: 'Retry',
                        onAction: () =>
                            ref.read(ordersProvider.notifier).refresh(),
                      ),
                      data: (data) {
                        final content = _selectedTab == 0
                            ? _ProductOrdersSection(
                                key: const ValueKey<String>('orders_list'),
                                orders: data.orders,
                              )
                            : _RepairBookingsSection(
                                key: const ValueKey<String>('bookings_list'),
                                bookings: data.bookings,
                              );
                        return AnimatedSwitcher(
                          duration: IosMotion.tabSwitch,
                          switchInCurve: IosMotion.outExpo,
                          switchOutCurve: IosMotion.exitCubic,
                          transitionBuilder: (child, animation) => FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: const Offset(0, 0.03),
                                end: Offset.zero,
                              ).animate(animation),
                              child: child,
                            ),
                          ),
                          child: content,
                        );
                      },
                    ),
                    if (user.savedAddresses.isNotEmpty) ...<Widget>[
                      const SizedBox(height: AppSpacing.xl),
                      _SavedAddressesSection(addresses: user.savedAddresses),
                    ],
                    const SizedBox(height: AppSpacing.xl),
                    _SupportCard(
                      onCall: () => _launchExternal(
                        AppConfig.buildTelUri(),
                        'Unable to start phone call.',
                      ),
                      onWhatsApp: () => _launchExternal(
                        AppConfig.buildWhatsAppUri(
                          message:
                              'Hello ${AppConfig.appName}, I need support with my order/booking.',
                        ),
                        'Unable to open WhatsApp.',
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _LoggedOutOrdersView extends StatelessWidget {
  const _LoggedOutOrdersView({
    required this.onSignIn,
    required this.onOpenSettings,
    required this.onCallSupport,
    required this.onWhatsAppSupport,
  });

  final VoidCallback onSignIn;
  final VoidCallback onOpenSettings;
  final VoidCallback onCallSupport;
  final VoidCallback onWhatsAppSupport;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.pageMargin),
      children: <Widget>[
        EmptyErrorState(
          icon: Icons.receipt_long_outlined,
          title: 'Sign in to view your orders & repairs',
          message:
              'Verify your +91 phone number via 6-digit OTP to track product deliveries, download GST invoices, and check technician visits.',
          actionLabel: 'Sign In with Phone',
          onAction: onSignIn,
        ),
        const SizedBox(height: AppSpacing.md),
        PrecisionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Legal, Policies & Account Settings',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Access Privacy Policy, Terms, Indian E-Commerce disclosures, or Delete Account anytime.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: onOpenSettings,
                icon: const Icon(Icons.settings_outlined),
                label: const Text('Open Settings & Legal'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _SupportCard(
          onCall: onCallSupport,
          onWhatsApp: onWhatsAppSupport,
        ),
      ],
    );
  }
}

class _ProductOrdersSection extends StatelessWidget {
  const _ProductOrdersSection({super.key, required this.orders});

  final List<Order> orders;

  @override
  Widget build(BuildContext context) {
    if (orders.isEmpty) {
      return EmptyErrorState(
        icon: Icons.shopping_bag_outlined,
        title: 'No product orders yet',
        message:
            'Your confirmed COD + ₹${AppConfig.tokenAdvanceAmount} UPI token advance orders will appear here.',
        actionLabel: 'Shop Electronics',
        onAction: () => context.go(AppRoutes.explore),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: orders.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) => IosStaggeredEntrance(
        index: index,
        child: _OrderCard(order: orders[index]),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final firstItem = order.items.isNotEmpty ? order.items.first : null;
    final dateStr = DateFormat('dd MMM yyyy').format(order.createdAt);
    final routeId = order.id.isNotEmpty ? order.id : order.orderCode;
    final isCancelled = order.status == OrderStatus.cancelled;

    return PrecisionCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      onTap: () => context.push(
        AppRoutes.orderDetailPath(routeId, type: 'order'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                '#${order.orderCode}',
                style: AppTheme.monoStyle(fontSize: 13),
              ),
              PrecisionBadge(
                label: order.status.label.toUpperCase(),
                backgroundColor: isCancelled
                    ? AppColors.errorContainer
                    : order.status == OrderStatus.delivered
                        ? AppColors.tertiaryContainer
                        : AppColors.primaryContainer,
                textColor: isCancelled
                    ? AppColors.onErrorContainer
                    : order.status == OrderStatus.delivered
                        ? AppColors.onTertiaryContainer
                        : AppColors.onPrimaryContainer,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              AppNetworkImage(
                imageUrl: firstItem?.imageUrl,
                width: 56,
                height: 56,
                semanticLabel: firstItem?.productName,
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      firstItem?.productName ?? 'Electronics Order',
                      style: theme.textTheme.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${order.items.length} ${order.items.length == 1 ? 'item' : 'items'} · $dateStr',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _OrderProgressBar(status: order.status),
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Total / COD Balance',
                      style: theme.textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${Formatters.inr(order.totalAmount)} (COD ${Formatters.inr(order.codBalance)})',
                      style: AppTheme.monoStyle(
                        fontSize: 12,
                        color: AppColors.primary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              TextButton.icon(
                onPressed: () => context.push(
                  AppRoutes.orderDetailPath(routeId, type: 'order'),
                ),
                icon: const Icon(Icons.chevron_right),
                label: const Text('Details'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OrderProgressBar extends StatelessWidget {
  const _OrderProgressBar({required this.status});

  final OrderStatus status;

  static const List<OrderStatus> _steps = <OrderStatus>[
    OrderStatus.pendingCall,
    OrderStatus.confirmedPaid,
    OrderStatus.packed,
    OrderStatus.outForDelivery,
    OrderStatus.delivered,
  ];

  @override
  Widget build(BuildContext context) {
    if (status == OrderStatus.cancelled) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: AppColors.errorContainer,
          borderRadius: BorderRadius.circular(AppRadii.sm),
        ),
        child: Text(
          'Order Cancelled — contact support if advance refund is pending.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.onErrorContainer,
              ),
        ),
      );
    }

    final activeIndex = _steps.indexOf(status).clamp(0, _steps.length - 1);
    return Row(
      children: List<Widget>.generate(_steps.length, (i) {
        final filled = i <= activeIndex;
        return Expanded(
          child: Container(
            height: 6,
            margin: EdgeInsets.only(right: i < _steps.length - 1 ? 4 : 0),
            decoration: BoxDecoration(
              color: filled ? AppColors.primary : AppColors.surfaceHigh,
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
          ),
        );
      }),
    );
  }
}

class _RepairBookingsSection extends StatelessWidget {
  const _RepairBookingsSection({super.key, required this.bookings});

  final List<ServiceBooking> bookings;

  @override
  Widget build(BuildContext context) {
    if (bookings.isEmpty) {
      return EmptyErrorState(
        icon: Icons.home_repair_service_outlined,
        title: 'No repair bookings yet',
        message:
            'Need AC, TV, laptop, or appliance diagnostics? Book a certified technician at home.',
        actionLabel: 'Book Technician',
        onAction: () => context.go(AppRoutes.services),
      );
    }

    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: bookings.length,
      separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
      itemBuilder: (context, index) => IosStaggeredEntrance(
        index: index,
        child: _BookingCard(booking: bookings[index]),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.booking});

  final ServiceBooking booking;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final routeId =
        booking.id.isNotEmpty ? booking.id : booking.bookingCode;
    final isCancelled = booking.status == BookingStatus.cancelled;

    return PrecisionCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      onTap: () => context.push(
        AppRoutes.orderDetailPath(routeId, type: 'booking'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                '#${booking.bookingCode}',
                style: AppTheme.monoStyle(fontSize: 13),
              ),
              PrecisionBadge(
                label: booking.status.label.toUpperCase(),
                backgroundColor: isCancelled
                    ? AppColors.errorContainer
                    : booking.status == BookingStatus.completed
                        ? AppColors.tertiaryContainer
                        : AppColors.secondaryContainer,
                textColor: isCancelled
                    ? AppColors.onErrorContainer
                    : booking.status == BookingStatus.completed
                        ? AppColors.onTertiaryContainer
                        : AppColors.onSecondaryContainer,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            booking.deviceType,
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 2),
          Text(
            booking.issueDescription,
            style: theme.textTheme.bodySmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Text(
                  'Slot: ${booking.preferredSlot}',
                  style: AppTheme.monoStyle(
                    fontSize: 11,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                Formatters.inr(booking.visitingCharge),
                style: AppTheme.monoStyle(
                  fontSize: 14,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SavedAddressesSection extends StatelessWidget {
  const _SavedAddressesSection({required this.addresses});

  final List<SavedAddress> addresses;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Saved Addresses', style: theme.textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.sm),
        for (final addr in addresses) ...<Widget>[
          PrecisionCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Icon(Icons.location_on_outlined, size: 20),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text(addr.label, style: theme.textTheme.titleSmall),
                          if (addr.isDefault) ...<Widget>[
                            const SizedBox(width: AppSpacing.sm),
                            const PrecisionBadge(
                              label: 'DEFAULT',
                              backgroundColor: AppColors.secondary,
                              textColor: AppColors.onSecondary,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${addr.addressLine} — ${addr.pincode}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

class _SupportCard extends StatelessWidget {
  const _SupportCard({
    required this.onCall,
    required this.onWhatsApp,
  });

  final VoidCallback onCall;
  final VoidCallback onWhatsApp;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PrecisionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(AppRadii.sm),
                ),
                child: const Icon(
                  Icons.support_agent,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Need Order or Repair Help?',
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      'Shop Hours: ${AppConfig.shopHours}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onCall,
                  icon: const Icon(Icons.call_outlined, size: 18),
                  label: const Text('Call'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.secondary,
                    foregroundColor: AppColors.onSecondary,
                  ),
                  onPressed: onWhatsApp,
                  icon: const Icon(Icons.chat_outlined, size: 18),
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
