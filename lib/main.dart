import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';
import 'package:serbisu/features/common/splash/splash_view.dart';
import 'package:serbisu/app/routes/app_pages.dart';
import 'package:serbisu/app/routes/app_routes.dart';
import 'firebase_options.dart';
import 'package:serbisu/core/services/notification_service.dart';
import 'package:serbisu/core/services/connectivity_service.dart';
import 'package:serbisu/core/utils/ui_mode_service.dart';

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
      title: 'SerBisU',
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
      // Use GetX routing
      initialRoute: AppPages.initial,
      getPages: AppPages.routes,
      // Fallback to splash screen if route not found
      unknownRoute: GetPage(
        name: '/not-found',
        page: () => const SplashScreen(),
      ),
    );
  }
}
