import 'package:flutter/material.dart';
import '../../services/booking_service.dart';
import '../../core/theme.dart';
import '../../core/format.dart';
import '../../core/motion.dart';
import '../tickets/my_tickets_screen.dart';

class CheckoutScreen extends StatefulWidget {
  final String eventId;
  final List<Map<String, dynamic>> items;
  const CheckoutScreen({super.key, required this.eventId, required this.items});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final BookingService _service = BookingService();
  bool loading = false;
  String? error;

  int get _totalQty =>
      widget.items.fold(0, (a, b) => a + ((b['quantity'] as num?)?.toInt() ?? 0));

  double get _total => widget.items.fold(
        0,
        (a, b) =>
            a +
            ((b['price'] as num?)?.toDouble() ?? 0) *
                ((b['quantity'] as num?)?.toInt() ?? 0),
      );

  Future<void> _confirm() async {
    FocusScope.of(context).unfocus();
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final id = await _service.createBooking(widget.eventId, widget.items);
      if (!mounted) return;
      successHaptic();
      await _showSuccess(id);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const MyTicketsScreen()),
        (r) => r.isFirst,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _showSuccess(String bookingId) {
    final shortId = bookingId.length > 8 ? bookingId.substring(0, 8) : bookingId;
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 550),
              curve: Curves.elasticOut,
              builder: (_, value, child) => Transform.scale(scale: value, child: child),
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(color: AppColors.of(ctx).success.withValues(alpha: 0.14), shape: BoxShape.circle),
                child: Icon(Icons.check_rounded, size: 52, color: AppColors.of(ctx).success),
              ),
            ),
            const SizedBox(height: 16),
            Text('You\'re in!', style: Theme.of(ctx).textTheme.headlineMedium?.copyWith(fontSize: 20)),
            const SizedBox(height: 6),
            Text(
              'Booking #$shortId confirmed.\nYour ticket codes are ready.',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodyMedium,
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('View my tickets'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          Icon(Icons.shopping_bag_outlined, size: 48, color: Theme.of(context).colorScheme.primary),
                          const SizedBox(height: 12),
                          Text('Confirm your booking', style: Theme.of(context).textTheme.titleLarge),
                          const SizedBox(height: 8),
                          Text('$_totalQty ticket(s) selected', style: Theme.of(context).textTheme.bodyMedium),
                          const SizedBox(height: 8),
                          AnimatedSwitcher(
                            duration: motionDuration(context, const Duration(milliseconds: 200)),
                            child: Text(
                              formatMoney(_total),
                              key: ValueKey(_total),
                              style: Theme.of(context).textTheme.headlineMedium?.copyWith(color: Theme.of(context).colorScheme.primary),
                            ),
                          ),
                          const Divider(height: 24),
                          ...widget.items.map(
                            (i) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(child: Text('${i['name'] ?? 'Ticket'} × ${i['quantity']}')),
                                  Text(
                                    formatMoney(((i['price'] as num?)?.toDouble() ?? 0) * ((i['quantity'] as num?)?.toInt() ?? 0)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  AnimatedSize(
                    duration: motionDuration(context, const Duration(milliseconds: 200)),
                    child: error == null
                        ? const SizedBox.shrink()
                        : Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.error_outline, color: Theme.of(context).colorScheme.onErrorContainer),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    error!,
                                    style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: ElevatedButton(
                onPressed: loading ? null : _confirm,
                child: loading
                    ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Confirm & Pay'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
