import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:serbisu/features/common/onboarding/views/onboarding_view.dart';
import 'package:serbisu/core/services/auth_service.dart';
import 'package:serbisu/features/homeowner/dashboard/views/dashboard_view.dart';
import 'package:serbisu/features/skilled_worker/dashboard/views/dashboard_view.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late AnimationController _logoController;
  late Animation<double> _logoScaleAnimation;
  late Animation<double> _logoOpacityAnimation;
  final AudioPlayer _audioPlayer = AudioPlayer();
  final AuthService _authService = AuthService();

  Future<void> _playSound() async {
    try {
      await _audioPlayer.play(AssetSource('sounds/splash_sound2.mp3'));
    } catch (e) {
      debugPrint("Error playing sound: $e");
    }
  }

  Future<void> _checkAuthAndNavigate() async {
    final Duration splashDuration = const Duration(seconds: 2);

    // Start the animation
    _logoController.forward();

    // Delay to show splash screen
    await Future.delayed(splashDuration);

    if (_authService.isUserLoggedIn()) {
      final userRole = await _authService.getUserRole();

      if (userRole == 'homeowner') {
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const HomeDashboard()),
          );
        }
      } else if (userRole == 'skilled_worker') {
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
                builder: (context) => const SkilledWorkerDashboard()),
          );
        }
      } else {
        // User logged in but no role assigned, continue to onboarding
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const OnboardingScreen()),
          );
        }
      }
    } else {
      // No user logged in, continue to onboarding
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const OnboardingScreen()),
        );
      }
    }
  }

  @override
  void initState() {
    super.initState();

    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _logoScaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.2)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 60,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.2, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 40,
      ),
    ]).animate(_logoController);

    _logoOpacityAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _logoController,
      curve: const Interval(0.0, 0.6, curve: Curves.easeIn),
    ));

    // Initialize audio and play sound
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _playSound();
      await _checkAuthAndNavigate();
    });
  }

  @override
  void dispose() {
    _logoController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: AnimatedBuilder(
          animation: _logoController,
          builder: (context, child) {
            return Opacity(
              opacity: _logoOpacityAnimation.value,
              child: Transform.scale(
                scale: _logoScaleAnimation.value,
                child: Image.asset(
                  'assets/SerBisU.png',
                  width: 280,
                  height: 280,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
