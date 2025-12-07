import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Service to manage system UI mode consistently across the app
class UIModeService {
  // Singleton pattern
  static final UIModeService _instance = UIModeService._internal();
  factory UIModeService() => _instance;
  UIModeService._internal();
  
  // Track current UI mode to prevent unnecessary updates
  bool _isFullScreen = false;
  bool _isInitialized = false;

  /// Set the app to full screen mode with proper system UI handling
  void setFullScreenMode() {
    // Only update if not already in full screen mode
    if (_isFullScreen && _isInitialized) return;
    
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.edgeToEdge,
      overlays: [SystemUiOverlay.top],
    );
    
    // Set system UI overlay style to ensure proper visibility
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
    );
    
    _isFullScreen = true;
    _isInitialized = true;
  }

  /// Restore normal UI mode with all system overlays
  void setNormalMode() {
    // Only update if not already in normal mode
    if (!_isFullScreen && _isInitialized) return;
    
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.edgeToEdge,
      overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
    );
    
    // Set system UI overlay style for normal mode
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarDividerColor: Colors.grey,
      ),
    );
    
    _isFullScreen = false;
    _isInitialized = true;
  }

  /// Toggle between full screen and normal mode
  void toggleFullScreen(bool fullScreen) {
    if (fullScreen) {
      setFullScreenMode();
    } else {
      setNormalMode();
    }
  }

  /// Handle system UI visibility changes to prevent navbar cutoff
  /// This method is now optimized to prevent unnecessary updates
  void handleSystemUIChange() {
    // Only apply changes if we're in full screen mode and not already set
    if (_isFullScreen && _isInitialized) {
      // No need to update if already in the correct state
      return;
    }
    
    // Use edgeToEdge mode which properly handles system UI visibility
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.edgeToEdge,
      overlays: [SystemUiOverlay.top],
    );
    
    // Ensure proper styling
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.dark,
        systemNavigationBarDividerColor: Colors.transparent,
      ),
    );
    
    _isFullScreen = true;
    _isInitialized = true;
  }

  /// Prepare for app exit by restoring normal UI mode
  Future<void> prepareForExit() async {
    // Restore normal UI mode before exiting
    setNormalMode();
    
    // Add a small delay to ensure UI changes are applied
    await Future.delayed(const Duration(milliseconds: 200));
  }
} 