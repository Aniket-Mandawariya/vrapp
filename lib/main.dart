import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell.dart';
import 'services/supabase_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase client directly from Flutter (no custom backend needed).
  await Supabase.initialize(
    url: SupabaseConfig.url,
    anonKey: SupabaseConfig.anonKey,
  );

  // Restore local user profile, fetch initial data, and subscribe to Realtime.
  await SupabaseService.instance.initialize();

  runApp(const VRJeevanApp());
}

class VRJeevanApp extends StatelessWidget {
  const VRJeevanApp({super.key});

  @override
  Widget build(BuildContext context) {
    final service = SupabaseService.instance;

    return MaterialApp(
      title: 'VR Jeevan',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: ListenableBuilder(
        listenable: service,
        builder: (context, _) {
          if (service.currentUser == null) {
            return const LoginScreen();
          }
          return const MainShell();
        },
      ),
    );
  }
}
