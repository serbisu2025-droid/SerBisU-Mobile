import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// A utility class to manage and display the registration progress for service providers
class RegistrationProgress {
  // Define all steps in the service provider registration process for business type
  static const List<String> businessRegistrationSteps = [
    'Service Type',
    'Location',
    'Business Info',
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
  
  // Define steps for freelancer registration (without Business Info)
  static const List<String> freelancerRegistrationSteps = [
    'Service Type',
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
  static int getStepIndex(ServiceProviderRegistrationScreen screen, bool isFreelancer) {
    if (isFreelancer) {
      switch (screen) {
        case ServiceProviderRegistrationScreen.serviceType:
          return 0;
        case ServiceProviderRegistrationScreen.location:
          return 1;
        case ServiceProviderRegistrationScreen.offerSelection:
          return 2;
        case ServiceProviderRegistrationScreen.workingHours:
          return 3;
        case ServiceProviderRegistrationScreen.bio:
          return 4;
        case ServiceProviderRegistrationScreen.skills:
          return 5;
        case ServiceProviderRegistrationScreen.priceRate:
          return 6;
        case ServiceProviderRegistrationScreen.documentUpload:
          return 7;
        case ServiceProviderRegistrationScreen.faceScan:
          return 8;
        case ServiceProviderRegistrationScreen.phone:
          return 9;
        case ServiceProviderRegistrationScreen.otp:
          return 10;
        case ServiceProviderRegistrationScreen.summary:
          // Summary is not shown in the progress steps
          return 10;
        default:
          // For businessInfo, we'll never reach this in freelancer flow
          return 0;
      }
    } else {
      switch (screen) {
        case ServiceProviderRegistrationScreen.serviceType:
          return 0;
        case ServiceProviderRegistrationScreen.location:
          return 1;
        case ServiceProviderRegistrationScreen.businessInfo:
          return 2;
        case ServiceProviderRegistrationScreen.offerSelection:
          return 3;
        case ServiceProviderRegistrationScreen.workingHours:
          return 4;
        case ServiceProviderRegistrationScreen.bio:
          return 5;
        case ServiceProviderRegistrationScreen.skills:
          return 6;
        case ServiceProviderRegistrationScreen.priceRate:
          return 7;
        case ServiceProviderRegistrationScreen.documentUpload:
          return 8;
        case ServiceProviderRegistrationScreen.faceScan:
          return 9;
        case ServiceProviderRegistrationScreen.phone:
          return 10;
        case ServiceProviderRegistrationScreen.otp:
          return 11;
        case ServiceProviderRegistrationScreen.summary:
          // Summary is not shown in the progress steps
          return 11;
      }
    }
  }

  /// Calculate progress percentage
  static double calculateProgress(ServiceProviderRegistrationScreen currentScreen, bool isFreelancer) {
    final stepIndex = getStepIndex(currentScreen, isFreelancer);
    final totalSteps = isFreelancer ? freelancerRegistrationSteps.length : businessRegistrationSteps.length;
    return (stepIndex + 1) / totalSteps;
  }

  /// Build a progress indicator widget for the registration process
  static Widget buildProgressIndicator(ServiceProviderRegistrationScreen currentScreen, {bool? isFreelancer}) {
    // Determine if user is freelancer from context or parameter
    final isFreelancerUser = isFreelancer ?? false;
    
    final steps = isFreelancerUser ? freelancerRegistrationSteps : businessRegistrationSteps;
    final currentStep = getStepIndex(currentScreen, isFreelancerUser) + 1;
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
                    value: calculateProgress(currentScreen, isFreelancerUser),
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
                  : steps[getStepIndex(currentScreen, isFreelancerUser) % steps.length],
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
  serviceType,
  location,
  businessInfo,
  offerSelection,
  workingHours,
  bio,
  skills,
  priceRate,
  documentUpload,
  faceScan,
  phone,
  otp,
  summary
} 