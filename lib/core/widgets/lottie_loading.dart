import 'package:flutter/material.dart';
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
    this.color,
  });

  /// Optional short message below the animation (e.g. "Submitting your booking...").
  final String? message;

  /// Optional secondary line (e.g. "Please wait a moment").
  final String? submessage;

  /// Width and height of the loading indicator container.
  final double size;

  /// Unused now that we use CircularProgressIndicator, but kept for compatibility.
  final bool repeat;

  /// Color of the circular loading spinner.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        SizedBox(
          width: size * 0.4, // Making the spinner smaller than the original Lottie size
          height: size * 0.4,
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(color ?? const Color(0xFF003B73)),
            strokeWidth: 3,
          ),
        ),
        if (message != null && message!.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            message!,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1A1A1A),
              fontSize: 16,
            ),
            textAlign: TextAlign.center,
          ),
        ],
        if (submessage != null && submessage!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            submessage!,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Colors.grey[600],
              fontSize: 14,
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
    this.color,
  });

  final String assetPath;
  final double? width;
  final double? height;
  final BoxFit fit;
  final bool repeat;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    // If it's the loading animation, show a CircularProgressIndicator instead
    if (assetPath == AppAnimations.loadingAnimation) {
      return SizedBox(
        width: width ?? 24,
        height: height ?? 24,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation<Color>(
            color ?? 
            (Theme.of(context).primaryColor == Colors.white 
                ? Colors.white 
                : const Color(0xFF003B73)),
          ),
        ),
      );
    }

    return Lottie.asset(
      assetPath,
      width: width,
      height: height,
      fit: fit,
      repeat: repeat,
    );
  }
}
