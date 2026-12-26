import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../features/shared/widgets/ios_motion.dart';
import '../theme/app_theme.dart';

class AppRoutes {
  const AppRoutes._();

  static const String explore = '/explore';
  static const String services = '/services';
  static const String cart = '/cart';
  static const String orders = '/orders';
  static const String productDetail = '/product/:id';
  static const String checkout = '/checkout';
  static const String orderDetail = '/order/:id';
  static const String forceUpdate = '/force-update';

  static String productDetailPath(String id) => '/product/$id';

  static String orderDetailPath(String id, {String type = 'order'}) =>
      '/order/$id?type=$type';
}

class AppRouteBuilders {
  const AppRouteBuilders({
    this.exploreBuilder,
    this.servicesBuilder,
    this.cartBuilder,
    this.ordersBuilder,
    this.productDetailBuilder,
    this.checkoutBuilder,
    this.orderDetailBuilder,
    this.forceUpdateBuilder,
  });

  final WidgetBuilder? exploreBuilder;
  final WidgetBuilder? servicesBuilder;
  final WidgetBuilder? cartBuilder;
  final WidgetBuilder? ordersBuilder;
  final Widget Function(BuildContext context, String productId)?
      productDetailBuilder;
  final WidgetBuilder? checkoutBuilder;
  final Widget Function(BuildContext context, String id, String type)?
      orderDetailBuilder;
  final WidgetBuilder? forceUpdateBuilder;
}

class AppNavShell extends StatelessWidget {
  const AppNavShell({
    super.key,
    required this.navigationShell,
    this.cartCountListenable,
    this.onBeforeSelectOrdersTab,
  });

  final StatefulNavigationShell navigationShell;
  final ValueListenable<int>? cartCountListenable;
  final Future<void> Function(BuildContext context)? onBeforeSelectOrdersTab;

