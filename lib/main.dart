import 'package:flutter/material.dart';
import 'models/auth_models.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/profile_screen.dart';
import 'services/auth_service.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final AuthService _authService = AuthService();
  LoginResponse? _currentLogin;
  bool _isAuthenticated = false;

  void _handleLoginSuccess(LoginResponse response) {
    setState(() {
      _currentLogin = response;
      _isAuthenticated = true;
    });
  }

  void _handleLogoutComplete() {
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    setState(() {
      _currentLogin = null;
      _isAuthenticated = false;
    });
  }

  void _openProfile() {
    _navigatorKey.currentState?.push(
      MaterialPageRoute<void>(
        builder: (_) => ProfileScreen(
          authService: _authService,
          initialLogin: _currentLogin,
          onLogout: _handleLogoutComplete,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Laravel Sanctum Auth',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.deepPurple,
        useMaterial3: true,
      ),
      home: _isAuthenticated
          ? HomeScreen(
              authService: _authService,
              initialLogin: _currentLogin,
              onOpenProfile: _openProfile,
              onUnauthorized: _handleLogoutComplete,
            )
          : LoginScreen(
              authService: _authService,
              onLoginSuccess: _handleLoginSuccess,
            ),
    );
  }
}