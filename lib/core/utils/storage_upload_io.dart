import 'dart:io';
import 'dart:typed_data';
import 'package:firebase_storage/firebase_storage.dart';

/// Uploads an image to Firebase Storage (mobile/desktop).
/// [source] is either a file path [String] or [Uint8List] bytes.
Future<void> uploadImageToStorage(Reference ref, dynamic source) async {
  if (source is Uint8List) {
    await ref.putData(source);
  } else {
    await ref.putFile(File(source as String));
  }
}
