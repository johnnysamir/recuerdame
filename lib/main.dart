import 'package:material_ui/material_ui.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';
import 'models/models.dart';
import 'screens/auth_screen.dart';
import 'screens/family_setup_screen.dart';
import 'screens/home_shell.dart';
import 'screens/supabase_setup_screen.dart';
import 'services/notification_service.dart';
import 'services/supabase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es', null);
  await NotificationService.instance.init();

  final config = await SupabaseConfig.load();
  bool supabaseReady = false;
  if (config != null) {
    await Supabase.initialize(url: config.url, publishableKey: config.anonKey);
    supabaseReady = true;
  }

  runApp(RecuerdameApp(initialSupabaseReady: supabaseReady));
}

class RecuerdameApp extends StatelessWidget {
  final bool initialSupabaseReady;

  const RecuerdameApp({super.key, required this.initialSupabaseReady});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Recuérdame',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0D9488),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: _RootGate(initialSupabaseReady: initialSupabaseReady),
    );
  }
}

class _RootGate extends StatefulWidget {
  final bool initialSupabaseReady;

  const _RootGate({required this.initialSupabaseReady});

  @override
  State<_RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<_RootGate> {
  late bool _supabaseReady;
  bool _checkingFamily = false;
  FamilyGroup? _family;

  @override
  void initState() {
    super.initState();
    _supabaseReady = widget.initialSupabaseReady;
    if (_supabaseReady && SupabaseService.instance.currentUser != null) {
      _loadFamily();
    }
  }

  Future<void> _loadFamily() async {
    setState(() => _checkingFamily = true);
    try {
      final family = await SupabaseService.instance.getCurrentFamily();
      if (mounted) {
        setState(() {
          _family = family;
          _checkingFamily = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _checkingFamily = false);
    }
  }

  Future<void> _handleSignOut() async {
    await SupabaseService.instance.signOut();
    if (mounted) {
      setState(() => _family = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_supabaseReady) {
      return SupabaseSetupScreen(
        onConfigured: () => setState(() => _supabaseReady = true),
      );
    }

    if (SupabaseService.instance.currentUser == null) {
      return AuthScreen(
        onAuthenticated: () => _loadFamily(),
      );
    }

    if (_checkingFamily) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_family == null) {
      return FamilySetupScreen(
        onFamilyReady: (family) => setState(() => _family = family),
        onSignOut: _handleSignOut,
      );
    }

    return HomeShell(
      family: _family!,
      onSignOut: _handleSignOut,
    );
  }
}
