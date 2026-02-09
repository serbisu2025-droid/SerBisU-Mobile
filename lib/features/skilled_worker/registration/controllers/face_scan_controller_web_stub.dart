import 'package:flutter/material.dart';

/// Stub for web: liveness detection is mobile-only; this is never shown.
enum Moment { eyeblink, smile, leftPose, rightPose }

/// Placeholder widget for web build; face capture uses image_picker instead.
class FlutterLivenessDetection extends StatelessWidget {
  const FlutterLivenessDetection({super.key, required this.moments});
  final List<Moment> moments;

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
