import 'package:flutter/material.dart';

class AppLifecycleObserver extends WidgetsBindingObserver {
  final Future<void> Function() onBackground;
  final Future<void> Function() onForeground;

  AppLifecycleObserver({
    required this.onBackground,
    required this.onForeground,
  });

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        onBackground();
        break;
      case AppLifecycleState.resumed:
        onForeground();
        break;
      default:
        break;
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppLifecycleObserver;
  }

  @override
  int get hashCode => 0; // Simple implementation for observer equality
} 