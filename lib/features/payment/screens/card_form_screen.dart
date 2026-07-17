import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/models/payment_models.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/loading_overlay.dart';
import '../bloc/payment_bloc.dart';

/// Custom card checkout — the alternative to the prebuilt Payment Sheet.
///
/// The card number, expiry and CVC live inside [CardFormField], which is a
/// native Stripe view. Those values never enter our widget tree or our Dart
/// heap: the SDK tokenizes them in process and hands back only a PaymentMethod
/// id. That boundary is what keeps this app out of PCI scope, so nothing here
/// should ever try to read or mirror the raw digits.
class CardFormScreen extends StatefulWidget {
  const CardFormScreen({super.key, required this.order});

  final OrderSummary order;

  @override
  State<CardFormScreen> createState() => _CardFormScreenState();
}

class _CardFormScreenState extends State<CardFormScreen> {
  final TextEditingController _nameController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  CardFieldInputDetails? _card;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  bool get _isCardComplete => _card?.complete ?? false;

  void _submit(BuildContext context) {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    context.read<PaymentBloc>().add(
          ProcessCardPayment(
            billingDetails: BillingDetails(name: _nameController.text.trim()),
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Card details')),
      body: BlocConsumer<PaymentBloc, PaymentState>(
        listener: (BuildContext context, PaymentState state) {
          if (state is PaymentSuccess) {
            context.go('/payment/success', extra: state.receipt);
          } else if (state is PaymentFailed) {
            AppSnackbar.showFailure(context, state.failure);
          } else if (state is PaymentCanceled) {
            AppSnackbar.showInfo(context, 'Payment canceled');
          }
        },
        builder: (BuildContext context, PaymentState state) {
          final OrderSummary order = state.order ?? widget.order;
          final bool isProcessing = state is PaymentProcessing;
          final bool canSubmit = state is PaymentSheetReady && _isCardComplete;

          return LoadingOverlay(
            isLoading: isProcessing,
            message: 'Confirming your payment…',
            child: SafeArea(
              child: Form(
                key: _formKey,
                child: Column(
                  children: <Widget>[
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: <Widget>[
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            autofillHints: const <String>[AutofillHints.creditCardName],
                            decoration: const InputDecoration(
                              labelText: 'Cardholder name',
                              hintText: 'Name on card',
                            ),
                            validator: (String? value) =>
                                (value == null || value.trim().isEmpty)
                                    ? 'Enter the name printed on your card'
                                    : null,
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            height: 220,
                            child: CardFormField(
                              onCardChanged: (CardFieldInputDetails? details) {
                                setState(() => _card = details);
                              },
                              style: CardFormStyle(
                                backgroundColor: theme.cardColor,
                                textColor: theme.textTheme.bodyMedium?.color,
                                placeholderColor: AppColors.textTertiary,
                                borderColor: theme.dividerColor,
                                borderRadius: 12,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: <Widget>[
                              const Icon(
                                Icons.lock_outline_rounded,
                                size: 14,
                                color: AppColors.textTertiary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Your card details are sent directly to Stripe '
                                  'and never touch our servers.',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                      child: AppButton(
                        label: 'Pay ${order.formattedTotal}',
                        isLoading: isProcessing,
                        onPressed: canSubmit ? () => _submit(context) : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
