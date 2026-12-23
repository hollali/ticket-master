import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../services/booking_service.dart';
import '../../models/booking.dart';
import '../../models/ticket.dart';
import '../../core/theme.dart';
import '../../core/motion.dart';
import '../../core/skeleton.dart';

class MyTicketsScreen extends StatefulWidget {
  const MyTicketsScreen({super.key});
  @override
  State<MyTicketsScreen> createState() => _MyTicketsScreenState();
}

class _MyTicketsScreenState extends State<MyTicketsScreen> {
  final BookingService _service = BookingService();
  late Stream<List<Booking>> _bookings;

  @override
  void initState() {
    super.initState();
    _bookings = _service.myBookings();
  }

  void _reload() {
    setState(() => _bookings = _service.myBookings());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Tickets')),
      body: StreamBuilder<List<Booking>>(
        stream: _bookings,
        builder: (context, snap) {
          if (snap.hasError) {
            return _Message(
              icon: Icons.cloud_off,
              text: 'Could not load your bookings.\n${snap.error}',
              action: TextButton(onPressed: _reload, child: const Text('Retry')),
            );
          }
          if (snap.connectionState == ConnectionState.waiting) {
            return ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                _BookingSkeleton(),
                SizedBox(height: 12),
                _BookingSkeleton(),
              ],
            );
          }
          final bookings = snap.data ?? [];
          if (bookings.isEmpty) {
            return _Message(
              icon: Icons.confirmation_number_outlined,
              text: 'No bookings yet',
              action: TextButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Browse events')),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: bookings.length,
            itemBuilder: (context, i) => StaggeredEntrance(
              key: ValueKey(bookings[i].id),
              index: i,
              child: _TicketCard(booking: bookings[i], service: _service),
            ),
          );
        },
      ),
    );
  }
}

class _BookingSkeleton extends StatelessWidget {
  const _BookingSkeleton();

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: const [
            Row(
              children: [
                Skeleton(width: 44, height: 44, borderRadius: BorderRadius.all(Radius.circular(12))),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Skeleton(width: 150, height: 16),
                      SizedBox(height: 8),
                      Skeleton(width: 90, height: 12),
                    ],
                  ),
                ),
                Skeleton(width: 64, height: 22, borderRadius: BorderRadius.all(Radius.circular(20))),
              ],
            ),
            SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Skeleton(width: 100, height: 14),
                Skeleton(width: 90, height: 14),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const _Message({required this.icon, required this.text, this.action});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 64, color: Theme.of(context).colorScheme.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center),
          if (action != null) ...[const SizedBox(height: 8), action!],
        ],
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  final Booking booking;
  final BookingService service;
  const _TicketCard({required this.booking, required this.service});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.event, color: Theme.of(context).colorScheme.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        booking.eventTitle ?? 'Booking',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 16),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        booking.eventStart != null
                            ? _formatDateTime(booking.eventStart!)
                            : 'Booked ${_formatDate(booking.createdAt)}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _StatusChip(status: booking.status),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total: \$${booking.totalAmount.toStringAsFixed(2)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                _CodesButton(bookingId: booking.id, service: service),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime d) {
    final l = d.toLocal();
    return '${l.day}/${l.month}/${l.year}';
  }

  String _formatDateTime(DateTime d) {
    final l = d.toLocal();
    return '${l.day}/${l.month}/${l.year} ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }
}

class _CodesButton extends StatefulWidget {
  final String bookingId;
  final BookingService service;
  const _CodesButton({required this.bookingId, required this.service});

  @override
  State<_CodesButton> createState() => _CodesButtonState();
}

class _CodesButtonState extends State<_CodesButton> {
  bool _loading = false;

  Future<void> _open() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _loading = true);
    List<Ticket> tickets;
    try {
      tickets = await widget.service.bookingTickets(widget.bookingId);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not load ticket codes: $e')));
      if (mounted) setState(() => _loading = false);
      return;
    }
    if (!mounted) return;
    setState(() => _loading = false);
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Ticket Codes', style: Theme.of(sheetContext).textTheme.titleLarge),
            const SizedBox(height: 12),
            if (tickets.isEmpty)
              const Padding(padding: EdgeInsets.all(16), child: Text('No tickets for this booking yet.'))
            else
              ...tickets.map(
                (t) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.confirmation_number_outlined),
                  title: Text(t.code, style: const TextStyle(fontWeight: FontWeight.w600, letterSpacing: 1.2)),
                  subtitle: Text('${t.tierName ?? 'Ticket'} • ${t.status}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.copy_all_outlined),
                    tooltip: 'Copy code',
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: t.code));
                      tapHaptic();
                      messenger.showSnackBar(const SnackBar(content: Text('Ticket code copied')));
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: _loading ? null : _open,
      icon: _loading
          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.qr_code),
      label: Text(_loading ? 'Loading…' : 'View codes'),
    );
  }
}

class _StatusChip extends StatelessWidget {
  final String status;
  const _StatusChip({required this.status});

  @override
  Widget build(BuildContext context) {
    final s = status.toLowerCase();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = AppColors.of(context);
    final Color color = switch (s) {
      'confirmed' || 'valid' => colors.success,
      'cancelled' || 'refunded' || 'invalid' => Theme.of(context).colorScheme.error,
      _ => colors.warning,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(status, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }
}
