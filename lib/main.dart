import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:homemaster/screens/homeowners_dashboard/home_dashboard.dart';
import 'package:homemaster/screens/onboarding/app_tutorial_screen.dart';
import 'package:homemaster/screens/onboarding/onboarding_screen.dart';
import 'package:homemaster/screens/service_provider_dashboard/service_provider_dashboard.dart';
import 'firebase_options.dart';
import 'package:homemaster/screens/splash/splash_screen.dart';
import 'package:homemaster/services/notification_service.dart';
import 'package:homemaster/services/connectivity_service.dart';
import 'package:homemaster/utils/ui_mode_service.dart';
import 'package:get_x/get.dart';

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

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    // Clean up connectivity service
    ConnectivityService().dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      initialRoute: '/',
      getPages: [
        GetPage(name: '/', page: () => const SplashScreen()),
        GetPage(
            name: '/home_owner_dashboard', page: () => const HomeDashboard()),
        GetPage(
            name: '/service_provider_dashboard',
            page: () => const ServiceProviderDashboard()),
        GetPage(name: '/onboarding', page: () => const OnboardingScreen()),
        GetPage(name: 'app_tutorial', page: ()=> const AppTutorialScreen())
      ],
      title: 'Fix Up',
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
    );
  }
}
