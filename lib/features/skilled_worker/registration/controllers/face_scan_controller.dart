import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:serbisu/core/utils/storage_upload.dart';
import 'package:serbisu/core/widgets/web_camera_capture_screen.dart';
import 'package:serbisu/features/skilled_worker/registration/controllers/registration_controller.dart';

// Liveness detection is mobile-only; on web we use image_picker.
import 'package:flutter_liveness_detection/flutter_liveness_detection.dart'
    if (dart.library.html) 'face_scan_controller_web_stub.dart' as liveness;

/// GetX controller for the Face Scan (liveness) step of skilled worker registration.
/// On web, uses image picker instead of native liveness detection.
class FaceScanController extends GetxController {
  final isLoading = false.obs;
  final capturedImagePath = Rx<String?>(null);

  /// On web, we store image bytes instead of a file path.
  final capturedImageBytes = Rx<Uint8List?>(null);

  /// True when we have a captured image (path on mobile, bytes on web).
  bool get hasCaptured =>
      capturedImagePath.value != null || capturedImageBytes.value != null;

  /// Start liveness detection (mobile) or pick/capture image (web).
  Future<void> startLivenessDetection(BuildContext context) async {
    try {
      if (kIsWeb) {
        await _pickImageForWeb(context);
        return;
      }
      await _startLivenessDetectionMobile(context);
    } catch (e) {
      debugPrint('❌ Error during liveness detection: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error during liveness check: ${e.toString()}',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.red[700],
          ),
        );
      }
    }
  }

  /// Web: use camera package (live preview) or file_picker to capture/pick a selfie.
  /// Avoids image_picker camera which often gets stuck on web (getUserMedia issues).
  Future<void> _pickImageForWeb(BuildContext context) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Face verification', style: GoogleFonts.poppins()),
        content: Text(
          'Take a selfie with your camera or upload an existing photo from your device.',
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'camera'),
            child: Text('Take Photo', style: GoogleFonts.poppins()),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'upload'),
            child: Text('Upload Photo', style: GoogleFonts.poppins()),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: GoogleFonts.poppins()),
          ),
        ],
      ),
    );
    if (choice == null || !context.mounted) return;

    Uint8List? bytes;

    if (choice == 'camera') {
      // Use camera package - shows live preview, more reliable than image_picker on web
      final file = await Navigator.push<dynamic>(
        context,
        MaterialPageRoute<void>(
          builder: (context) => const WebCameraCaptureScreen(
            title: 'Face Verification',
            instruction:
                'Position your face in the frame and tap the button to capture',
            preferredLensDirection: CameraLensDirection.front,
          ),
        ),
      );
      if (file != null) {
        bytes = await (file as dynamic).readAsBytes();
      }
    } else {
      // Use file_picker - more reliable than image_picker on web
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
        allowMultiple: false,
      );
      if (result != null &&
          result.files.isNotEmpty &&
          result.files.single.bytes != null) {
        bytes = result.files.single.bytes;
      }
    }

    if (bytes != null && context.mounted) {
      capturedImageBytes.value = bytes;
      capturedImagePath.value = null;
      debugPrint('✅ Web: selfie captured (${bytes.length} bytes)');
    }
  }

  /// Mobile: use native liveness detection.
  Future<void> _startLivenessDetectionMobile(BuildContext context) async {
    final result = await Navigator.push<dynamic>(
      context,
      MaterialPageRoute<void>(
        builder: (context) => liveness.FlutterLivenessDetection(
          moments: [
            liveness.Moment.rightPose,
            liveness.Moment.leftPose,
            liveness.Moment.eyeblink,
            liveness.Moment.smile,
          ],
        ),
      ),
    );

    if (result != null) {
      final path = (result as dynamic).path as String?;
      if (path != null) {
        capturedImagePath.value = path;
        capturedImageBytes.value = null;
        debugPrint('✅ Liveness check passed! Image path: $path');
      } else {
        _showLivenessFailedSnackbar(context);
      }
    } else {
      debugPrint('❌ Liveness check failed or cancelled');
      _showLivenessFailedSnackbar(context);
    }
  }

  void _showLivenessFailedSnackbar(BuildContext context) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Liveness check failed. Please try again.',
            style: GoogleFonts.poppins(),
          ),
          backgroundColor: Colors.orange[700],
        ),
      );
    }
  }

  void retakeLiveness() {
    capturedImagePath.value = null;
    capturedImageBytes.value = null;
  }

  /// Upload captured image to Storage, update [RegistrationController], then navigate to id-type.
  Future<void> uploadAndProceed(BuildContext context) async {
    final path = capturedImagePath.value;
    final bytes = capturedImageBytes.value;
    if (path == null && bytes == null) return;

    isLoading.value = true;
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('No authenticated user found');
      }

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final storageRef = FirebaseStorage.instance.ref().child(
            'skilled_worker/${user.uid}/verification/face_scan_$timestamp.jpg',
          );

      if (bytes != null) {
        await uploadImageToStorage(storageRef, bytes);
      } else {
        await uploadImageToStorage(storageRef, path!);
      }

      final downloadUrl = await storageRef.getDownloadURL();

      debugPrint('✅ Face scan uploaded to: $downloadUrl');

      final registrationController = Get.find<RegistrationController>();
      registrationController.setFaceVerification(
        path: downloadUrl,
        verified: true,
      );

      debugPrint('═══════════════════════════════════════');
      debugPrint('📸 FACE SCAN - Data being passed:');
      debugPrint('   Image URL: $downloadUrl');
      debugPrint('   Verified: true');
      debugPrint('   UserData: ${registrationController.userData}');
      debugPrint('═══════════════════════════════════════');

      await Get.toNamed('/registration/id-type');
    } catch (e) {
      debugPrint('❌ Error uploading face scan: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to upload face scan. Please try again.',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.red[700],
          ),
        );
      }
    } finally {
      isLoading.value = false;
    }
  }
}
