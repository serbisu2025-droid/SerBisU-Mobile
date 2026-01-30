import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_liveness_detection/flutter_liveness_detection.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:serbisu/features/skilled_worker/registration/controllers/registration_controller.dart';

/// GetX controller for the Face Scan (liveness) step of skilled worker registration.
class FaceScanController extends GetxController {
  final isLoading = false.obs;
  final capturedImagePath = Rx<String?>(null);

  /// Start liveness detection; on success updates [capturedImagePath].
  Future<void> startLivenessDetection(BuildContext context) async {
    try {
      final result = await Navigator.push<dynamic>(
        context,
        MaterialPageRoute<void>(
          builder: (context) => FlutterLivenessDetection(
            moments: [
              Moment.rightPose,
              Moment.leftPose,
              Moment.eyeblink,
              Moment.smile,
            ],
          ),
        ),
      );

      if (result != null) {
        final path = (result as dynamic).path as String?;
        if (path != null) {
          capturedImagePath.value = path;
          debugPrint('✅ Liveness check passed! Image path: $path');
        } else {
          _showLivenessFailedSnackbar(context);
        }
      } else {
        debugPrint('❌ Liveness check failed or cancelled');
        _showLivenessFailedSnackbar(context);
      }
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
  }

  /// Upload captured image to Storage, update [RegistrationController], then navigate to id-type.
  Future<void> uploadAndProceed(BuildContext context) async {
    final path = capturedImagePath.value;
    if (path == null) return;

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

      await storageRef.putFile(File(path));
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
