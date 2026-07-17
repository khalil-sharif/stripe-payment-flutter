import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../di/service_locator.dart';
import '../../../shared/models/transaction_models.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/error_view.dart';
import '../../../shared/widgets/loading_overlay.dart';
import '../bloc/payment_methods_bloc.dart';
import '../widgets/add_card_sheet.dart';
import '../widgets/platform_pay_availability.dart';
import '../widgets/saved_card_tile.dart';

/// Route-level entry point: owns the bloc and kicks off the first load.
class PaymentMethodsPage extends StatelessWidget {
  const PaymentMethodsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<PaymentMethodsBloc>(
      create: (_) => sl<PaymentMethodsBloc>()..add(const LoadMethods()),
      child: const PaymentMethodsScreen(),
    );
  }
}

/// Expects an ancestor `BlocProvider<PaymentMethodsBloc>` — see
/// [PaymentMethodsPage].
class PaymentMethodsScreen extends StatelessWidget {
  const PaymentMethodsScreen({super.key});

  void _openAddCard(BuildContext context) {
    AddCardSheet.show(context, bloc: context.read<PaymentMethodsBloc>());
  }

  Future<void> _refresh(BuildContext context) async {
    context.read<PaymentMethodsBloc>().add(const LoadMethods());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payment methods')),
      body: BlocConsumer<PaymentMethodsBloc, PaymentMethodsState>(
        listenWhen: (PaymentMethodsState previous, PaymentMethodsState current) =>
            current is PaymentMethodsError,
        listener: (BuildContext context, PaymentMethodsState state) {
          if (state is PaymentMethodsError) {
            AppSnackbar.showFailure(
              context,
              state.failure,
              onRetry: () =>
                  context.read<PaymentMethodsBloc>().add(const LoadMethods()),
            );
          }
        },
        builder: (BuildContext context, PaymentMethodsState state) {
          if (state is PaymentMethodsInitial ||
              state is PaymentMethodsLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          final PaymentMethodsLoaded? loaded = state is PaymentMethodsLoaded
              ? state
              : (state as PaymentMethodsError).previous;

          if (loaded == null) {
            final PaymentMethodsError error = state as PaymentMethodsError;
            return ErrorView(
              message: error.failure.message,
              title: 'Could not load your cards',
              onRetry: () =>
                  context.read<PaymentMethodsBloc>().add(const LoadMethods()),
            );
          }

          return LoadingOverlay(
            isLoading: loaded.isMutating,
            message: 'Updating your cards…',
            child: RefreshIndicator(
              onRefresh: () => _refresh(context),
              child: loaded.methods.isEmpty
                  ? _EmptyState(onAdd: () => _openAddCard(context))
                  : _CardList(methods: loaded.methods),
            ),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: AppButton(
            label: 'Add payment method',
            icon: Icons.add,
            onPressed: () => _openAddCard(context),
          ),
        ),
      ),
    );
  }
}

class _CardList extends StatelessWidget {
  const _CardList({required this.methods});

  final List<SavedPaymentMethod> methods;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: methods.length + 1,
      itemBuilder: (BuildContext context, int index) {
        if (index == 0) return const PlatformPayAvailability();

        final SavedPaymentMethod method = methods[index - 1];
        return SavedCardTile(
          method: method,
          onSetDefault: () => context
              .read<PaymentMethodsBloc>()
              .add(SetDefaultMethod(paymentMethodId: method.id)),
          onRemove: () => context
              .read<PaymentMethodsBloc>()
              .add(RemoveMethod(paymentMethodId: method.id)),
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    // A ListView keeps the RefreshIndicator draggable even with nothing to
    // scroll.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: <Widget>[
        SizedBox(
          height: MediaQuery.of(context).size.height * 0.6,
          child: EmptyView(
            icon: Icons.credit_card_off,
            title: 'No saved cards',
            subtitle: 'Add a card to check out faster next time.',
            action: SizedBox(
              width: 220,
              child: AppButton(
                label: 'Add payment method',
                icon: Icons.add,
                onPressed: onAdd,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
