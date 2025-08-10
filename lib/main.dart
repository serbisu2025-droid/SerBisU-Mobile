import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'firebase_options.dart';
import 'package:homemaster/screens/splash/splash_screen.dart';
import 'package:homemaster/services/notification_service.dart';
import 'package:homemaster/services/connectivity_service.dart';
import 'package:homemaster/utils/ui_mode_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize UI mode service to handle system UI mode consistently
  UIModeService().setFullScreenMode();
  
  // Set preferred orientations (optional)
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // Initialize notification service
  await NotificationService().initialize();
  
  // Initialize connectivity service to track user online status
  ConnectivityService().initialize();
  
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }
  
  @override
  void dispose() {
    // Clean up connectivity service
    ConnectivityService().dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Ensure fullscreen mode is maintained when app is resumed
      UIModeService().setFullScreenMode();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HomeMaster',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF003B73), // Deep navy blue
          primary: const Color(0xFF003B73),
          secondary: const Color(0xFF0074B7), // Lighter blue for buttons
        ),
        textTheme: GoogleFonts.poppinsTextTheme(Theme.of(context).textTheme),
        useMaterial3: true,
      ),
      home: const SplashScreen(),
      navigatorObservers: [
        SystemUINavigatorObserver(),
      ],
    );
  }
}

// This observer ensures consistent system UI behavior across navigation events
class SystemUINavigatorObserver extends NavigatorObserver {
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    // Maintain fullscreen mode when navigating back
    UIModeService().setFullScreenMode();
  }
}
