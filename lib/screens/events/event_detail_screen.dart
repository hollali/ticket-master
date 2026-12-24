import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../services/event_service.dart';
import '../../models/event.dart';
import '../../models/ticket_tier.dart';
import '../../core/theme.dart';
import '../../core/format.dart';
import '../../core/share.dart';
import '../../core/motion.dart';
import '../../core/skeleton.dart';
import '../booking/checkout_screen.dart';

class EventDetailScreen extends StatefulWidget {
  final String eventId;
  const EventDetailScreen({super.key, required this.eventId});
  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  final EventService _service = EventService();
  Event? event;
  bool _loading = true;
  String? _error;
  final Map<String, int> _qty = {};
  List<TicketTier> _tiers = [];
  StreamSubscription<List<TicketTier>>? _tiersSub;

  @override
  void initState() {
    super.initState();
    _loadEvent(initial: true);
    _tiersSub = _service.tiers(widget.eventId).listen(
      (tiers) {
        if (mounted) setState(() => _tiers = tiers);
      },
      onError: (Object e) {
        if (mounted) setState(() => _error = e.toString());
      },
    );
  }

  Future<void> _loadEvent({bool initial = false}) async {
    if (!initial) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final e = await _service.event(widget.eventId);
      if (!mounted) return;
      setState(() {
        event = e;
        _loading = false;
        if (e == null) _error = 'This event could not be found.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _tiersSub?.cancel();
    super.dispose();
  }

  double get _total {
    double t = 0;
    for (final tier in _tiers) {
      t += tier.price * (_qty[tier.id] ?? 0);
    }
    return t;
  }

  int get _totalQty => _qty.values.fold(0, (a, b) => a + b);

  void _add(TicketTier tier) {
    tapHaptic();
    setState(() => _qty[tier.id] = (_qty[tier.id] ?? 0) + 1);
  }

  void _remove(TicketTier tier) {
    tapHaptic();
    setState(() {
      final q = _qty[tier.id] ?? 0;
      if (q > 0) _qty[tier.id] = q - 1;
    });
  }

  void _checkout() {
    final byId = {for (final t in _tiers) t.id: t};
    final items = _qty.entries
        .where((e) => e.value > 0)
        .map((e) => {
              'tierId': e.key,
              'quantity': e.value,
              'price': byId[e.key]?.price ?? 0,
              'name': byId[e.key]?.name ?? '',
            })
        .toList();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CheckoutScreen(eventId: widget.eventId, items: items)),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const _DetailSkeleton();

    if (event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Event')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.event_busy, size: 56),
                const SizedBox(height: 12),
                Text(_error ?? 'Event not found', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                TextButton(onPressed: _loadEvent, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      );
    }

    final e = event!;
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 260,
            pinned: true,
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                icon: const Icon(Icons.share_outlined),
                tooltip: 'Share event',
                onPressed: () => shareText(context, _shareText(e)),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              expandedTitleScale: 1.3,
              title: Text(
                e.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 15),
              ),
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(
                    tag: 'event-image-${e.id}',
                    child: e.imageUrl != null
                        ? CachedNetworkImage(
                            imageUrl: e.imageUrl!,
                            fit: BoxFit.cover,
                            placeholder: (_, _) => _placeholder(),
                            errorWidget: (_, _, _) => _placeholder(),
                          )
                        : _placeholder(),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.black45, Colors.transparent, Colors.transparent, Colors.black54],
                        stops: [0, 0.25, 0.6, 1],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(e.title, style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 8),
                  _InfoRow(
                    icon: Icons.location_on_outlined,
                    text: [e.venueName, e.venueCity].where((s) => s != null && s.isNotEmpty).join(', '),
                  ),
                  _InfoRow(icon: Icons.calendar_today_outlined, text: _formatDate(e.startTime)),
                  if (e.description != null && e.description!.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(e.description!, style: Theme.of(context).textTheme.bodyMedium),
                  ],
                  const SizedBox(height: 20),
                  Text('Select Tickets', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  if (_tiers.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text('No tickets available'),
                    )
                  else
                    ...List.generate(_tiers.length, (i) {
                      final t = _tiers[i];
                      return StaggeredEntrance(
                        key: ValueKey(t.id),
                        index: i,
                        child: _TierCard(
                          tier: t,
                          qty: _qty[t.id] ?? 0,
                          onAdd: () => _add(t),
                          onRemove: () => _remove(t),
                        ),
                      );
                    }),
                  const SizedBox(height: 96),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _CheckoutBar(
        totalQty: _totalQty,
        total: _total,
        onPressed: _totalQty == 0 ? null : _checkout,
      ),
    );
  }

  Widget _placeholder() {
    final colors = AppColors.of(context);
    return Container(
      color: colors.imagePlaceholder,
      child: Center(child: Icon(Icons.event, size: 64, color: colors.onImagePlaceholder)),
    );
  }

  String _formatDate(DateTime d) {
    final l = d.toLocal();
    return '${l.day}/${l.month}/${l.year}  ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  String _shareText(Event e) {
    final where = [e.venueName, e.venueCity].where((s) => s != null && s.isNotEmpty).join(', ');
    return [
      '🎟️ ${e.title}',
      if (where.isNotEmpty) '📍 $where',
      '🗓️ ${_formatDate(e.startTime)}',
      '',
      'Get tickets on Ticket Master!',
    ].join('\n');
  }
}

class _DetailSkeleton extends StatelessWidget {
  const _DetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: const [
          Skeleton(height: 260, borderRadius: BorderRadius.zero),
          Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(width: 220, height: 24),
                SizedBox(height: 12),
                Skeleton(width: 160, height: 14),
                SizedBox(height: 8),
                Skeleton(width: 180, height: 14),
                SizedBox(height: 20),
                Skeleton(width: 140, height: 18),
                SizedBox(height: 12),
                Skeleton(height: 84),
                SizedBox(height: 10),
                Skeleton(height: 84),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckoutBar extends StatelessWidget {
  final int totalQty;
  final double total;
  final VoidCallback? onPressed;
  const _CheckoutBar({required this.totalQty, required this.total, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          boxShadow: [
            BoxShadow(color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.12), blurRadius: 12, offset: const Offset(0, -4)),
          ],
        ),
        child: ElevatedButton(
          onPressed: onPressed,
          child: AnimatedSwitcher(
            duration: motionDuration(context, const Duration(milliseconds: 200)),
            child: Text(
              totalQty == 0 ? 'Select tickets' : 'Checkout • ${formatMoney(total)}',
              key: ValueKey(totalQty == 0 ? 'empty' : total.toStringAsFixed(2)),
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoRow({required this.icon, required this.text});
  @override
  Widget build(BuildContext context) {
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

class _TierCard extends StatelessWidget {
  final TicketTier tier;
  final int qty;
  final VoidCallback onAdd;
  final VoidCallback onRemove;
  const _TierCard({required this.tier, required this.qty, required this.onAdd, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final soldOut = tier.available <= 0;
    final selected = qty > 0;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? Theme.of(context).colorScheme.primary : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tier.name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(formatMoney(tier.price), style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
                  Text(
                    soldOut ? 'Sold out' : '${tier.available} available',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: soldOut ? Theme.of(context).colorScheme.error : null),
                  ),
                ],
              ),
            ),
            Row(
              children: [
                IconButton.filledTonal(onPressed: qty > 0 ? onRemove : null, icon: const Icon(Icons.remove)),
                SizedBox(
                  width: 40,
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: motionDuration(context, const Duration(milliseconds: 150)),
                      transitionBuilder: (child, animation) => ScaleTransition(
                        scale: animation,
                        child: FadeTransition(opacity: animation, child: child),
                      ),
                      child: Text(
                        '$qty',
                        key: ValueKey(qty),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ),
                IconButton.filledTonal(onPressed: qty < tier.available ? onAdd : null, icon: const Icon(Icons.add)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
