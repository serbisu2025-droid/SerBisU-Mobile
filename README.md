# HomeMaster

A home service booking application that connects homeowners with service providers.

## Features

- User authentication (homeowner and service provider roles)
- Service browsing and booking
- Real-time chat between homeowners and service providers
- Service provider profile and portfolio management
- Booking management and tracking
- Notifications for booking updates

## System UI Mode Handling

The application uses a fullscreen mode that shows only the top status bar. To ensure consistent behavior across the app:

### Using UI Mode Service

```dart
import 'package:homemaster/utils/ui_mode_service.dart';

// Set fullscreen mode (showing only top status bar)
UIModeService().setFullScreenMode();

// Restore normal mode (showing both top and bottom system UI)
UIModeService().setNormalMode();

// Toggle between modes
UIModeService().toggleFullScreen(true); // for fullscreen
UIModeService().toggleFullScreen(false); // for normal mode
```

### Consistent Back Button Behavior

To ensure consistent behavior between hardware back button and app bar back button:

#### 1. Use ConsistentBackButton in AppBar

```dart
import 'package:homemaster/utils/back_button_handler.dart';

Scaffold(
  appBar: AppBar(
    leading: ConsistentBackButton(),
    title: Text('Screen Title'),
  ),
  body: YourWidget(),
);
```

#### 2. Wrap Scaffold with BackButtonHandler

```dart
// Option 1: Using BackButtonHandler directly
BackButtonHandler(
  child: Scaffold(
    appBar: AppBar(title: Text('Screen Title')),
    body: YourWidget(),
  ),
);

// Option 2: Using the extension method
Scaffold(
  appBar: AppBar(title: Text('Screen Title')),
  body: YourWidget(),
).withConsistentBackButton();
```

### Using BaseScreen for Consistent UI

For the most consistent experience, extend the BaseScreen class for your screens:

```dart
import 'package:homemaster/utils/base_screen.dart';

class MyScreen extends BaseScreen {
  const MyScreen({super.key});

  @override
  State<MyScreen> createState() => _MyScreenState();
}

class _MyScreenState extends BaseScreenState<MyScreen> {
  @override
  String get appBarTitle => 'My Screen Title';

  @override
  Widget buildBody(BuildContext context) {
    return Center(
      child: Text('My Screen Content'),
    );
  }
}
```

#### Using FullscreenModeMixin

For screens where you can't extend BaseScreen, use the FullscreenModeMixin:

```dart
import 'package:homemaster/utils/base_screen.dart';

class MyCustomScreen extends StatefulWidget {
  const MyCustomScreen({super.key});

  @override
  State<MyCustomScreen> createState() => _MyCustomScreenState();
}

class _MyCustomScreenState extends State<MyCustomScreen> with FullscreenModeMixin {
  @override
  Widget build(BuildContext context) {
    // super.build(context) is called by the mixin to ensure fullscreen mode
    return Scaffold(
      appBar: AppBar(title: Text('Custom Screen')),
      body: Center(child: Text('Content')),
    );
  }
}
```

#### Using FullscreenScaffold Extension

For quick implementation on existing screens:

```dart
import 'package:homemaster/utils/base_screen.dart';

@override
Widget build(BuildContext context) {
  return Scaffold(
    appBar: AppBar(title: Text('My Screen')),
    body: Center(child: Text('Content')),
  ).withFullscreenMode();
}
```

## Getting Started

1. Clone the repository
2. Run `flutter pub get` to install dependencies
3. Configure Firebase using your own firebase_options.dart
4. Run the app with `flutter run`

## Dependencies

- Flutter SDK
- Firebase (Auth, Firestore, Storage, Messaging)
- Google Maps API
- Various Flutter packages (see pubspec.yaml for details)

## License

This project is proprietary and not open for redistribution or use without explicit permission.
