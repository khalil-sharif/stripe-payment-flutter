import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../di/service_locator.dart';
import '../../../shared/models/payment_models.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/loading_overlay.dart';
import '../bloc/payment_bloc.dart';
import '../widgets/order_summary_card.dart';
import '../widgets/payment_method_selector.dart';
import '../widgets/platform_pay_buttons.dart';
import '../widgets/promo_code_field.dart';

/// Route-level entry point: owns the [PaymentBloc] and kicks off intent
/// creation for [order].
class CheckoutPage extends StatelessWidget {
  const CheckoutPage({super.key, required this.order});

  final OrderSummary order;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<PaymentBloc>(
      create: (_) =>
          sl<PaymentBloc>()..add(InitializePayment(order: order)),
      child: CheckoutScreen(order: order),
    );
  }
}

/// Expects an ancestor `BlocProvider<PaymentBloc>` — see [CheckoutPage].
class CheckoutScreen extends StatelessWidget {
  const CheckoutScreen({super.key, required this.order});

  final OrderSummary order;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: BlocConsumer<PaymentBloc, PaymentState>(
        listener: (BuildContext context, PaymentState state) {
          if (state is PaymentSuccess) {
            context.go('/payment/success', extra: state.receipt);
          } else if (state is PaymentFailed) {
            AppSnackbar.showFailure(
              context,
              state.failure,
              onRetry: () =>
                  context.read<PaymentBloc>().add(const RetryPayment()),
            );
          } else if (state is PaymentCanceled) {
            AppSnackbar.showInfo(context, 'Payment canceled');
          }
        },
        builder: (BuildContext context, PaymentState state) {
          // Fall back to the route's order so totals render before the first
          // intent resolves.
          final OrderSummary current = state.order ?? order;
          final bool isProcessing = state is PaymentProcessing;
          final bool isBusy = isProcessing || state is PaymentLoading;
          final bool canPay = state is PaymentSheetReady;

          return LoadingOverlay(
            isLoading: isProcessing,
            message: 'Confirming your payment…',
            child: SafeArea(
              child: Column(
                children: <Widget>[
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: <Widget>[
                        OrderSummaryCard(order: current),
                        const SizedBox(height: 12),
                        PromoCodeField(
                          coupon: current.coupon,
                          isLoading: isBusy,
                          onApply: (String code) => context
                              .read<PaymentBloc>()
                              .add(ApplyPromoCode(code: code)),
                          onRemove: () => context
                              .read<PaymentBloc>()
                              .add(const RemovePromoCode()),
                        ),
                        const SizedBox(height: 16),
                        PaymentMethodSelector(
                          selectedLabel: 'Card, Apple Pay, Google Pay',
                          onTap: canPay
                              ? () => context
                                  .read<PaymentBloc>()
                                  .add(const PresentPaymentSheet())
                              : () {},
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        PlatformPayButtons(
                          enabled: canPay,
                          onPressed: () => context
                              .read<PaymentBloc>()
                              .add(const ProcessPlatformPay()),
                        ),
                        AppButton(
                          label: 'Pay ${current.formattedTotal}',
                          isLoading: isBusy,
                          onPressed: canPay
                              ? () => context
                                  .read<PaymentBloc>()
                                  .add(const PresentPaymentSheet())
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
