import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Base controller that manages the shared registration data across all steps
class RegistrationController extends GetxController {
  // Observable map to store all registration data
  final userData = <String, dynamic>{
    'personalInfo': {},
    'serviceInfo': {
      'serviceType': 'Skilled Worker',
      'workerType': 'Freelancer',
    },
    'verificationData': {},
    'availability': {},
  }.obs;

  // Individual observable fields for easier access
  final phoneNumber = ''.obs;
  final otpVerified = false.obs;
  final fullName = ''.obs;
  final dateOfBirth = Rx<DateTime?>(null);
  final gender = ''.obs;
  final bio = ''.obs;
  final location = Rx<Map<String, dynamic>?>(null);
  final coordinates = Rx<GeoPoint?>(null);
  final faceVerified = false.obs;
  final faceScanPath = ''.obs;
  final selectedIdType = ''.obs;
  final idFrontPath = ''.obs;
  final idBackPath = ''.obs;
  final brgyClearancePath = ''.obs;
  final resumePath = ''.obs;
  final tesdaCertPath = ''.obs;
  final proofOfWorkPaths = <String>[].obs;
  final selectedServices = <String>[].obs;
  final selectedSkills = <String>[].obs;
  final workingHours = <String, dynamic>{}.obs;
  final workingDays = <String>[].obs;
  final servicePricing = <String, Map<String, dynamic>>{}.obs;
  final experience = ''.obs;
  final serviceArea = ''.obs;

  @override
  void onInit() {
    super.onInit();
    // Initialize with default data structure
    _initializeUserData();
  }

  void _initializeUserData() {
    userData.value = {
      'personalInfo': {},
      'serviceInfo': {
        'serviceType': 'Skilled Worker',
        'workerType': 'Freelancer',
      },
      'verificationData': {},
      'availability': {},
    };
  }

  /// Update phone number
  void setPhoneNumber(String phone) {
    phoneNumber.value = phone;
    userData['personalInfo']['mobileNumber'] = phone;
    userData.refresh();
  }

  /// Mark OTP as verified
  void setOtpVerified(bool verified) {
    otpVerified.value = verified;
    userData['otpVerified'] = verified;
    userData.refresh();
  }

  /// Update personal information
  void setPersonalInfo({
    String? name,
    DateTime? dob,
    int? age,
    String? gender,
    String? employmentStatus,
    String? bioText,
  }) {
    if (name != null) {
      fullName.value = name;
      userData['personalInfo']['fullName'] = name;
    }
    if (dob != null) {
      dateOfBirth.value = dob;
      userData['personalInfo']['dateOfBirth'] = dob.toIso8601String();
    }
    if (age != null) {
      userData['personalInfo']['age'] = age;
    }
    if (gender != null) {
      this.gender.value = gender;
      userData['personalInfo']['gender'] = gender;
    }
    if (employmentStatus != null) {
      userData['personalInfo']['employmentStatus'] = employmentStatus;
    }
    if (bioText != null) {
      bio.value = bioText;
      userData['serviceInfo']['bio'] = bioText;
    }
    userData.refresh();
  }

  /// Update location information
  void setLocation({
    required double lat,
    required double lng,
    required String address,
  }) {
    location.value = {
      'lat': lat,
      'lng': lng,
      'address': address,
    };
    coordinates.value = GeoPoint(lat, lng);
    userData['location'] = location.value;
    userData['coordinates'] = coordinates.value;
    userData.refresh();
  }

  /// Update face verification
  void setFaceVerification({
    required String path,
    required bool verified,
  }) {
    faceScanPath.value = path;
    faceVerified.value = verified;
    userData['faceScanPath'] = path;
    userData['faceVerified'] = verified;
    userData.refresh();
  }

  /// Set selected ID type
  void setIdType(String idType) {
    selectedIdType.value = idType;
    userData['verificationData']['selectedIdType'] = idType;
    userData.refresh();
  }

  /// Update document paths
  void setDocuments({
    String? idFront,
    String? idBack,
    String? brgyClearance,
    String? resume,
    String? tesdaCert,
    List<String>? proofOfWork,
  }) {
    if (idFront != null) {
      idFrontPath.value = idFront;
      userData['idFrontPath'] = idFront;
    }
    if (idBack != null) {
      idBackPath.value = idBack;
      userData['idBackPath'] = idBack;
    }
    if (brgyClearance != null) {
      brgyClearancePath.value = brgyClearance;
      userData['brgyClearancePath'] = brgyClearance;
    }
    if (resume != null) {
      resumePath.value = resume;
      userData['resumePath'] = resume;
    }
    if (tesdaCert != null) {
      tesdaCertPath.value = tesdaCert;
      userData['tesdaCertPath'] = tesdaCert;
    }
    if (proofOfWork != null) {
      proofOfWorkPaths.value = proofOfWork;
      userData['proofOfWorkPaths'] = proofOfWork;
    }
    userData.refresh();
  }

