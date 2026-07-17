import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'core/constants/app_constants.dart';
import 'core/router/app_router.dart';
import 'di/service_locator.dart';
import 'services/stripe_service.dart';
import 'shared/theme/app_theme.dart';
import 'shared/widgets/error_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await setupServiceLocator();

  // Stripe must be configured before any screen can present a payment sheet.
  // A failure here is a build/config problem (missing publishable key), so we
  // surface it as a dedicated screen rather than letting the first checkout
  // fail with an opaque SDK error.
  Object? initError;
  try {
    await sl<StripeService>().initialize();
  } catch (e) {
    initError = e;
  }

  runApp(
    initError == null
        ? const StripePaymentApp()
        : ConfigErrorApp(error: initError),
  );
}

class StripePaymentApp extends StatefulWidget {
  const StripePaymentApp({super.key});

  @override
  State<StripePaymentApp> createState() => _StripePaymentAppState();
}

class _StripePaymentAppState extends State<StripePaymentApp> {
  // Built once: rebuilding a GoRouter on every hot reload resets the stack.
  final GoRouter _router = AppRouter.create();

  @override
  Widget build(BuildContext context) => MaterialApp.router(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.system,
        routerConfig: _router,
      );
}

/// Shown when Stripe could not be initialised at all.
class ConfigErrorApp extends StatelessWidget {
  const ConfigErrorApp({super.key, required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        home: Scaffold(
          body: ErrorView(
            title: 'Configuration error',
            message: '$error',
            icon: Icons.settings_outlined,
          ),
        ),
      );
}
