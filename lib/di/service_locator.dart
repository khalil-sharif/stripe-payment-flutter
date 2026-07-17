import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../core/constants/app_config.dart';
import '../core/network/api_client.dart';
import '../core/network/auth_interceptor.dart';
import '../features/history/bloc/transactions_bloc.dart';
import '../features/methods/bloc/payment_methods_bloc.dart';
import '../features/payment/bloc/payment_bloc.dart';
import '../features/subscription/bloc/subscription_bloc.dart';
import '../services/payment_api_service.dart';
import '../services/stripe_service.dart';

final GetIt sl = GetIt.instance;

/// Wires the object graph.
///
/// Services are singletons; BLoCs are factories, because a BLoC is closed when
/// its route is popped and a singleton would come back already-closed.
Future<void> setupServiceLocator({
  Future<String?> Function()? tokenProvider,
}) async {
  sl.registerLazySingleton<Dio>(
    () => ApiClient.createDio(
      baseUrl: AppConfig.apiBaseUrl,
      interceptors: <Interceptor>[
        AuthInterceptor(
          tokenProvider: tokenProvider ?? () async => null,
        ),
        IdempotencyInterceptor(),
      ],
    ),
  );

  sl.registerLazySingleton<ApiClient>(() => ApiClient(dio: sl<Dio>()));

  sl.registerLazySingleton<PaymentApiService>(
    () => PaymentApiService(client: sl<ApiClient>()),
  );

  sl.registerLazySingleton<StripeService>(() => StripeServiceImpl());

  sl.registerFactory<PaymentBloc>(
    () => PaymentBloc(
      stripeService: sl<StripeService>(),
      apiService: sl<PaymentApiService>(),
    ),
  );

  sl.registerFactory<SubscriptionBloc>(
    () => SubscriptionBloc(
      apiService: sl<PaymentApiService>(),
      stripeService: sl<StripeService>(),
    ),
  );

  sl.registerFactory<PaymentMethodsBloc>(
    () => PaymentMethodsBloc(
      apiService: sl<PaymentApiService>(),
      stripeService: sl<StripeService>(),
    ),
  );

  sl.registerFactory<TransactionsBloc>(
    () => TransactionsBloc(apiService: sl<PaymentApiService>()),
  );
}

/// Tears the graph down. Used by tests between cases.
Future<void> resetServiceLocator() => sl.reset();
