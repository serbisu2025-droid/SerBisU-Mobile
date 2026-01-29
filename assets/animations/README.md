# Lottie Animations (LottieFiles)

Place Lottie JSON files here for use in the app. They are loaded via `AppAnimations` and displayed with `LottieLoading` or `AppLottie`.

## Adding a new animation

1. Download the `.json` from [LottieFiles](https://lottiefiles.com/) and put it in this folder (e.g. `success.json`, `empty_state.json`).
2. Register the path in `lib/core/constants/app_animations.dart`:
   ```dart
   static const String success = '$animationsPath/success.json';
   ```
3. Use it in the app:
   ```dart
   import 'package:serbisu/core/widgets/lottie_loading.dart';
   import 'package:serbisu/core/constants/app_animations.dart';

   // Loading state (built-in circular loader + optional message)
   LottieLoading(message: 'Loading...')

   // Any asset by path
   AppLottie.asset(AppAnimations.success, width: 120, height: 120, repeat: false)
   ```

## Current animations

- **circular_loader.json** — Used for loading states (e.g. submitting booking). Path: `AppAnimations.circularLoader`.

No need to edit `pubspec.yaml` — the whole `assets/animations/` folder is included, so any new `.json` file here is picked up automatically.
