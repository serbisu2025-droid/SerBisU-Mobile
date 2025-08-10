import 'package:flutter/services.dart';

/// Service to manage system UI mode consistently across the app
class UIModeService {
  // Singleton pattern
  static final UIModeService _instance = UIModeService._internal();
  factory UIModeService() => _instance;
  UIModeService._internal();

  /// Set the app to full screen mode (showing only top status bar)
  void setFullScreenMode() {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: [SystemUiOverlay.top],
    );
  }

  /// Restore normal UI mode with all system overlays
  void setNormalMode() {
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
    );
  }

  /// Toggle between full screen and normal mode
  void toggleFullScreen(bool fullScreen) {
    if (fullScreen) {
      setFullScreenMode();
    } else {
      setNormalMode();
    }
  }
} 