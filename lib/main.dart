import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:sling_puck/core/app_config.dart';
import 'package:sling_puck/data/secure_auth_storage.dart';
import 'package:sling_puck/data/supabase_service.dart';
import 'package:sling_puck/models/match_room.dart';
import 'package:sling_puck/ui/auth_screen.dart';
import 'package:sling_puck/ui/demo_screen.dart';
import 'package:sling_puck/ui/game_screen.dart';
import 'package:sling_puck/ui/lobby_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (AppConfig.isConfigured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        localStorage: SecureSessionStorage(),
        pkceAsyncStorage: SecurePkceStorage(),
      ),
    );
  }
  runApp(const SlingPuckApp());
}

class SlingPuckApp extends StatelessWidget {
  const SlingPuckApp({super.key, this.offlineDemo = false});

  final bool offlineDemo;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: offlineDemo ? 'Sling Puck Demo' : 'Sling Puck Online',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xff10262f),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xff20c7b7),
          brightness: Brightness.dark,
        ),
        cardTheme: const CardThemeData(
          color: Color(0xff16323b),
          surfaceTintColor: Colors.transparent,
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Color(0xff17353e),
          labelStyle: TextStyle(color: Color(0xff9cb7bb)),
        ),
      ),
      home: offlineDemo
          ? const DemoScreen()
          : AppConfig.isConfigured
          ? const AuthGate()
          : const _ConfigurationGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  Session? _session;
  bool _recoveryMode = false;
  late final StreamSubscription<AuthState> _subscription;

  @override
  void initState() {
    super.initState();
    _session = Supabase.instance.client.auth.currentSession;
    _subscription = Supabase.instance.client.auth.onAuthStateChange.listen((
      state,
    ) {
      if (!mounted) return;
      setState(() {
        _session = state.session;
        _recoveryMode = state.event == AuthChangeEvent.passwordRecovery;
      });
    });
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (session == null || _recoveryMode) {
      return AuthScreen(recoveryMode: _recoveryMode);
    }
    return SignedInHome(session: session);
  }
}

class SignedInHome extends StatefulWidget {
  const SignedInHome({required this.session, super.key});
  final Session session;

  @override
  State<SignedInHome> createState() => _SignedInHomeState();
}

class _SignedInHomeState extends State<SignedInHome> {
  late final SupabaseService _service;
  MatchRoom? _room;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = SupabaseService(Supabase.instance.client);
    _resume();
  }

  Future<void> _resume() async {
    try {
      final room = await _service.resumeRoom(widget.session.user.id);
      if (mounted) setState(() => _room = room);
    } on Object catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final room = _room;
    if (room != null &&
        (room.status == RoomStatus.active ||
            room.status == RoomStatus.finished)) {
      return GameScreen(
        session: widget.session,
        room: room,
        onRoom: (next) => setState(() => _room = next),
        onExit: () => setState(() => _room = null),
      );
    }
    return Stack(
      children: [
        LobbyScreen(
          session: widget.session,
          room: room,
          onRoom: (next) => setState(() => _room = next),
        ),
        if (_error != null)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Material(
              color: const Color(0xffff5c56),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(_error!, textAlign: TextAlign.center),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ConfigurationGate extends StatefulWidget {
  const _ConfigurationGate();

  @override
  State<_ConfigurationGate> createState() => _ConfigurationGateState();
}

class _ConfigurationGateState extends State<_ConfigurationGate> {
  bool _demo = false;

  @override
  Widget build(BuildContext context) => _demo
      ? DemoScreen(onExit: () => setState(() => _demo = false))
      : Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(30),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'BACKEND SETUP REQUIRED',
                    style: TextStyle(
                      color: Color(0xfff6c85f),
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Connect Supabase',
                    style: TextStyle(fontSize: 30, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'The online build needs the Supabase project URL and '
                    'publishable key. Apply the SQL migration and deploy '
                    'delete-account before enabling online play.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: () => setState(() => _demo = true),
                    child: const Text('TRY OFFLINE DEMO'),
                  ),
                ],
              ),
            ),
          ),
        );
}
