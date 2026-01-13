import 'package:flutter/material.dart';
import 'ui_mode_service.dart';
import 'back_button_handler.dart';

/// A base screen class that ensures consistent fullscreen behavior
/// across all screens in the app.
abstract class BaseScreen extends StatefulWidget {
  const BaseScreen({super.key});
}

/// Base state class that handles fullscreen mode consistently
abstract class BaseScreenState<T extends BaseScreen> extends State<T> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    
    // Ensure fullscreen mode is set
    UIModeService().setFullScreenMode();
  }
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Ensure fullscreen mode is maintained when dependencies change
    UIModeService().setFullScreenMode();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // Ensure fullscreen mode when app is resumed
      UIModeService().setFullScreenMode();
    }
  }
  
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  
  /// Builds the app bar for the screen
  PreferredSizeWidget buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      leading: ConsistentBackButton(),
      title: Text(
        appBarTitle,
        style: const TextStyle(
          color: Colors.black,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
  
  /// The title to display in the app bar
  String get appBarTitle;
  
  /// Builds the body of the screen
  Widget buildBody(BuildContext context);
  
  @override
  Widget build(BuildContext context) {
    // Ensure fullscreen mode is set when building the widget
    UIModeService().setFullScreenMode();
    
    return BackButtonHandler(
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: buildAppBar(),
        body: buildBody(context),
      ),
    );
  }
}

/// A mixin that can be added to any StatefulWidget to ensure fullscreen mode
mixin FullscreenModeMixin<T extends StatefulWidget> on State<T> {
  @override
  void initState() {
    super.initState();
    UIModeService().setFullScreenMode();
  }
  
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    UIModeService().setFullScreenMode();
  }
  
  @override
  Widget build(BuildContext context) {
    UIModeService().setFullScreenMode();
    return super.build(context);
  }
}

/// Extension method to wrap any scaffold with fullscreen handling
extension FullscreenScaffold on Scaffold {
  Widget withFullscreenMode() {
    return BackButtonHandler(
      child: Builder(
        builder: (context) {
          UIModeService().setFullScreenMode();
          return this;
        },
      ),
    );
  }
} 