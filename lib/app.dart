import 'package:aral_project/Landing/landing_page.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

/// The app itself: title, theme and the first page.
/// (The login check happens after the landing page, in RoleAuthGate.)
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Aral Inventory',
      theme: AppTheme.lightTheme,
      home: const LandingPage(),
    );
  }
}
