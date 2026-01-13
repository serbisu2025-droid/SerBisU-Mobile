import 'package:flutter/material.dart';
import 'package:serbisu/core/utils/ui_mode_service.dart';

/// A widget that ensures consistent behavior between hardware back button
/// and app bar back button presses
class ConsistentBackButton extends StatelessWidget {
  final Color? color;
  final VoidCallback? onPressed;

  const ConsistentBackButton({
    super.key,
    this.color,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return BackButton(
      color: color,
      onPressed: () {
        // Ensure UI mode is maintained when using app bar back button
        UIModeService().setFullScreenMode();

        if (onPressed != null) {
          onPressed!();
        } else {
          Navigator.maybePop(context);
        }
      },
    );
  }
}

/// A widget that wraps its child with a WillPopScope to handle hardware back button presses
class BackButtonHandler extends StatelessWidget {
  final Widget child;
  final bool handleBackButton;
  final Future<bool> Function()? onWillPop;

  const BackButtonHandler({
    super.key,
    required this.child,
    this.handleBackButton = true,
    this.onWillPop,
  });

  @override
  Widget build(BuildContext context) {
    if (!handleBackButton) {
      return child;
    }

    // ignore: deprecated_member_use
    return WillPopScope(
      onWillPop: onWillPop ??
          () async {
            // Ensure UI mode is maintained when using hardware back button
            UIModeService().setFullScreenMode();
            return true;
          },
      child: child,
    );
  }
}

/// Extension method to easily wrap a Scaffold with back button handling
extension BackButtonScaffold on Scaffold {
  Widget withConsistentBackButton({bool handleBackButton = true}) {
    return BackButtonHandler(
      handleBackButton: handleBackButton,
      child: this,
    );
  }
}
