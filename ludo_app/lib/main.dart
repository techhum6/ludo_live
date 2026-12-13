import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/ads.dart';
import 'core/push.dart';
import 'core/settings.dart';
import 'screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(statusBarColor: Colors.transparent));
  await AppSettings.I.init();
  runApp(const LudoApp());
  // After the first frame, so the splash shows at once; consent form (EU/UK) and ad loading run in the background.
  Ads.init();
  Push.init();
}

class LudoApp extends StatefulWidget {
  const LudoApp({super.key});

  @override
  State<LudoApp> createState() => _LudoAppState();
}

class _LudoAppState extends State<LudoApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Stop the music when the app goes to the background.
    Sfx.appPaused(state != AppLifecycleState.resumed);
    Ads.onLifecycle(state);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ludo Live',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: Push.messengerKey,
      theme: ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6A4FE0), brightness: Brightness.dark),
        scaffoldBackgroundColor: const Color(0xFF0C0A2E),
      ),
      home: const SplashScreen(),
    );
  }
}
