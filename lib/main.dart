// lib/main.dart
import 'package:flutter/foundation.dart' show kReleaseMode, debugPrint;
import 'package:flutter/material.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_app_check/firebase_app_check.dart';

import 'firebase_options.dart';
import 'package:vawc_alert_clean/login_page.dart';
import 'package:vawc_alert_clean/app_scaffold_messenger.dart'; // exports rootMessengerKey

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // --- Firebase App Check ---
  // • Debug builds (emulator/dev): Debug providers (always pass App Check)
  // • Release builds (signed APK/AAB on device): real attestation
  await FirebaseAppCheck.instance.activate(
    androidProvider:
    kReleaseMode ? AndroidProvider.playIntegrity : AndroidProvider.debug,
    appleProvider:
    kReleaseMode ? AppleProvider.deviceCheck : AppleProvider.debug,
    // If you add web later:
    // webProvider: ReCaptchaV3Provider('YOUR_RECAPTCHA_SITE_KEY'),
  );

  // Optional but nice: ensure tokens keep refreshing automatically.
  await FirebaseAppCheck.instance.setTokenAutoRefreshEnabled(true);

  // In DEBUG only, try to print a token once (handy if you ever use debug tokens).
  if (!kReleaseMode) {
    final tok = await FirebaseAppCheck.instance.getToken(false);
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VAWC Alert',
      debugShowCheckedModeBanner: false,

      // Global messenger so SnackBars can be shown from dialogs/routes.
      scaffoldMessengerKey: rootMessengerKey,

      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: const LoginPage(),
    );
  }
}

/// DEBUG helper: fetch & print an App Check token once.
/// (Safe to ignore if using AndroidProvider.debug/AppleProvider.debug)
Future<void> _printAppCheckDebugTokenOnce() async {
  try {
    final tok = await FirebaseAppCheck.instance.getToken(true); // force refresh
    if (tok != null && tok.isNotEmpty) {
      debugPrint('🔐 AppCheck (debug) token: $tok');
    }
  } catch (e) {
    debugPrint('AppCheck token fetch failed (debug): $e');
  }
}
