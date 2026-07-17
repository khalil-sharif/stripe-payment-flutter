import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/app_button.dart';
import '../bloc/payment_methods_bloc.dart';

/// Bottom sheet that collects a new card and hands it to the bloc.
class AddCardSheet extends StatefulWidget {
  const AddCardSheet({super.key});

  static Future<void> show(
    BuildContext context, {
    required PaymentMethodsBloc bloc,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      // The card form is tall and the keyboard covers it on small phones, so
      // the sheet must be free to size past the default half-screen cap.
      isScrollControlled: true,
      builder: (BuildContext sheetContext) => BlocProvider<
          PaymentMethodsBloc>.value(
        // The sheet lives on its own route, outside the subtree the screen's
        // BlocProvider covers, so the ancestor lookup would fail. Re-exposing
        // the same instance by value keeps one bloc and does not close it when
        // the sheet pops.
        value: bloc,
        child: const AddCardSheet(),
      ),
    );
  }

  @override
  State<AddCardSheet> createState() => _AddCardSheetState();
}

class _AddCardSheetState extends State<AddCardSheet> {
  final TextEditingController _nameController = TextEditingController();
  CardFieldInputDetails? _cardDetails;
  bool _setAsDefault = false;

  bool get _canSave => _cardDetails?.complete ?? false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    final String name = _nameController.text.trim();

    context.read<PaymentMethodsBloc>().add(
          AddMethod(
            billingDetails: name.isEmpty
                ? null
                : BillingDetails(name: name),
            setAsDefault: _setAsDefault,
          ),
        );

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Padding(
      // viewInsets tracks the keyboard height; without this the Save button
      // sits underneath it and cannot be tapped.
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text('Add a card', style: theme.textTheme.titleLarge),
              const SizedBox(height: 16),
              // CardFormField is a native Stripe view: the PAN, CVC and expiry
              // are typed into Stripe's own field and tokenized there, so raw
              // card data never enters our widget tree or our PCI scope.
              CardFormField(
                onCardChanged: (CardFieldInputDetails? details) {
                  setState(() => _cardDetails = details);
                },
                style: CardFormStyle(
                  borderColor: AppColors.border,
                  textColor: theme.textTheme.bodyLarge?.color,
                  placeholderColor: AppColors.textTertiary,
                  backgroundColor: theme.cardColor,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Cardholder name',
                  hintText: 'Name as printed on the card',
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _setAsDefault,
                onChanged: (bool value) =>
                    setState(() => _setAsDefault = value),
                title: const Text('Set as default'),
                subtitle: const Text('Use this card for future payments'),
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'Save card',
                onPressed: _canSave ? _save : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
