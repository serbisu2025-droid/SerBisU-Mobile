import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:serbisu/core/widgets/dob_bottom_picker.dart';
import 'package:serbisu/features/skilled_worker/registration/controllers/registration_controller.dart';

/// Controller for Personal Information (Step 3 of registration)
class PersonalInfoController extends GetxController {
  static const List<String> genderOptions = ['Male', 'Female'];
  static const List<String> employmentStatusOptions = [
    'Employed',
    'Unemployed',
    'Underemployed',
  ];

  final firstNameController = TextEditingController();
  final middleNameController = TextEditingController();
  final lastNameController = TextEditingController();
  final formKey = GlobalKey<FormState>();
  final selectedDate = Rx<DateTime?>(null);
  final selectedGender = Rx<String?>(null);
  final selectedEmploymentStatus = Rx<String?>(null);
  final calculatedAge = 0.obs;
  final isLoading = false.obs;

  @override
  void onClose() {
    firstNameController.dispose();
    middleNameController.dispose();
    lastNameController.dispose();
    super.onClose();
  }

  /// Get full name from separate fields
  String getFullName() {
    final firstName = firstNameController.text.trim();
    final middleName = middleNameController.text.trim();
    final lastName = lastNameController.text.trim();

    if (middleName.isNotEmpty) {
      return '$firstName $middleName $lastName';
    } else {
      return '$firstName $lastName';
    }
  }

  /// Select date of birth (uses app calendar picker)
  Future<void> selectDateOfBirth(BuildContext context) async {
    final now = DateTime.now();
    final initial =
        selectedDate.value ??
        now.subtract(const Duration(days: 6570)); // 18 years ago
    final DateTime? picked = await showDateOfBirthPicker(
      context,
      initialDate: initial,
      minDate: now.subtract(const Duration(days: 36500)), // 100 years ago
      maxDate: now.subtract(const Duration(days: 6570)), // 18 years ago
      title: 'Date of Birth',
    );

    if (picked != null && picked != selectedDate.value) {
      selectedDate.value = picked;
      _calculateAge();
    }
  }

  /// Calculate age from date of birth
  void _calculateAge() {
    if (selectedDate.value == null) {
      calculatedAge.value = 0;
      return;
    }

    final today = DateTime.now();
    final birthDate = selectedDate.value!;

    int age = today.year - birthDate.year;

    // Adjust if birthday hasn't occurred this year
    if (today.month < birthDate.month ||
        (today.month == birthDate.month && today.day < birthDate.day)) {
      age--;
    }

    calculatedAge.value = age;
  }

  /// Validate that user is at least 18 years old
  bool isAtLeast18YearsOld(DateTime? date) {
    if (date == null) return false;

    final today = DateTime.now();
    final eighteenYearsAgo = DateTime(today.year - 18, today.month, today.day);

    return date.isBefore(eighteenYearsAgo) ||
        date.isAtSameMomentAs(eighteenYearsAgo);
  }

  /// Format date for display
  String formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  /// Proceed to next step (Location)
  Future<void> proceedToLocation() async {
    if (!formKey.currentState!.validate()) {
      return;
    }

    if (selectedDate.value == null) {
      Get.snackbar(
        'Date Required',
        'Please select your date of birth',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red[700],
        colorText: Colors.white,
      );
      return;
    }

    if (selectedGender.value == null || selectedGender.value!.isEmpty) {
      Get.snackbar(
        'Gender Required',
        'Please select your gender',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red[700],
        colorText: Colors.white,
      );
      return;
    }

    if (selectedEmploymentStatus.value == null ||
        selectedEmploymentStatus.value!.isEmpty) {
      Get.snackbar(
        'Employment Status Required',
        'Please select your employment status',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red[700],
        colorText: Colors.white,
      );
      return;
    }

    if (!isAtLeast18YearsOld(selectedDate.value)) {
      Get.snackbar(
        'Age Requirement',
        'You must be at least 18 years old to register',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red[700],
        colorText: Colors.white,
      );
      return;
    }

    isLoading.value = true;

    try {
      // Get the registration controller from GetX
      final registrationController = Get.find<RegistrationController>();

      // Combine names into full name
      final fullName = getFullName();

      // Save personal information (without bio - bio moved to service offers)
      registrationController.setPersonalInfo(
        name: fullName,
        dob: selectedDate.value!,
        age: calculatedAge.value,
        gender: selectedGender.value,
        employmentStatus: selectedEmploymentStatus.value,
        bioText: '', // Bio will be set in service offers step
      );

      // DEBUG: Print what's being passed
      debugPrint('═══════════════════════════════════════');
      debugPrint('📋 PERSONAL INFO - Data being passed:');
      debugPrint('   First Name: ${firstNameController.text.trim()}');
      debugPrint('   Middle Name: ${middleNameController.text.trim()}');
      debugPrint('   Last Name: ${lastNameController.text.trim()}');
      debugPrint('   Full Name: $fullName');
      debugPrint('   Date of Birth: ${selectedDate.value}');
      debugPrint('   Age: ${calculatedAge.value}');
      debugPrint('   UserData: ${registrationController.userData}');
      debugPrint('═══════════════════════════════════════');

      // Navigate to location screen
      await Get.toNamed('/registration/location');
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to proceed. Please try again.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red[700],
        colorText: Colors.white,
      );
    } finally {
      isLoading.value = false;
    }
  }

  /// Validation methods
  String? validateFirstName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your first name';
    }
    if (value.trim().length < 2) {
      return 'First name must be at least 2 characters';
    }
    return null;
  }

  String? validateLastName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter your last name';
    }
    if (value.trim().length < 2) {
      return 'Last name must be at least 2 characters';
    }
    return null;
  }

  // Middle name is optional, no validation needed
}
