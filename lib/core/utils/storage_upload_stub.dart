import 'package:firebase_storage/firebase_storage.dart';

/// Stub for platforms where neither dart:io nor dart:html is available.
Future<void> uploadImageToStorage(Reference ref, dynamic source) async {
  throw UnsupportedError(
      'uploadImageToStorage is not supported on this platform');
}
