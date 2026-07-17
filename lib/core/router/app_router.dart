import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/history/screens/transaction_detail_screen.dart';
import '../../features/history/screens/transactions_screen.dart';
import '../../features/methods/screens/payment_methods_screen.dart';
import '../../features/payment/screens/card_form_screen.dart';
import '../../features/payment/screens/checkout_screen.dart';
import '../../features/payment/screens/payment_success_screen.dart';
import '../../features/subscription/screens/manage_subscription_screen.dart';
import '../../features/subscription/screens/plans_screen.dart';
import '../../shared/models/payment_models.dart';
import '../../shared/models/transaction_models.dart';
import '../../shared/screens/home_screen.dart';
import '../../shared/widgets/error_view.dart';

class AppRoutes {
  const AppRoutes._();

  static const String home = '/';
  static const String checkout = '/checkout';
  static const String cardForm = '/checkout/card';
  static const String paymentSuccess = '/payment/success';
  static const String plans = '/plans';
  static const String manageSubscription = '/plans/manage';
  static const String paymentMethods = '/payment-methods';
  static const String transactions = '/transactions';
}

/// Routes that receive a model via `extra` degrade to the home screen when
/// `extra` is missing — that happens on a deep link or a hot restart, and
/// blindly casting would crash the app instead.
class AppRouter {
  const AppRouter._();

  static GoRouter create() => GoRouter(
        initialLocation: AppRoutes.home,
        routes: <RouteBase>[
          GoRoute(
            path: AppRoutes.home,
            builder: (BuildContext context, GoRouterState state) =>
                const HomeScreen(),
            routes: <RouteBase>[
              GoRoute(
                path: 'checkout',
                builder: (BuildContext context, GoRouterState state) {
                  final Object? extra = state.extra;
                  if (extra is! OrderSummary) return const _MissingArgScreen();
                  return CheckoutPage(order: extra);
                },
                routes: <RouteBase>[
                  GoRoute(
                    path: 'card',
                    builder: (BuildContext context, GoRouterState state) {
                      final Object? extra = state.extra;
                      if (extra is! OrderSummary) {
                        return const _MissingArgScreen();
                      }
                      return CardFormScreen(order: extra);
                    },
                  ),
                ],
              ),
              GoRoute(
                path: 'payment/success',
                builder: (BuildContext context, GoRouterState state) {
                  final Object? extra = state.extra;
                  if (extra is! Receipt) return const _MissingArgScreen();
                  return PaymentSuccessScreen(receipt: extra);
                },
              ),
              GoRoute(
                path: 'plans',
                builder: (BuildContext context, GoRouterState state) =>
                    const PlansPage(),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'manage',
                    builder: (BuildContext context, GoRouterState state) =>
                        const ManageSubscriptionPage(),
                  ),
                ],
              ),
              GoRoute(
                path: 'payment-methods',
                builder: (BuildContext context, GoRouterState state) =>
                    const PaymentMethodsPage(),
              ),
              GoRoute(
                path: 'transactions',
                builder: (BuildContext context, GoRouterState state) =>
                    const TransactionsPage(),
                routes: <RouteBase>[
                  GoRoute(
                    path: ':id',
                    builder: (BuildContext context, GoRouterState state) {
                      final Object? extra = state.extra;
                      if (extra is! Transaction) return const _MissingArgScreen();
                      return TransactionDetailScreen(transaction: extra);
                    },
                  ),
                ],
              ),
            ],
          ),
        ],
        errorBuilder: (BuildContext context, GoRouterState state) => Scaffold(
          body: ErrorView(
            title: 'Page not found',
            message: 'We could not find ${state.uri.path}.',
            icon: Icons.explore_off_outlined,
            onRetry: () => context.go(AppRoutes.home),
          ),
        ),
      );
}

class _MissingArgScreen extends StatelessWidget {
  const _MissingArgScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: ErrorView(
          title: 'Nothing to show',
          message: 'This screen needs details that are no longer available.',
          icon: Icons.help_outline,
          onRetry: () => context.go(AppRoutes.home),
        ),
      );
}
