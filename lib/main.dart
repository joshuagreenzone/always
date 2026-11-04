import 'package:flutter/material.dart';

import 'screens/login/login_screen.dart';
import 'screens/home/home_screen.dart';
import 'models/account.dart';
import 'services/auth_service.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const SyawlaApp());
}

class SyawlaApp extends StatelessWidget {
  const SyawlaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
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
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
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
