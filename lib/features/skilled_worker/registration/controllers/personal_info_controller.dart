import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:serbisu/features/skilled_worker/registration/controllers/registration_controller.dart';

/// Controller for Personal Information (Step 3 of registration)
class PersonalInfoController extends GetxController {
  final nameController = TextEditingController();
  final bioController = TextEditingController();
  final formKey = GlobalKey<FormState>();
  final selectedDate = Rx<DateTime?>(null);
  final isLoading = false.obs;

  @override
  void onClose() {
    nameController.dispose();
    bioController.dispose();
    super.onClose();
  }

  /// Select date of birth
  Future<void> selectDateOfBirth(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now().subtract(
        const Duration(days: 6570), // 18 years ago
      ),
      firstDate: DateTime.now().subtract(
        const Duration(days: 36500), // 100 years ago
      ),
      lastDate: DateTime.now().subtract(
        const Duration(days: 6570), // 18 years ago (minimum age)
      ),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF003B73),
              onPrimary: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && picked != selectedDate.value) {
      selectedDate.value = picked;
    }
  }

  /// Validate that user is at least 18 years old
  bool isAtLeast18YearsOld(DateTime? date) {
    if (date == null) return false;
    
    final today = DateTime.now();
    final eighteenYearsAgo = DateTime(
      today.year - 18,
      today.month,
      today.day,
    );
    
    return date.isBefore(eighteenYearsAgo) || date.isAtSameMomentAs(eighteenYearsAgo);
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
      
      // Save personal information
      registrationController.setPersonalInfo(
        name: nameController.text.trim(),
        dob: selectedDate.value!,
        bioText: bioController.text.trim(),
      );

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
  String? validateName(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your full name';
    }
    if (value.trim().split(' ').length < 2) {
      return 'Please enter your full name (first and last name)';
    }
    return null;
  }

  String? validateBio(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please write a bio about yourself';
    }
    if (value.trim().length < 20) {
      return 'Bio must be at least 20 characters';
    }
    return null;
  }
}
