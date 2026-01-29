import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// A utility class to manage and display the registration progress for skilled workers
class RegistrationProgress {
  // Define steps for NEW registration order
  static const List<String> registrationSteps = [
    'Phone Verification',     // Step 1
    'OTP Verification',       // Step 2
    'Personal Information',   // Step 3
    'Location',               // Step 4
    'Face Scan',              // Step 5
    'ID Type Selection',      // Step 6
    'ID Verification',        // Step 7
    'Service Offers',         // Step 8
    'Skills',                 // Step 9
    'Working Hours',          // Step 10
    'Price Rate',             // Step 11
  ];

  /// Get the step index for the given screen type
  static int getStepIndex(SkilledWorkerRegistrationScreen screen) {
    switch (screen) {
      case SkilledWorkerRegistrationScreen.phone:
        return 0;
      case SkilledWorkerRegistrationScreen.otp:
        return 1;
      case SkilledWorkerRegistrationScreen.personalInfo:
        return 2;
      case SkilledWorkerRegistrationScreen.location:
        return 3;
      case SkilledWorkerRegistrationScreen.faceScan:
        return 4;
      case SkilledWorkerRegistrationScreen.idTypeSelection:
        return 5;
      case SkilledWorkerRegistrationScreen.documentUpload:
        return 6;
      case SkilledWorkerRegistrationScreen.offerSelection:
        return 7;
      case SkilledWorkerRegistrationScreen.skills:
        return 8;
      case SkilledWorkerRegistrationScreen.workingHours:
        return 9;
      case SkilledWorkerRegistrationScreen.priceRate:
        return 10;
      case SkilledWorkerRegistrationScreen.summary:
        // Summary is not shown in the progress steps
        return 10;
      // Legacy/deprecated screens
      case SkilledWorkerRegistrationScreen.bio:
        return 2; // Map to personalInfo
      case SkilledWorkerRegistrationScreen.businessInfo:
      case SkilledWorkerRegistrationScreen.serviceType:
        return 10;
    }
  }

  /// Calculate progress percentage
  static double calculateProgress(
      SkilledWorkerRegistrationScreen currentScreen) {
    final stepIndex = getStepIndex(currentScreen);
    final totalSteps = registrationSteps.length;
    return (stepIndex + 1) / totalSteps;
  }

  /// Build a progress indicator widget for the registration process
  static Widget buildProgressIndicator(
      SkilledWorkerRegistrationScreen currentScreen,
      {bool? isFreelancer}) {
    final steps = registrationSteps;
    final currentStep = getStepIndex(currentScreen) + 1;
    final totalSteps = steps.length;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: calculateProgress(currentScreen),
                    backgroundColor: Colors.grey[200],
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFF003B73),
                    ),
                    minHeight: 8,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Text(
                'Step $currentStep/$totalSteps',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: const Color(0xFF003B73),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              // For summary, show the last step label
              currentScreen == SkilledWorkerRegistrationScreen.summary
                  ? steps.last
                  : steps[getStepIndex(currentScreen) % steps.length],
              style: GoogleFonts.poppins(
                fontSize: 12,
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Enum representing the different screens in the skilled worker registration flow
enum SkilledWorkerRegistrationScreen {
  phone,              // Step 1
  otp,                // Step 2
  personalInfo,       // Step 3 (NEW - combines bio + personal details)
  location,           // Step 4
  faceScan,           // Step 5
  idTypeSelection,    // Step 6 (NEW)
  documentUpload,     // Step 7
  offerSelection,     // Step 8
  skills,             // Step 9
  workingHours,       // Step 10
  priceRate,          // Step 11
  summary,            // Final submission screen
  
  // Legacy/deprecated (for backward compatibility)
  bio,
  businessInfo,
  serviceType,
}
