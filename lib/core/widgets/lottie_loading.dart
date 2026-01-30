import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';

import '../constants/app_animations.dart';

/// Reusable Lottie-based loading indicator for the app.
///
/// Uses the downloaded circular loader animation. Optionally show a message below.
/// Example:
///   LottieLoading()
///   LottieLoading(message: 'Submitting...', size: 120)
class LottieLoading extends StatelessWidget {
  const LottieLoading({
    super.key,
    this.message,
    this.submessage,
    this.size = 180,
    this.repeat = true,
  });

  /// Optional short message below the animation (e.g. "Submitting your booking...").
  final String? message;

  /// Optional secondary line (e.g. "Please wait a moment").
  final String? submessage;

  /// Width and height of the Lottie animation.
  final double size;

  /// Whether the animation loops (default true for loading).
  final bool repeat;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: Lottie.asset(
            AppAnimations.loadingAnimation,
            fit: BoxFit.contain,
            repeat: repeat,
          ),
        ),
        if (message != null && message!.isNotEmpty) ...[
          SizedBox(height: size * 0.12),
          Text(
            message!,
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: Colors.black87,
            ),
            textAlign: TextAlign.center,
          ),
        ],
        if (submessage != null && submessage!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            submessage!,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.black54,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}

/// Displays any Lottie animation by asset path.
///
/// Use [AppAnimations] paths or your own. Handy for success, empty state, error, etc.
/// Example:
///   AppLottie.asset(AppAnimations.circularLoader, width: 100, height: 100)
class AppLottie extends StatelessWidget {
  const AppLottie.asset(
    this.assetPath, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.repeat = true,
  });

  final String assetPath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final bool repeat;

  @override
  Widget build(BuildContext context) {
    return Lottie.asset(
      assetPath,
      width: width,
      height: height,
      fit: fit,
      repeat: repeat,
    );
  }
}