  Future<void> _handleDestinationSelected(BuildContext context, int index) async {
    HapticFeedback.selectionClick();
    if (index == 3 && onBeforeSelectOrdersTab != null) {
      await onBeforeSelectOrdersTab!(context);
      if (!context.mounted) {
        return;
      }
    }
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedIndex = navigationShell.currentIndex;
    return Scaffold(
      extendBody: false,
      body: navigationShell,
      bottomNavigationBar: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.surfaceCard.withValues(alpha: 0.90),
              border: const Border(
                top: BorderSide(color: AppColors.outlineVariant, width: 0.5),
              ),
            ),
            child: NavigationBar(
              backgroundColor: Colors.transparent,
              selectedIndex: selectedIndex,
              onDestinationSelected: (index) =>
                  _handleDestinationSelected(context, index),
              destinations: <Widget>[
                NavigationDestination(
                  icon: const Icon(Icons.explore_outlined),
                  selectedIcon: AnimatedScale(
                    scale: selectedIndex == 0 ? 1.06 : 1.0,
                    duration: IosMotion.quick,
                    curve: IosMotion.outExpo,
                    child: const Icon(Icons.explore),
                  ),
                  label: 'Explore',
                ),
                NavigationDestination(
                  icon: const Icon(Icons.home_repair_service_outlined),
                  selectedIcon: AnimatedScale(
                    scale: selectedIndex == 1 ? 1.06 : 1.0,
                    duration: IosMotion.quick,
                    curve: IosMotion.outExpo,
                    child: const Icon(Icons.home_repair_service),
                  ),
                  label: 'Services',
                ),
                NavigationDestination(
                  icon: _CartBadgeIcon(
                    icon: Icons.shopping_cart_outlined,
                    cartCountListenable: cartCountListenable,
                  ),
                  selectedIcon: AnimatedScale(
                    scale: selectedIndex == 2 ? 1.06 : 1.0,
                    duration: IosMotion.quick,
                    curve: IosMotion.outExpo,
                    child: _CartBadgeIcon(
                      icon: Icons.shopping_cart,
                      cartCountListenable: cartCountListenable,
                    ),
                  ),
                  label: 'Cart',
                ),
                NavigationDestination(
                  icon: const Icon(Icons.receipt_long_outlined),
                  selectedIcon: AnimatedScale(
                    scale: selectedIndex == 3 ? 1.06 : 1.0,
                    duration: IosMotion.quick,
                    curve: IosMotion.outExpo,
                    child: const Icon(Icons.receipt_long),
                  ),
                  label: 'Orders',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CartBadgeIcon extends StatelessWidget {
  const _CartBadgeIcon({
    required this.icon,
    this.cartCountListenable,
  });

  final IconData icon;
  final ValueListenable<int>? cartCountListenable;

  @override
  Widget build(BuildContext context) {
    final listenable = cartCountListenable;
    if (listenable == null) {
      return Icon(icon);
    }
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return ValueListenableBuilder<int>(
      valueListenable: listenable,
      builder: (context, count, _) {
        final badgeWidget = count <= 0
            ? Icon(icon, key: const ValueKey<int>(0))
            : Badge.count(
                key: ValueKey<int>(count),
                count: count,
                backgroundColor: AppColors.primary,
                textColor: AppColors.onPrimary,
                child: Icon(icon),
              );
        if (disableAnimations) {
          return badgeWidget;
        }
        return AnimatedSwitcher(
          duration: IosMotion.quick,
          switchInCurve: IosMotion.outExpo,
          switchOutCurve: IosMotion.exitCubic,
          transitionBuilder: (child, animation) => ScaleTransition(
            scale: Tween<double>(begin: 0.85, end: 1.0).animate(animation),
            child: child,
          ),
          child: badgeWidget,
        );
      },
    );
  }
}

GoRouter createAppRouter({
  AppRouteBuilders builders = const AppRouteBuilders(),
  String initialLocation = AppRoutes.explore,
  ValueListenable<int>? cartCountListenable,
  Future<void> Function(BuildContext context)? onBeforeSelectOrdersTab,
  GlobalKey<NavigatorState>? rootNavigatorKey,
  Listenable? refreshListenable,
  String? Function(BuildContext context, GoRouterState state)? redirect,
}) {
  final effectiveRootKey =
      rootNavigatorKey ?? GlobalKey<NavigatorState>(debugLabel: 'root');

  return GoRouter(
    navigatorKey: effectiveRootKey,
    initialLocation: initialLocation,
    refreshListenable: refreshListenable,
    redirect: redirect,
    routes: <RouteBase>[
      GoRoute(
        path: '/',
        redirect: (_, _) => AppRoutes.explore,
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppNavShell(
            navigationShell: navigationShell,
            cartCountListenable: cartCountListenable,
            onBeforeSelectOrdersTab: onBeforeSelectOrdersTab,
          );
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.explore,
                builder: (context, state) =>
                    builders.exploreBuilder?.call(context) ??
                    const _RoutePlaceholder(title: 'Explore'),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.services,
                builder: (context, state) =>
                    builders.servicesBuilder?.call(context) ??
                    const _RoutePlaceholder(title: 'Services'),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.cart,
                builder: (context, state) =>
                    builders.cartBuilder?.call(context) ??
                    const _RoutePlaceholder(title: 'Cart'),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: AppRoutes.orders,
                builder: (context, state) =>
                    builders.ordersBuilder?.call(context) ??
                    const _RoutePlaceholder(title: 'Orders'),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.productDetail,
        parentNavigatorKey: effectiveRootKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          return builders.productDetailBuilder?.call(context, id) ??
              _RoutePlaceholder(title: 'Product $id');
        },
      ),
      GoRoute(
        path: AppRoutes.checkout,
        parentNavigatorKey: effectiveRootKey,
        builder: (context, state) =>
            builders.checkoutBuilder?.call(context) ??
            const _RoutePlaceholder(title: 'Checkout'),
      ),
      GoRoute(
        path: AppRoutes.orderDetail,
        parentNavigatorKey: effectiveRootKey,
        builder: (context, state) {
          final id = state.pathParameters['id'] ?? '';
          final type = state.uri.queryParameters['type'] ?? 'order';
          return builders.orderDetailBuilder?.call(context, id, type) ??
              _RoutePlaceholder(title: 'Order $id ($type)');
        },
      ),
      GoRoute(
        path: AppRoutes.forceUpdate,
        parentNavigatorKey: effectiveRootKey,
        builder: (context, state) =>
            builders.forceUpdateBuilder?.call(context) ??
            const _RoutePlaceholder(title: 'Update Required'),
      ),
    ],
  );
}

class _RoutePlaceholder extends StatelessWidget {
  const _RoutePlaceholder({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(child: Text(title)),
    );
  }
}
