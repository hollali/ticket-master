import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../services/booking_service.dart';
import '../../services/ticket_cache.dart';
import '../../models/booking.dart';
import '../../models/ticket.dart';
import '../../core/theme.dart';
import '../../core/format.dart';
import '../../core/motion.dart';
import '../../core/share.dart';
import '../../core/skeleton.dart';

class MyTicketsScreen extends StatefulWidget {
  const MyTicketsScreen({super.key});
  @override
  State<MyTicketsScreen> createState() => _MyTicketsScreenState();
}

class _MyTicketsScreenState extends State<MyTicketsScreen> {
  final BookingService _service = BookingService();
  final TicketCache _cache = TicketCache();
  StreamSubscription<List<Booking>>? _sub;
  List<Booking>? _bookings;
  Object? _error;
  bool _offline = false;

  String? get _uid => Supabase.instance.client.auth.currentUser?.id;

  @override
  void initState() {
    super.initState();
    _listen(initial: true);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _listen({bool initial = false}) {
    _sub?.cancel();
    if (!initial) {
      setState(() {
        _error = null;
        _offline = false;
      });
    }
    final uid = _uid;
    _sub = _service.myBookings().listen(
      (list) {
        if (!mounted) return;
        setState(() {
          _bookings = list;
          _error = null;
          _offline = false;
        });
        if (uid != null) _cache.saveBookings(uid, list);
      },
      onError: (Object e) async {
        final cached = uid == null ? <Booking>[] : await _cache.loadBookings(uid);
        if (!mounted) return;
        setState(() {
          _error = e;
          _offline = true;
          _bookings = cached;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Tickets')),
      body: _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final bookings = _bookings;

    if (bookings == null) {
      if (_error != null) {
        return _Message(
          icon: Icons.cloud_off,
          text: 'Could not load your bookings.\n$_error',
          action: TextButton(onPressed: _listen, child: const Text('Retry')),
        );
      }
      return ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _BookingSkeleton(),
          SizedBox(height: 12),
          _BookingSkeleton(),
        ],
      );
    }

    if (bookings.isEmpty) {
      return _error != null
          ? _Message(
              icon: Icons.cloud_off,
              text: 'Could not load your bookings.\n$_error',
              action: TextButton(onPressed: _listen, child: const Text('Retry')),
            )
          : _Message(
              icon: Icons.confirmation_number_outlined,
              text: 'No bookings yet',
              action: TextButton(onPressed: () => Navigator.of(context).maybePop(), child: const Text('Browse events')),
            );
    }

    return Column(
      children: [
        if (_offline) _OfflineBanner(onRetry: _listen),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: bookings.length,
            itemBuilder: (context, i) => StaggeredEntrance(
              key: ValueKey(bookings[i].id),
              index: i,
              child: _TicketCard(booking: bookings[i], service: _service, cache: _cache),
            ),
          ),
        ),
      ],
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  final VoidCallback onRetry;
  const _OfflineBanner({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: scheme.secondaryContainer,
      padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
      child: Row(
        children: [
          Icon(Icons.cloud_off, size: 16, color: scheme.onSecondaryContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Offline – showing saved tickets',
              style: TextStyle(color: scheme.onSecondaryContainer),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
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
  final TicketCache cache;
  const _TicketCard({required this.booking, required this.service, required this.cache});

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
                Text('Total: ${formatMoney(booking.totalAmount)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                _CodesButton(bookingId: booking.id, service: service, cache: cache),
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
  final TicketCache cache;
  const _CodesButton({required this.bookingId, required this.service, required this.cache});

  @override
  State<_CodesButton> createState() => _CodesButtonState();
}

class _CodesButtonState extends State<_CodesButton> {
  bool _loading = false;

  Future<void> _open() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _loading = true);
    List<Ticket> tickets;
    var fromCache = false;
    try {
      tickets = await widget.service.bookingTickets(widget.bookingId);
      await widget.cache.saveTickets(widget.bookingId, tickets);
    } catch (e) {
      tickets = await widget.cache.loadTickets(widget.bookingId);
      if (tickets.isEmpty) {
        messenger.showSnackBar(SnackBar(content: Text('Could not load ticket codes: $e')));
        if (mounted) setState(() => _loading = false);
        return;
      }
      fromCache = true;
    }
    if (!mounted) return;
    setState(() => _loading = false);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) => SizedBox(
        height: MediaQuery.sizeOf(sheetContext).height * 0.8,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
              child: Text('Your tickets', style: Theme.of(sheetContext).textTheme.titleLarge),
            ),
            if (fromCache)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text(
                  'Offline – showing saved codes',
                  style: TextStyle(color: Theme.of(sheetContext).colorScheme.onSurfaceVariant),
                ),
              ),
            Expanded(
              child: tickets.isEmpty
                  ? const Center(child: Text('No tickets for this booking yet.'))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                      itemCount: tickets.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 16),
                      itemBuilder: (_, i) => _TicketCode(
                        ticket: tickets[i],
                        onCopy: () {
                          Clipboard.setData(ClipboardData(text: tickets[i].code));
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

class _TicketCode extends StatelessWidget {
  final Ticket ticket;
  final VoidCallback onCopy;
  const _TicketCode({required this.ticket, required this.onCopy});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Keep the QR dark-on-white in both themes so scanners can read it.
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: QrImageView(
                data: ticket.code,
                version: QrVersions.auto,
                size: 180,
                backgroundColor: Colors.white,
                eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.square, color: Colors.black),
                dataModuleStyle: const QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.square,
                  color: Colors.black,
                ),
                semanticsLabel: 'QR code for ticket ${ticket.code}',
              ),
            ),
            const SizedBox(height: 12),
            Text(ticket.code, style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 2, fontSize: 16)),
            const SizedBox(height: 4),
            Text(ticket.tierName ?? 'Ticket', style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _StatusChip(status: ticket.status),
                IconButton(
                  icon: const Icon(Icons.share_outlined),
                  tooltip: 'Share ticket',
                  onPressed: () => shareText(
                    context,
                    'My Ticket Master ticket for ${ticket.tierName ?? 'an event'}: ${ticket.code}',
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy_all_outlined),
                  tooltip: 'Copy code',
                  onPressed: onCopy,
                ),
              ],
            ),
          ],
        ),
      ),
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
