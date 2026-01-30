import 'package:get/get.dart';

/// GetX controller for document scanner UI state, notably the flip-ID animation overlay.
class DocumentScannerController extends GetxController {
  /// Whether to show the "flip your ID" Lottie overlay (after front scan, before back scan).
  final showFlipIdAnimation = false.obs;

  /// True when scanning the front side; false when scanning the back.
  final isScanningFront = true.obs;

  /// Show the flip-ID overlay, then after [duration] hide it and switch to back-scan mode.
  Future<void> showFlipThenSwitchToBack({
    Duration duration = const Duration(milliseconds: 2500),
  }) async {
    showFlipIdAnimation.value = true;
    await Future.delayed(duration);
    showFlipIdAnimation.value = false;
    isScanningFront.value = false;
  }

  /// Reset to front-scan state (e.g. after validation failure or retry).
  void resetToFrontScan() {
    showFlipIdAnimation.value = false;
    isScanningFront.value = true;
  }
}
