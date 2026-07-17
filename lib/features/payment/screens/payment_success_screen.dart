import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../shared/models/payment_models.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_snackbar.dart';

class PaymentSuccessScreen extends StatefulWidget {
  const PaymentSuccessScreen({super.key, required this.receipt});

  final Receipt receipt;

  @override
  State<PaymentSuccessScreen> createState() => _PaymentSuccessScreenState();
}

class _PaymentSuccessScreenState extends State<PaymentSuccessScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  late final Animation<double> _badgeScale = CurvedAnimation(
    parent: _controller,
    curve: Curves.elasticOut,
  );

  late final Animation<double> _checkProgress = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0.35, 1, curve: Curves.easeOutCubic),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Receipt receipt = widget.receipt;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: <Widget>[
              const Spacer(),
              ScaleTransition(
                scale: _badgeScale,
                child: Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    color: AppColors.success.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: SizedBox(
                      width: 52,
                      height: 52,
                      child: AnimatedBuilder(
                        animation: _checkProgress,
                        builder: (BuildContext context, Widget? child) {
                          return CustomPaint(
                            painter: _CheckmarkPainter(
                              progress: _checkProgress.value,
                              color: AppColors.success,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text('Payment successful', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(
                receipt.formattedAmount,
                style: theme.textTheme.displayLarge?.copyWith(fontSize: 34),
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Column(
                    children: <Widget>[
                      if (receipt.orderNumber != null)
                        _DetailRow(
                          label: 'Order',
                          value: receipt.orderNumber!,
                          onLongPress: () => _copy(receipt.orderNumber!),
                        ),
                      _DetailRow(
                        label: 'Payment method',
                        value: receipt.paymentMethodLabel,
                      ),
                      _DetailRow(
                        label: 'Date',
                        value: DateFormat.yMMMd()
                            .add_jm()
                            .format(receipt.createdAt),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              if (receipt.receiptUrl != null) ...<Widget>[
                AppButton(
                  label: 'View Receipt',
                  isPrimary: false,
                  icon: Icons.receipt_long_outlined,
                  onPressed: () => _openReceipt(receipt.receiptUrl!),
                ),
                const SizedBox(height: 12),
              ],
              AppButton(label: 'Done', onPressed: () => context.go('/')),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _copy(String value) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    AppSnackbar.showInfo(context, 'Order number copied');
  }

  /// The hosted receipt is a Stripe URL. No url_launcher in this project's
  /// dependencies, so hand it to the clipboard rather than pretend to open it.
  Future<void> _openReceipt(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    AppSnackbar.showInfo(context, 'Receipt link copied to clipboard');
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.onLongPress,
  });

  final String label;
  final String value;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return InkWell(
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.right,
                style: theme.textTheme.titleSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Draws the checkmark stroke by stroke as [progress] runs 0 -> 1.
class _CheckmarkPainter extends CustomPainter {
  const _CheckmarkPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final Offset start = Offset(size.width * 0.16, size.height * 0.52);
    final Offset elbow = Offset(size.width * 0.42, size.height * 0.76);
    final Offset end = Offset(size.width * 0.84, size.height * 0.28);

    final double firstLegLength = (elbow - start).distance;
    final double secondLegLength = (end - elbow).distance;
    final double totalLength = firstLegLength + secondLegLength;
    final double drawn = totalLength * progress;

    final Path path = Path()..moveTo(start.dx, start.dy);
    if (drawn <= firstLegLength) {
      final Offset point = Offset.lerp(start, elbow, drawn / firstLegLength)!;
      path.lineTo(point.dx, point.dy);
    } else {
      path.lineTo(elbow.dx, elbow.dy);
      final double t = (drawn - firstLegLength) / secondLegLength;
      final Offset point = Offset.lerp(elbow, end, t)!;
      path.lineTo(point.dx, point.dy);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckmarkPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
