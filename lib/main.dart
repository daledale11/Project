import 'package:flutter/material.dart';

import 'database/database_helper.dart';
import 'models/user.dart';
import 'screens/app_shell.dart';
import 'screens/login_screen.dart';
import 'screens/splash_screen.dart';

void main() {
  runApp(const GroupTaskManagerApp());
}

class GroupTaskManagerApp extends StatefulWidget {
  const GroupTaskManagerApp({super.key});

  @override
  State<GroupTaskManagerApp> createState() => _GroupTaskManagerAppState();
}

class _GroupTaskManagerAppState extends State<GroupTaskManagerApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();

  void _login(User user) {
    _navigatorKey.currentState?.pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(
        builder: (_) => AppShell(user: user, onLogout: _logout),
      ),
      (_) => false,
    );
  }

  void _logout() {
    _navigatorKey.currentState?.pushAndRemoveUntil<void>(
      MaterialPageRoute<void>(
        builder: (_) => LoginScreen(
          database: DatabaseHelper.instance,
          onAuthenticated: _login,
        ),
      ),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    const blue = Color(0xFF2878E5);
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Group Task Manager',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: blue),
        scaffoldBackgroundColor: const Color(0xFFF6F9FD),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFF6F9FD),
          foregroundColor: Color(0xFF17365D),
          centerTitle: false,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFDCE6F2)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFDCE6F2)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: blue, width: 1.5),
          ),
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE7EDF5)),
          ),
        ),
      ),
      home: SplashScreen(
        nextScreenBuilder: (_) => LoginScreen(
          database: DatabaseHelper.instance,
          onAuthenticated: _login,
        ),
      ),
    );
  }
}
