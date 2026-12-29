import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app/app.dart';
import 'app/theme/theme_provider.dart';
import 'features/home/services/push_notification_service.dart';

const supabaseUrl = String.fromEnvironment('SUPABASE_URL');

const supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (PushNotificationService.enabled && !kIsWeb) {
    await Firebase.initializeApp();
  }

  // Initialize Supabase BEFORE creating the application.
  await Supabase.initialize(
    url: supabaseUrl,
    publishableKey: supabasePublishableKey,
  );

  // Initialize the saved theme preference.
  final themeProvider = ThemeProvider();
  await themeProvider.loadTheme();

  // Start the application.
  runApp(
    ChangeNotifierProvider<ThemeProvider>.value(
      value: themeProvider,
      child: const CampusOpportunitiesApp(),
    ),
  );
}
