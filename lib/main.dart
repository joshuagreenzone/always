import 'widgets/common/skeleton.dart';
import 'package:flutter/material.dart';

import 'screens/login/login_screen.dart';
import 'screens/home/home_screen.dart';
import 'models/account.dart';
import 'services/auth_service.dart';
import 'services/api_service.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const SyawlaApp());
}

class SyawlaApp extends StatefulWidget {
  const SyawlaApp({super.key});

  @override
  State<SyawlaApp> createState() => _SyawlaAppState();
}

class _SyawlaAppState extends State<SyawlaApp> with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ApiService.onSessionExpired = _sessionExpired;
  }

  void _sessionExpired() {
    AuthService().logout();
    _navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
    _messengerKey.currentState?.showSnackBar(
      const SnackBar(
        content: Text('Your session has expired. Please log in again.'),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ApiService.checkSessionExpiry();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ApiService.onSessionExpired = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      debugShowCheckedModeBanner: false,
      title: 'Syawla',

      theme: AppTheme.lightTheme,

      home: const SessionGate(),
    );
  }
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key});

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late Future<Account?> _session = AuthService().restoreSession();

  @override
  Widget build(BuildContext context) => FutureBuilder<Account?>(
    future: _session,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: Skeleton()));
      }
      if (snapshot.hasError) {
        return Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Unable to restore your session.'),
                TextButton(
                  onPressed: () => setState(() {
                    _session = AuthService().restoreSession();
                  }),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        );
      }
      final account = snapshot.data;
      return account == null
          ? const LoginScreen()
          : HomeScreen(account: account);
    },
  );
}
