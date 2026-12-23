import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'providers/auth_provider.dart' as auth_provider;
import 'providers/theme_provider.dart';
import 'core/env.dart';
import 'core/theme.dart';
import 'screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final themeProvider = ThemeProvider();
  await themeProvider.load();
  if (!Env.isConfigured) {
    runApp(_MissingConfigApp(themeProvider: themeProvider));
    return;
  }
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabaseKey,
  );
  runApp(TicketMasterApp(themeProvider: themeProvider));
}

class TicketMasterApp extends StatelessWidget {
  final ThemeProvider themeProvider;
  const TicketMasterApp({super.key, required this.themeProvider});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider(create: (_) => auth_provider.AuthProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, theme, _) => MaterialApp(
          title: 'Ticket Master',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: theme.mode,
          scrollBehavior: const _AppScrollBehavior(),
          home: const SplashScreen(),
        ),
      ),
    );
  }
}

/// Allows drag-scrolling with a mouse/trackpad on desktop and web.
class _AppScrollBehavior extends MaterialScrollBehavior {
  const _AppScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
        PointerDeviceKind.stylus,
      };
}

/// Shown instead of crashing when build-time Supabase config is missing.
class _MissingConfigApp extends StatelessWidget {
  final ThemeProvider themeProvider;
  const _MissingConfigApp({required this.themeProvider});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeProvider.mode,
      home: Scaffold(
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.settings_suggest_outlined, size: 48, color: AppTheme.primary),
                    const SizedBox(height: 12),
                    Text('Supabase isn\'t configured', style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 8),
                    const Text('Provide your project credentials at build time:'),
                    const SizedBox(height: 12),
                    const SelectableText(
                      'flutter run --dart-define-from-file=.env',
                      style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    const Text('or pass them individually:'),
                    const SizedBox(height: 8),
                    const SelectableText(
                      '--dart-define=SUPABASE_URL=... \\\n--dart-define=SUPABASE_PUBLISHABLE_KEY=...',
                      style: TextStyle(fontFamily: 'monospace', fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    const Text('See .env.example and the README.'),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
