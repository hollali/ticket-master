import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../services/event_service.dart';
import '../../models/event.dart';
import '../events/event_detail_screen.dart';
import '../tickets/my_tickets_screen.dart';
import '../profile/profile_screen.dart';
import '../../core/theme.dart';
import '../../core/motion.dart';
import '../../core/skeleton.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final EventService _service = EventService();
  final _searchController = TextEditingController();
  late Stream<List<Event>> _events;
  String? _category;
  String _search = '';
  bool _tonight = false;
  Timer? _debounce;

  final _categories = const [
    null,
    'concert',
    'sports',
    'conference',
    'comedy',
    'festival',
    'nightlife',
    'church',
    'theatre',
    'workshop',
  ];

  @override
  void initState() {
    super.initState();
    _events = _service.events();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _events = _service.events(category: _category, search: _search, tonight: _tonight);
    });
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted || value == _search) return;
      _search = value;
      _reload();
    });
  }

  void _clearSearch() {
    _searchController.clear();
    _debounce?.cancel();
    if (_search.isEmpty) return;
    _search = '';
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 120,
            flexibleSpace: FlexibleSpaceBar(
              title: const Text('Discover Events'),
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppTheme.primary, AppTheme.secondary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.confirmation_number_outlined, color: Colors.white),
                tooltip: 'My tickets',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyTicketsScreen())),
              ),
              IconButton(
                icon: const Icon(Icons.person_outline, color: Colors.white),
                tooltip: 'Profile',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileScreen())),
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search),
                  hintText: 'Search events, venues...',
                  suffixIcon: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _searchController,
                    builder: (context, value, _) => AnimatedSwitcher(
                      duration: motionDuration(context, const Duration(milliseconds: 180)),
                      child: value.text.isEmpty
                          ? const SizedBox.shrink()
                          : IconButton(
                              key: const ValueKey('clear'),
                              icon: const Icon(Icons.close),
                              tooltip: 'Clear search',
                              onPressed: _clearSearch,
                            ),
                    ),
                  ),
                ),
                onChanged: _onSearchChanged,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 44,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length + 1,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return FilterChip(
                      avatar: const Icon(Icons.nightlife_outlined, size: 18),
                      label: const Text('Tonight'),
                      selected: _tonight,
                      onSelected: (value) {
                        tapHaptic();
                        _tonight = value;
                        _reload();
                      },
                    );
                  }
                  final c = _categories[i - 1];
                  return ChoiceChip(
                    label: Text(c == null ? 'All' : _capitalize(c)),
                    selected: _category == c,
                    onSelected: (_) {
                      if (_category == c) return;
                      tapHaptic();
                      _category = c;
                      _reload();
                    },
                  );
                },
              ),
            ),
          ),
          StreamBuilder<List<Event>>(
            stream: _events,
            builder: (context, snap) {
              Widget body;
              if (snap.hasError) {
                body = SliverFillRemaining(
                  child: _Message(
                    icon: Icons.cloud_off,
                    text: 'Could not load events.\n${snap.error}',
                    action: TextButton(onPressed: _reload, child: const Text('Retry')),
                  ),
                );
              } else if (snap.connectionState == ConnectionState.waiting) {
                body = SliverPadding(
                  padding: const EdgeInsets.all(16),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => const Padding(padding: EdgeInsets.only(bottom: 8), child: EventCardSkeleton()),
                      childCount: 3,
                    ),
                  ),
                );
              } else {
                final events = snap.data ?? [];
                if (events.isEmpty) {
                  body = const SliverFillRemaining(
                    child: _Message(icon: Icons.event_busy, text: 'No events found'),
                  );
                } else {
                  body = SliverPadding(
                    padding: const EdgeInsets.all(16),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, i) => StaggeredEntrance(
                          key: ValueKey(events[i].id),
                          index: i,
                          child: _EventCard(event: events[i]),
                        ),
                        childCount: events.length,
                      ),
                    ),
                  );
                }
              }
              return body;
            },
          ),
        ],
      ),
    );
  }

  String _capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;
  const _Message({required this.icon, required this.text, this.action});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 8), action!],
          ],
        ),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  final Event event;
  const _EventCard({required this.event});

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      child: Card(
        margin: const EdgeInsets.only(bottom: 8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => EventDetailScreen(eventId: event.id))),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: 'event-image-${event.id}',
                      child: event.imageUrl != null
                          ? CachedNetworkImage(
                              imageUrl: event.imageUrl!,
                              fit: BoxFit.cover,
                              placeholder: (_, _) => _placeholder(context),
                              errorWidget: (_, _, _) => _placeholder(context, icon: Icons.image),
                            )
                          : _placeholder(context, icon: Icons.event),
                    ),
                    if (event.category != null && event.category!.isNotEmpty)
                      Positioned(
                        left: 12,
                        top: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            event.category![0].toUpperCase() + event.category!.substring(1),
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(event.title, style: Theme.of(context).textTheme.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 16),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            [event.venueName, event.venueCity].where((s) => s != null && s.isNotEmpty).join(', '),
                            style: Theme.of(context).textTheme.bodyMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined, size: 16),
                        const SizedBox(width: 4),
                        Text(_formatDate(event.startTime), style: Theme.of(context).textTheme.bodyMedium),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _placeholder(BuildContext context, {IconData icon = Icons.event}) {
    final colors = AppColors.of(context);
    return Container(
      color: colors.imagePlaceholder,
      child: Center(child: Icon(icon, size: 48, color: colors.onImagePlaceholder)),
    );
  }

  String _formatDate(DateTime d) {
    final local = d.toLocal();
    return '${local.day}/${local.month}/${local.year} ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}
