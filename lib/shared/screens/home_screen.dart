import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../models/payment_models.dart';

/// Entry point of the demo shell. A real app would build [OrderSummary] from
/// its own cart; here a sample order stands in so every payment flow is
/// reachable without a backend catalogue.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const OrderSummary _sampleOrder = OrderSummary(
    currency: 'usd',
    taxAmount: 420,
    shippingAmount: 599,
    items: <CartItem>[
      CartItem(
        id: 'prod_headphones',
        name: 'Wireless Headphones',
        unitAmount: 24999,
        currency: 'usd',
      ),
      CartItem(
        id: 'prod_cable',
        name: 'USB-C Cable (2m)',
        unitAmount: 1299,
        currency: 'usd',
        quantity: 2,
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Stripe Payments')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('Sample order', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Text(
                    '${_sampleOrder.items.length} items · '
                    '${_sampleOrder.formattedTotal}',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () => context.go(
                      AppRoutes.checkout,
                      extra: _sampleOrder,
                    ),
                    icon: const Icon(Icons.shopping_bag_outlined),
                    label: const Text('Checkout with Payment Sheet'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => context.go(
                      AppRoutes.cardForm,
                      extra: _sampleOrder,
                    ),
                    icon: const Icon(Icons.credit_card),
                    label: const Text('Checkout with card form'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          _NavTile(
            icon: Icons.workspace_premium_outlined,
            title: 'Subscription plans',
            subtitle: 'Subscribe, change plan, or cancel',
            route: AppRoutes.plans,
          ),
          _NavTile(
            icon: Icons.credit_card,
            title: 'Payment methods',
            subtitle: 'Saved cards and wallets',
            route: AppRoutes.paymentMethods,
          ),
          _NavTile(
            icon: Icons.receipt_long_outlined,
            title: 'Transaction history',
            subtitle: 'Past payments and receipts',
            route: AppRoutes.transactions,
          ),
        ],
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.route,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String route;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.symmetric(vertical: 4),
        child: ListTile(
          leading: Icon(icon),
          title: Text(title),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.go(route),
        ),
      );
}
