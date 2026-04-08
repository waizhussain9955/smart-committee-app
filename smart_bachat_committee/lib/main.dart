import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'core/constants/app_styles.dart';
import 'core/services/auth_service.dart';
import 'providers/user_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/user/dashboard_screen.dart';
import 'screens/admin/dashboard_screen.dart';
import 'screens/auth/splash_screen.dart';
import 'screens/auth/signup_screen.dart';

import 'screens/user/notifications_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  
  final authService = AuthService();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => UserProvider()),
        Provider(create: (_) => authService),
      ],
      child: const SmartBachatApp(),
    ),
  );
}

class SmartBachatApp extends StatelessWidget {
  const SmartBachatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Bachat',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        colorSchemeSeed: AppColors.primaryIndigo,
        textTheme: GoogleFonts.interTextTheme(Theme.of(context).textTheme).apply(
          bodyColor: AppColors.onSurface,
          displayColor: AppColors.onSurface,
        ),
      ),
      routes: {
        '/signup': (context) => const SignupScreen(),
        '/notifications': (context) => const NotificationsScreen(),
      },
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final userProvider = Provider.of<UserProvider>(context);

    if (userProvider.isLoading) {
      return const SplashScreen();
    }

    if (userProvider.user == null) {
      return const LoginScreen();
    }

    if (userProvider.isAdmin) {
      return const AdminDashboard();
    } else {
      return const UserDashboard();
    }
  }
}
