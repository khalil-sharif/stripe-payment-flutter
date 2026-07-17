import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../di/service_locator.dart';
import '../../../services/stripe_service.dart';
import '../../../shared/theme/app_colors.dart';

/// Informational card telling the customer whether the wallet on this device
/// is ready to use at checkout.
class PlatformPayAvailability extends StatefulWidget {
  const PlatformPayAvailability({super.key});

  @override
  State<PlatformPayAvailability> createState() =>
      _PlatformPayAvailabilityState();
}

class _PlatformPayAvailabilityState extends State<PlatformPayAvailability> {
  bool _isProbing = true;
  bool _applePay = false;
  bool _googlePay = false;

  bool get _isApplePlatform =>
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;

  bool get _isGooglePlatform => defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    _probe();
  }

  Future<void> _probe() async {
    final StripeService service = sl<StripeService>();
    final bool applePay = await service.isApplePaySupported();
    final bool googlePay = await service.isGooglePaySupported();

    // The user can pop this route while the platform channel round trip is
    // still in flight; calling setState on a disposed State throws.
    if (!mounted) return;

    setState(() {
      _applePay = applePay;
      _googlePay = googlePay;
      _isProbing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    // Only one wallet exists per platform — showing "Google Pay: not set up"
    // on an iPhone would just be noise.
    if (!_isApplePlatform && !_isGooglePlatform) {
      return const SizedBox.shrink();
    }

    final ThemeData theme = Theme.of(context);
    final bool isAvailable = _isApplePlatform ? _applePay : _googlePay;
    final String walletName = _isApplePlatform ? 'Apple Pay' : 'Google Pay';

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text('Wallets', style: theme.textTheme.titleSmall),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                if (_isProbing)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Icon(
                    isAvailable ? Icons.check_circle : Icons.remove_circle_outline,
                    size: 20,
                    color: isAvailable
                        ? AppColors.success
                        : AppColors.textTertiary,
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(walletName, style: theme.textTheme.bodyLarge),
                      const SizedBox(height: 2),
                      Text(
                        _isProbing
                            ? 'Checking this device…'
                            : isAvailable
                                ? 'Ready to use at checkout'
                                : 'Not set up on this device',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
