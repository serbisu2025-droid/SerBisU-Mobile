import 'storage_upload_stub.dart'
    if (dart.library.io) 'storage_upload_io.dart'
    if (dart.library.html) 'storage_upload_web.dart' as impl;

import 'package:firebase_storage/firebase_storage.dart';

/// Platform-agnostic image upload to Firebase Storage.
/// [source] is a file path [String] on mobile/desktop, or [Uint8List] on web.
Future<void> uploadImageToStorage(Reference ref, dynamic source) async {
  await impl.uploadImageToStorage(ref, source);
}
