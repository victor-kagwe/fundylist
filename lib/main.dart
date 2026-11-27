
import 'package:flutter/material.dart';

import 'splashscreen.dart';
import 'sessionmanager.dart';

import 'clients/clientDashboard.dart';
import 'professionals/professionalDashboard.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(const FundyListApp());
}

class FundyListApp extends StatelessWidget {
  const FundyListApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FundyList - Online Marketplace',
      debugShowCheckedModeBanner: false,

      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,

        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE53935),
          primary: const Color(0xFFE53935),
        ),

        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFE53935),
          foregroundColor: Colors.white,
        ),
      ),

      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late Future<Widget> _initialPage;

  @override
  void initState() {
    super.initState();
    _initialPage = checkLoginStatus();
  }

  Future<Widget> checkLoginStatus() async {
    try {
      final bool loggedIn = await SessionManager.isLoggedIn();

      if (!loggedIn) {
        return const SplashScreen();
      }

      final String? role = await SessionManager.getUserRole();

      switch (role?.toLowerCase()) {
        case 'client':
          return const ClientDashboard();

        case 'professional':
          return const ProfessionalDashboard();

        default:
          await SessionManager.logout();
          return const SplashScreen();
      }
    } catch (e) {
      debugPrint('Session check error: $e');
      return const SplashScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Widget>(
      future: _initialPage,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Colors.white,
            body: Center(
              child: CircularProgressIndicator(
                color: Color(0xFFE53935),
              ),
            ),
          );
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return const SplashScreen();
        }

        return snapshot.data!;
      },
    );
  }
}
