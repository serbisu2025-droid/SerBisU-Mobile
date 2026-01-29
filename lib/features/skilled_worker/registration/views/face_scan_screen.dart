import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';
import 'package:flutter_liveness_detection/flutter_liveness_detection.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:io';
import '../controllers/registration_controller.dart';

class FaceScanScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const FaceScanScreen({
    super.key,
    required this.userData,
  });

  @override
  State<FaceScanScreen> createState() => _FaceScanScreenState();
}

class _FaceScanScreenState extends State<FaceScanScreen> {
  bool _isLoading = false;
  String? _capturedImagePath;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Face Verification',
          style: GoogleFonts.poppins(
            color: const Color(0xFF003B73),
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF003B73)),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    Text(
                      'Liveness Check',
                      style: GoogleFonts.poppins(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1E1E1E),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Description
                    Text(
                      'We need to verify that you\'re a real person. Follow the on-screen instructions to complete the liveness check.',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        color: Colors.grey[600],
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 32),

                    // Instructions Card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F9FC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: const Color(0xFFE6F0F7),
                          width: 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF003B73),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.info_outline,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                'Instructions',
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF003B73),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _buildInstruction(Icons.face, 'Look directly at the camera'),
                          _buildInstruction(Icons.screen_rotation, 'Look right, then left (in that order)'),
                          _buildInstruction(Icons.visibility, 'Blink your eyes when prompted'),
                          _buildInstruction(Icons.sentiment_satisfied_alt, 'Smile when asked'),
                          _buildInstruction(Icons.wb_sunny, 'Ensure good lighting'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),

                    // After liveness check: show processing message (no captured image)
                    if (_capturedImagePath != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF5F9FC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE6F0F7)),
                        ),
                        child: Column(
                          children: [
                            // TODO: Replace with custom animation when provided
                            const CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF003B73)),
                              strokeWidth: 2.5,
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'Processing your photo...',
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF003B73),
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Your image is being verified. Tap Continue when ready.',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                color: Colors.grey[600],
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.check_circle, color: Colors.green, size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  'Liveness check passed',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.green,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],

                    // Start/Retake/Continue Button
                    if (_capturedImagePath == null)
                      ElevatedButton(
                        onPressed: _startLivenessDetection,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF003B73),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 2,
                          minimumSize: const Size(double.infinity, 56),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.camera_alt),
                            const SizedBox(width: 12),
                            Text(
                              'Start Liveness Check',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      ElevatedButton(
                        onPressed: _uploadAndProceed,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF003B73),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 2,
                          minimumSize: const Size(double.infinity, 56),
                        ),
                        child: Text(
                          'Continue',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: _retakeLiveness,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF003B73),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          side: const BorderSide(
                            color: Color(0xFF003B73),
                            width: 2,
                          ),
                          minimumSize: const Size(double.infinity, 56),
                        ),
                        child: Text(
                          'Retake',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),

                    // Privacy Note
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.lock_outline,
                            size: 20,
                            color: Colors.grey[600],
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Your face data is securely encrypted and only used for identity verification.',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: Colors.grey[600],
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildInstruction(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              icon,
              size: 18,
              color: const Color(0xFF003B73),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[700],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _startLivenessDetection() async {
    try {
      // Navigate to liveness detection screen
      // Fixed order: Look Right → Look Left → Blink → Smile (do not shuffle)
      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => FlutterLivenessDetection(
            moments: [
              Moment.rightPose,  // 1. Look Right
              Moment.leftPose,   // 2. Look Left
              Moment.eyeblink,   // 3. Blink
              Moment.smile,      // 4. Smile
            ],
          ),
        ),
      );

      if (result != null) {
        // Liveness check passed, save the image
        setState(() {
          _capturedImagePath = result.path;
        });

        debugPrint('✅ Liveness check passed! Image path: ${result.path}');
      } else {
        // User cancelled or failed
        debugPrint('❌ Liveness check failed or cancelled');
        
        if (mounted) {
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
    } catch (e) {
      debugPrint('❌ Error during liveness detection: $e');
      
      if (mounted) {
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

  void _retakeLiveness() {
    setState(() {
      _capturedImagePath = null;
    });
  }

  Future<void> _uploadAndProceed() async {
    if (_capturedImagePath == null) return;

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('No authenticated user found');
      }

      // Upload to Firebase Storage
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final storageRef = FirebaseStorage.instance.ref().child(
          'skilled_worker/${user.uid}/verification/face_scan_$timestamp.jpg');

      await storageRef.putFile(File(_capturedImagePath!));
      final downloadUrl = await storageRef.getDownloadURL();

      debugPrint('✅ Face scan uploaded to: $downloadUrl');

      // Save to Registration Controller
      final registrationController = Get.find<RegistrationController>();
      registrationController.setFaceVerification(
        path: downloadUrl,
        verified: true,
      );

      // DEBUG: Print what's being passed
      debugPrint('═══════════════════════════════════════');
      debugPrint('📸 FACE SCAN - Data being passed:');
      debugPrint('   Image URL: $downloadUrl');
      debugPrint('   Verified: true');
      debugPrint('   UserData: ${registrationController.userData}');
      debugPrint('═══════════════════════════════════════');

      // Navigate to ID Type Selection (Step 6)
      await Get.toNamed('/registration/id-type');
    } catch (e) {
      debugPrint('❌ Error uploading face scan: $e');
      
      if (mounted) {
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
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
}
