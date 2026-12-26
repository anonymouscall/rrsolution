import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/config/app_config.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'data/providers/app_providers.dart';
import 'data/providers/auth_provider.dart';
import 'data/providers/cart_provider.dart';
import 'data/services/local_storage_service.dart';
import 'features/auth/lazy_login_sheet.dart';
import 'features/cart/cart_screen.dart';
import 'features/checkout/checkout_screen.dart';
import 'features/explore/explore_screen.dart';
import 'features/force_update/force_update_screen.dart';
import 'features/order_detail/order_detail_screen.dart';
import 'features/orders/orders_screen.dart';
import 'features/product_detail/product_detail_screen.dart';
import 'features/services/services_screen.dart';
import 'features/shared/widgets/ios_motion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: <Override>[
        localStorageServiceProvider.overrideWithValue(
          LocalStorageService(preferences: prefs),
        ),
      ],
      child: const CircuitryShopApp(),
    ),
  );
}

AppRouteBuilders buildAppRouteBuilders() {
  return AppRouteBuilders(
    exploreBuilder: (_) => const ExploreScreen(),
    servicesBuilder: (_) => const ServicesScreen(),
    cartBuilder: (_) => const CartScreen(),
    ordersBuilder: (_) => const OrdersScreen(),
    productDetailBuilder: (_, id) => ProductDetailScreen(productId: id),
    checkoutBuilder: (_) => const CheckoutScreen(),
    orderDetailBuilder: (_, id, type) =>
        OrderDetailScreen(recordId: id, type: type),
    forceUpdateBuilder: (_) => const ForceUpdateScreen(),
  );
}

class CircuitryShopApp extends ConsumerStatefulWidget {
  const CircuitryShopApp({super.key});

  @override
  ConsumerState<CircuitryShopApp> createState() => _CircuitryShopAppState();
}

class _CircuitryShopAppState extends ConsumerState<CircuitryShopApp> {
  final ValueNotifier<int> _cartCountNotifier = ValueNotifier<int>(0);
  final ValueNotifier<bool> _forceUpdateNotifier = ValueNotifier<bool>(false);
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _cartCountNotifier.value = ref.read(cartTotalItemsProvider);
    _forceUpdateNotifier.value =
        ref.read(forceUpdateRequiredProvider).valueOrNull ?? false;

    _router = createAppRouter(
      builders: buildAppRouteBuilders(),
      cartCountListenable: _cartCountNotifier,
      refreshListenable: _forceUpdateNotifier,
      redirect: (context, state) {
        final mustUpdate = _forceUpdateNotifier.value;
        final isForceUpdateRoute =
            state.matchedLocation == AppRoutes.forceUpdate;
        if (mustUpdate && !isForceUpdateRoute) {
          return AppRoutes.forceUpdate;
        }
        if (!mustUpdate && isForceUpdateRoute) {
          return AppRoutes.explore;
        }
        return null;
      },
      onBeforeSelectOrdersTab: (ctx) async {
        final user = ref.read(authProvider).valueOrNull;
        if (user == null) {
          await showLazyLoginSheet(
            ctx,
            ref,
            contextTitle: 'Sign In to View Orders',
          );
        }
      },
    );
  }

  @override
  void dispose() {
    _router.dispose();
    _cartCountNotifier.dispose();
    _forceUpdateNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(cartTotalItemsProvider, (_, next) {
      _cartCountNotifier.value = next;
    });
    ref.listen<AsyncValue<bool>>(forceUpdateRequiredProvider, (_, next) {
      final requiredUpdate = next.valueOrNull ?? false;
      if (_forceUpdateNotifier.value != requiredUpdate) {
        _forceUpdateNotifier.value = requiredUpdate;
      }
    });

    return MaterialApp.router(
      title: AppConfig.appName,
      theme: AppTheme.light(),
      scrollBehavior: const IosScrollBehavior(),
      routerConfig: _router,
      debugShowCheckedModeBanner: false,
    );
  }
}
