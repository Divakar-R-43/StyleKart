
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'screens/auth/auth_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const StyleKartApp());
}

class StyleKartApp extends StatelessWidget {
  const StyleKartApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'StyleKart',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFFAF8F5),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF252525),
          primary: const Color(0xFF252525),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFFFAF8F5),
          foregroundColor: Color(0xFF252525),
          elevation: 0,
        ),
        fontFamily: 'Roboto',
      ),
      home: const AuthScreen(),
    );
  }
}
