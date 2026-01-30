/// Central paths for Lottie animations (LottieFiles JSON assets).
///
/// Add new downloaded animations under [assets/animations/] and register
/// them here. Then use [AppLottie] or [LottieLoading] to display them.
class AppAnimations {
  AppAnimations._();

  /// Base path for Lottie JSON files. Put all LottieFiles downloads here.
  static const String animationsPath = 'assets/animations';

  /// Loading / spinner — use for loading states, submitting, etc.
  static const String circularBookingLoader = '$animationsPath/circular_booking_loader.json';
  static const String loadingAnimation = '$animationsPath/loading_animation.json';

  /// Splash / intro animation (root assets).
  static const String splash = 'assets/splash.json';

  /// Add more as you download from LottieFiles, e.g.:
  /// static const String success = '$animationsPath/success.json';
  /// static const String empty = '$animationsPath/empty_state.json';
  /// static const String error = '$animationsPath/error.json';
}
