import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_db_inspector/flutter_db_inspector.dart';

import 'screens/splash_screen.dart';
import 'services/database_helper.dart';
import 'services/supabase_service.dart';
import 'style/app_style.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseService.initialize();
  await DatabaseHelper.initializeDatabaseFactory();

  // Initialize Flutter DB Inspector in debug builds before opening databases.
  DbInspector.initialize(enabled: kDebugMode);

  // Open and register aura_fit_closet.db immediately so the Inspector
  // sees the database and tables as soon as the app starts.
  try {
    await DatabaseHelper().database;
  } catch (e, st) {
    debugPrint('Database initialization warning: $e\n$st');
  }

  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Aura Fit Closet',
      theme: AppStyle.appTheme,
      darkTheme: AppStyle.appTheme,
      themeMode: ThemeMode.dark,
      home: const SplashScreen(),
    );
  }
}
