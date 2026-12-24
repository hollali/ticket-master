import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../providers/auth_provider.dart' as auth_provider;
import '../../providers/theme_provider.dart';
import '../../core/format.dart';
import '../../core/motion.dart';
import '../../core/share.dart';
import '../../core/skeleton.dart';
import '../../core/theme.dart';
import '../../models/booking.dart';
import '../../services/booking_service.dart';
import '../auth/login_screen.dart';
import '../organizer/scanner_screen.dart';
import '../tickets/my_tickets_screen.dart';

const String _appVersion = '1.0.0';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _nameController = TextEditingController();
  final _bookingService = BookingService();
  late Future<Map<String, dynamic>?> _profileFuture;
  late Stream<List<Booking>> _bookings;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
    _bookings = _bookingService.myBookings();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>?> _loadProfile() =>
      context.read<auth_provider.AuthProvider>().service.profile();

  Future<void> _refresh() async {
    final future = _loadProfile();
    setState(() {
      _profileFuture = future;
      _bookings = _bookingService.myBookings();
    });
    try {
      await future;
    } catch (_) {
      // The FutureBuilder shows the error.
    }
  }

  Future<void> _editName(String current) async {
    _nameController.text = current;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit profile'),
        content: TextField(
          controller: _nameController,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Name', prefixIcon: Icon(Icons.person_outline)),
          onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(_nameController.text.trim()), child: const Text('Save')),
        ],
      ),
    );
    if (result == null || result.isEmpty || !mounted) return;
    await _saveName(result);
  }

  Future<void> _saveName(String name) async {
    final messenger = ScaffoldMessenger.of(context);
    final client = Supabase.instance.client;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await client.from('users').update({'name': name}).eq('id', uid);
      await client.auth.updateUser(UserAttributes(data: {'name': name}));
      if (!mounted) return;
      final future = _loadProfile();
      setState(() => _profileFuture = future);
      messenger.showSnackBar(const SnackBar(content: Text('Profile updated')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not update profile: $e')));
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('You will need to sign in again to see your tickets.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Sign out')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await context.read<auth_provider.AuthProvider>().logout();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not sign out: $e')));
      }
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  void _openTickets() =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MyTicketsScreen()));

  void _openScanner() =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrganizerScannerScreen()));

  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'Ticket Master',
      applicationVersion: _appVersion,
      applicationIcon: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: AppTheme.primary, borderRadius: BorderRadius.circular(12)),
        child: const Icon(Icons.confirmation_number, color: Colors.white),
      ),
      applicationLegalese: '© ${DateTime.now().year} Ticket Master Ghana',
      children: const [
        SizedBox(height: 12),
        Text('Ticketing for events across Ghana. Buy, share and check in tickets with ease.'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    return Scaffold(
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _profileFuture,
        builder: (context, snap) {
          final profile = snap.data;
          final name = (profile?['name'] ?? user?.userMetadata?['name'])?.toString() ?? '';
          final email = (profile?['email'] ?? user?.email)?.toString() ?? '';
          final role = profile?['role']?.toString() ?? 'user';
          final canOrganize = role == 'organizer' || role == 'admin';
          final initial = name.isNotEmpty
              ? name[0].toUpperCase()
              : (email.isNotEmpty ? email[0].toUpperCase() : '?');
          final createdRaw = profile?['created_at'];
          final created = createdRaw == null ? null : DateTime.tryParse(createdRaw.toString());

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                _ProfileHeader(
                  initial: initial,
                  name: name,
                  email: email,
                  role: role,
                  memberSince: created == null ? null : 'Since ${formatMonthYear(created.toLocal())}',
                  onEdit: () => _editName(name),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (snap.hasError) ...[
                        Card(
                          margin: EdgeInsets.zero,
                          color: Theme.of(context).colorScheme.errorContainer,
                          child: ListTile(
                            leading: Icon(Icons.cloud_off, color: Theme.of(context).colorScheme.onErrorContainer),
                            title: Text(
                              'Could not load profile details',
                              style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
                            ),
                            subtitle: Text(
                              '${snap.error}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      StaggeredEntrance(
                        index: 0,
                        child: _ActivitySection(bookings: _bookings, onViewTickets: _openTickets),
                      ),
                      const SizedBox(height: 20),
                      const _SectionTitle('Quick actions'),
                      Row(
                        children: [
                          Expanded(
                            child: _QuickAction(
                              icon: Icons.confirmation_number_outlined,
                              label: 'My tickets',
                              onTap: _openTickets,
                            ),
                          ),
                          const SizedBox(width: 12),
                          if (canOrganize) ...[
                            Expanded(
                              child: _QuickAction(
                                icon: Icons.qr_code_scanner,
                                label: 'Scanner',
                                onTap: _openScanner,
                              ),
                            ),
                            const SizedBox(width: 12),
                          ],
                          Expanded(
                            child: _QuickAction(
                              icon: Icons.share_outlined,
                              label: 'Share app',
                              onTap: () => shareText(context, 'Get your event tickets on Ticket Master Ghana! 🎟️'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      const _SectionTitle('Appearance'),
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Consumer<ThemeProvider>(
                            builder: (context, theme, _) => Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ChoiceChip(
                                  avatar: const Icon(Icons.brightness_auto, size: 18),
                                  label: const Text('System'),
                                  selected: theme.mode == ThemeMode.system,
                                  onSelected: (_) => theme.setMode(ThemeMode.system),
                                ),
                                ChoiceChip(
                                  avatar: const Icon(Icons.light_mode_outlined, size: 18),
                                  label: const Text('Light'),
                                  selected: theme.mode == ThemeMode.light,
                                  onSelected: (_) => theme.setMode(ThemeMode.light),
                                ),
                                ChoiceChip(
                                  avatar: const Icon(Icons.dark_mode_outlined, size: 18),
                                  label: const Text('Dark'),
                                  selected: theme.mode == ThemeMode.dark,
                                  onSelected: (_) => theme.setMode(ThemeMode.dark),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      const _SectionTitle('Account'),
                      Card(
                        margin: EdgeInsets.zero,
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.edit_outlined),
                              title: const Text('Edit profile'),
                              subtitle: const Text('Change your display name'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => _editName(name),
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(Icons.email_outlined),
                              title: const Text('Email'),
                              subtitle: Text(email),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const _SectionTitle('More'),
                      Card(
                        margin: EdgeInsets.zero,
                        child: Column(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.info_outline),
                              title: const Text('About Ticket Master'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: _showAbout,
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: Icon(Icons.logout, color: Theme.of(context).colorScheme.error),
                              title: Text('Sign out', style: TextStyle(color: Theme.of(context).colorScheme.error)),
                              onTap: _logout,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Center(
                        child: Text(
                          'Ticket Master • v$_appVersion',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  final String initial;
  final String name;
  final String email;
  final String role;
  final String? memberSince;
  final VoidCallback onEdit;

  const _ProfileHeader({
    required this.initial,
    required this.name,
    required this.email,
    required this.role,
    required this.memberSince,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primary, AppTheme.secondary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 28),
          child: Column(
            children: [
              CircleAvatar(
                radius: 44,
                backgroundColor: Colors.white24,
                child: Text(
                  initial,
                  style: const TextStyle(fontSize: 34, color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      name.isEmpty ? 'User' : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Edit name',
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 18, color: Colors.white),
                  ),
                ],
              ),
              Text(
                email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _HeaderPill(icon: Icons.badge_outlined, text: role),
                  if (memberSince != null) _HeaderPill(icon: Icons.calendar_month_outlined, text: memberSince!),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderPill extends StatelessWidget {
  final IconData icon;
  final String text;
  const _HeaderPill({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivitySection extends StatelessWidget {
  final Stream<List<Booking>> bookings;
  final VoidCallback onViewTickets;
  const _ActivitySection({required this.bookings, required this.onViewTickets});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Booking>>(
      stream: bookings,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
          return const Card(
            margin: EdgeInsets.zero,
            child: Padding(padding: EdgeInsets.all(16), child: Skeleton(height: 56)),
          );
        }
        final list = snap.data ?? const <Booking>[];
        final now = DateTime.now();
        final upcoming = list
            .where((b) => b.eventStart != null && b.eventStart!.isAfter(now) && b.status == 'confirmed')
            .toList()
          ..sort((a, b) => a.eventStart!.compareTo(b.eventStart!));
        final spent = list.fold<double>(0, (sum, b) => sum + b.totalAmount);

        return Column(
          children: [
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
                child: Row(
                  children: [
                    _Stat(value: '${list.length}', label: 'Bookings'),
                    const _StatDivider(),
                    _Stat(value: '${upcoming.length}', label: 'Upcoming'),
                    const _StatDivider(),
                    _Stat(value: formatMoney(spent), label: 'Spent'),
                  ],
                ),
              ),
            ),
            if (upcoming.isNotEmpty) _NextEventCard(booking: upcoming.first, onView: onViewTickets),
          ],
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 18),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12)),
        ],
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) => const SizedBox(height: 36, child: VerticalDivider(width: 1));
}

class _NextEventCard extends StatelessWidget {
  final Booking booking;
  final VoidCallback onView;
  const _NextEventCard({required this.booking, required this.onView});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: scheme.primary.withValues(alpha: 0.12),
          child: Icon(Icons.event, color: scheme.primary),
        ),
        title: Text(booking.eventTitle ?? 'Upcoming event', maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(_formatDateTime(booking.eventStart!)),
        trailing: TextButton(onPressed: onView, child: const Text('View')),
      ),
    );
  }

  String _formatDateTime(DateTime d) {
    final l = d.toLocal();
    return '${l.day}/${l.month}/${l.year} ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _QuickAction({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: scheme.primary),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(text, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 15)),
    );
  }
}
