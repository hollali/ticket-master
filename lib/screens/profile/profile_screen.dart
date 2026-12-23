import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart' as auth_provider;
import '../../providers/theme_provider.dart';
import '../../core/theme.dart';
import '../../core/motion.dart';
import '../../core/skeleton.dart';
import '../auth/login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final Future<Map<String, dynamic>?> _profileFuture;

  @override
  void initState() {
    super.initState();
    _profileFuture = context.read<auth_provider.AuthProvider>().service.profile();
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to sign in again to see your tickets.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Log out')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    try {
      await context.read<auth_provider.AuthProvider>().logout();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not log out: $e')));
      }
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = Supabase.instance.client.auth.currentUser;
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _profileFuture,
        builder: (context, snap) {
          final profile = snap.data;
          final name = (profile?['name'] ?? user?.userMetadata?['name'])?.toString() ?? '';
          final email = (profile?['email'] ?? user?.email)?.toString() ?? '';
          final role = profile?['role']?.toString() ?? 'user';
          final initial = name.isNotEmpty
              ? name[0].toUpperCase()
              : (email.isNotEmpty ? email[0].toUpperCase() : '?');

          if (snap.connectionState == ConnectionState.waiting) {
            return const Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                children: [
                  Skeleton(width: 88, height: 88, borderRadius: BorderRadius.all(Radius.circular(44))),
                  SizedBox(height: 16),
                  Skeleton(width: 140, height: 20),
                  SizedBox(height: 8),
                  Skeleton(width: 180, height: 14),
                  SizedBox(height: 24),
                  Skeleton(height: 56),
                  SizedBox(height: 8),
                  Skeleton(height: 56),
                ],
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              StaggeredEntrance(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 44,
                      backgroundColor: AppTheme.primary,
                      child: Text(initial, style: const TextStyle(fontSize: 32, color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 16),
                    Text(name.isNotEmpty ? name : 'User', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontSize: 20)),
                    Text(email, style: Theme.of(context).textTheme.bodyMedium),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (snap.hasError)
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text('Could not load profile details: ${snap.error}'),
                  ),
                )
              else
                Card(
                  margin: EdgeInsets.zero,
                  child: Column(
                    children: [
                      ListTile(leading: const Icon(Icons.email_outlined), title: Text(email)),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.badge_outlined),
                        title: const Text('Role'),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(role, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600)),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Appearance', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontSize: 16)),
                      const SizedBox(height: 12),
                      Consumer<ThemeProvider>(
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
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                icon: const Icon(Icons.logout),
                label: const Text('Logout'),
                onPressed: _logout,
              ),
            ],
          );
        },
      ),
    );
  }
}
