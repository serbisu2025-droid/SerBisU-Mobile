import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// A utility class to manage and display the registration progress for service providers
class RegistrationProgress {
  // Define steps for registration
  static const List<String> registrationSteps = [
    'Location',
    'Service Offers',
    'Working Hours',
    'Bio',
    'Skills',
    'Price Rate',
    'Document Upload',
    'Face Verification',
    'Phone Number',
    'OTP Verification',
  ];

  /// Get the step index for the given screen type
  static int getStepIndex(ServiceProviderRegistrationScreen screen) {
    switch (screen) {
      case ServiceProviderRegistrationScreen.location:
        return 0;
      case ServiceProviderRegistrationScreen.offerSelection:
        return 1;
      case ServiceProviderRegistrationScreen.workingHours:
        return 2;
      case ServiceProviderRegistrationScreen.bio:
        return 3;
      case ServiceProviderRegistrationScreen.skills:
        return 4;
      case ServiceProviderRegistrationScreen.priceRate:
        return 5;
      case ServiceProviderRegistrationScreen.documentUpload:
        return 6;
      case ServiceProviderRegistrationScreen.faceScan:
        return 7;
      case ServiceProviderRegistrationScreen.phone:
        return 8;
      case ServiceProviderRegistrationScreen.otp:
        return 9;
      case ServiceProviderRegistrationScreen.summary:
        // Summary is not shown in the progress steps
        return 9;
      default:
        return 0;
    }
  }

  /// Calculate progress percentage
  static double calculateProgress(
      ServiceProviderRegistrationScreen currentScreen) {
    final stepIndex = getStepIndex(currentScreen);
    final totalSteps = registrationSteps.length;
    return (stepIndex + 1) / totalSteps;
  }

  /// Build a progress indicator widget for the registration process
  static Widget buildProgressIndicator(
      ServiceProviderRegistrationScreen currentScreen,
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
              currentScreen == ServiceProviderRegistrationScreen.summary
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

/// Enum representing the different screens in the service provider registration flow
enum ServiceProviderRegistrationScreen {
  location,
  offerSelection,
  workingHours,
  bio,
  skills,
  priceRate,
  documentUpload,
  faceScan,
  phone,
  otp,
  summary,
  // Kept for compatibility but unused
  serviceType,
  businessInfo
}