  /// Update service information
  void setServices(List<String> services) {
    selectedServices.value = services;
    userData['services'] = services;
    userData.refresh();
  }

  /// Update skills
  void setSkills(List<String> skills) {
    selectedSkills.value = skills;
    userData['skills'] = skills;
    userData.refresh();
  }

  /// Update working hours
  void setWorkingHours({
    required Map<String, dynamic> hours,
    required List<String> days,
    String? experienceLevel,
  }) {
    workingHours.value = hours;
    workingDays.value = days;
    
    // Ensure serviceInfo exists as a map
    if (userData['serviceInfo'] is! Map) {
      userData['serviceInfo'] = {
        'serviceType': 'Skilled Worker',
        'workerType': 'Freelancer',
      };
    }
    
    // Ensure availability exists as a map
    if (userData['availability'] is! Map) {
      userData['availability'] = {};
    }
    
    // Now safely assign
    final serviceInfo = Map<String, dynamic>.from(userData['serviceInfo']);
    serviceInfo['workingHours'] = hours;
    userData['serviceInfo'] = serviceInfo;
    
    final availability = Map<String, dynamic>.from(userData['availability']);
    availability['workingDays'] = days;
    userData['availability'] = availability;

    if (experienceLevel != null) {
      experience.value = experienceLevel;
      final updatedServiceInfo = Map<String, dynamic>.from(userData['serviceInfo']);
      updatedServiceInfo['experience'] = experienceLevel;
      userData['serviceInfo'] = updatedServiceInfo;
    }
    userData.refresh();
  }

  /// Update service pricing
  void setPricing(Map<String, Map<String, dynamic>> pricing) {
    servicePricing.value = pricing;
    userData['servicePricing'] = pricing;
    userData.refresh();
  }

  /// Get the complete userData map for submission
  Map<String, dynamic> getUserData() {
    return Map<String, dynamic>.from(userData);
  }

  /// Reset all data (useful for testing or restarting registration)
  void resetData() {
    _initializeUserData();
    phoneNumber.value = '';
    otpVerified.value = false;
    fullName.value = '';
    dateOfBirth.value = null;
    gender.value = '';
    bio.value = '';
    location.value = null;
    coordinates.value = null;
    faceVerified.value = false;
    faceScanPath.value = '';
    selectedIdType.value = '';
    idFrontPath.value = '';
    idBackPath.value = '';
    brgyClearancePath.value = '';
    resumePath.value = '';
    tesdaCertPath.value = '';
    proofOfWorkPaths.clear();
    selectedServices.clear();
    selectedSkills.clear();
    workingHours.clear();
    workingDays.clear();
    servicePricing.clear();
    experience.value = '';
    serviceArea.value = '';
  }

  /// Validation helpers
  bool isPhoneVerified() => otpVerified.value && phoneNumber.value.isNotEmpty;
  bool isPersonalInfoComplete() =>
      fullName.value.isNotEmpty &&
      dateOfBirth.value != null &&
      gender.value.isNotEmpty &&
      bio.value.isNotEmpty;
  bool isLocationSet() => location.value != null && coordinates.value != null;
  bool isFaceVerified() => faceVerified.value && faceScanPath.value.isNotEmpty;
  bool isIdTypeSelected() => selectedIdType.value.isNotEmpty;
  bool areDocumentsUploaded() =>
      idFrontPath.value.isNotEmpty && 
      brgyClearancePath.value.isNotEmpty &&
      resumePath.value.isNotEmpty;
  bool areServicesSelected() => selectedServices.isNotEmpty;
  bool areSkillsSelected() => selectedSkills.isNotEmpty;
  bool areWorkingHoursSet() =>
      workingHours.isNotEmpty && workingDays.isNotEmpty;
  bool isPricingSet() => servicePricing.isNotEmpty;

  /// Check if all steps are complete
  bool isRegistrationComplete() {
    return isPhoneVerified() &&
        isPersonalInfoComplete() &&
        isLocationSet() &&
        isFaceVerified() &&
        isIdTypeSelected() &&
        areDocumentsUploaded() &&
        areServicesSelected() &&
        areSkillsSelected() &&
        areWorkingHoursSet() &&
        isPricingSet();
  }
}
