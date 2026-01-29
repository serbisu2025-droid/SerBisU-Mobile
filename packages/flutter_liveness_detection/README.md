# flutter_liveness_detection (local override)

Local copy of `flutter_liveness_detection` 0.0.6 with **shuffle disabled**.

The original package calls `widget.moments.shuffle()` in `initState`, so the face scan order was random each time. This override removes that call so the order is fixed: **Look Right → Look Left → Blink → Smile**.

Used via `dependency_overrides` in the root `pubspec.yaml`.
