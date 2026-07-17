import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_stripe/flutter_stripe.dart';

import '../../../di/service_locator.dart';
import '../../../services/stripe_service.dart';

/// Renders the native Apple Pay or Google Pay button, but only on a device
/// that actually supports it — an unsupported button that does nothing is
/// worse than no button.
class PlatformPayButtons extends StatefulWidget {
  const PlatformPayButtons({
    super.key,
    required this.onPressed,
    this.enabled = true,
  });

  final VoidCallback onPressed;
  final bool enabled;

  @override
  State<PlatformPayButtons> createState() => _PlatformPayButtonsState();
}

class _PlatformPayButtonsState extends State<PlatformPayButtons> {
  bool _supported = false;

  @override
  void initState() {
    super.initState();
    _checkSupport();
  }

  Future<void> _checkSupport() async {
    final StripeService stripe = sl<StripeService>();
    final bool supported = defaultTargetPlatform == TargetPlatform.android
        ? await stripe.isGooglePaySupported()
        : await stripe.isApplePaySupported();

    // The support probe is a platform channel round trip; the user can leave
    // checkout before it returns, and setState on a disposed State throws.
    if (!mounted) return;
    setState(() => _supported = supported);
  }

  @override
  Widget build(BuildContext context) {
    if (!_supported) return const SizedBox.shrink();

    final bool isAndroid = defaultTargetPlatform == TargetPlatform.android;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // PlatformPayButton is a native view with a non-nullable onPressed, so
        // it has no disabled state of its own — gate taps from the outside.
        Opacity(
          opacity: widget.enabled ? 1 : 0.4,
          child: AbsorbPointer(
            absorbing: !widget.enabled,
            child: SizedBox(
              height: 52,
              child: PlatformPayButton(
                type: PlatformButtonType.pay,
                appearance: isAndroid
                    ? PlatformButtonStyle.black
                    : PlatformButtonStyle.automatic,
                borderRadius: 12,
                onPressed: widget.onPressed,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text('or', style: Theme.of(context).textTheme.bodySmall),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
