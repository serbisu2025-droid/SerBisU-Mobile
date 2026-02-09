import 'dart:typed_data';
import 'package:firebase_storage/firebase_storage.dart';

/// Uploads image bytes to Firebase Storage (web).
Future<void> uploadImageToStorage(Reference ref, dynamic source) async {
  final bytes = source as Uint8List;
  await ref.putData(bytes);
}
