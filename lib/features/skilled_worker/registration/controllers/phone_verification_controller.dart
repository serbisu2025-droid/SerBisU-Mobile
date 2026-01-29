import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:serbisu/features/skilled_worker/registration/controllers/registration_controller.dart';

/// Controller for phone number input step (Step 1 of registration)
class PhoneVerificationController extends GetxController {
  final phoneController = TextEditingController();
  final formKey = GlobalKey<FormState>();
  final isLoading = false.obs;

  @override
  void onClose() {
    phoneController.dispose();
    super.onClose();
  }

  /// Validate phone number format (Philippine format)
  String? validatePhone(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please enter your phone number';
    }
    
    // Remove all non-digit characters
    final cleaned = value.replaceAll(RegExp(r'\D'), '');
    
    // Philippine mobile numbers should be 11 digits starting with 09
    // or 10 digits if country code +63 is used
    if (cleaned.startsWith('63') && cleaned.length == 12) {
      return null; // Valid with country code
    } else if (cleaned.startsWith('09') && cleaned.length == 11) {
      return null; // Valid without country code
    } else if (cleaned.startsWith('9') && cleaned.length == 10) {
      return null; // Valid without leading 0
    }
    
    return 'Please enter a valid Philippine mobile number (e.g., 09XXXXXXXXX)';
  }

  /// Format phone number for display
  String formatPhoneForDisplay(String phone) {
    final cleaned = phone.replaceAll(RegExp(r'\D'), '');
    
    if (cleaned.startsWith('63')) {
      // +63 format
      return '+63 ${cleaned.substring(2, 5)} ${cleaned.substring(5, 8)} ${cleaned.substring(8)}';
    } else if (cleaned.startsWith('09')) {
      // 09 format
      return '${cleaned.substring(0, 4)} ${cleaned.substring(4, 7)} ${cleaned.substring(7)}';
    }
    
    return phone;
  }

  /// Normalize phone number for API (to +63 format)
  String normalizePhoneNumber(String phone) {
    final cleaned = phone.replaceAll(RegExp(r'\D'), '');
    
    if (cleaned.startsWith('63')) {
      return '+$cleaned';
    } else if (cleaned.startsWith('09')) {
      return '+63${cleaned.substring(1)}';
    } else if (cleaned.startsWith('9')) {
      return '+63$cleaned';
    }
    
    return '+63$cleaned';
  }

  /// Proceed to OTP verification
  Future<void> proceedToOTP() async {
    if (!formKey.currentState!.validate()) {
      return;
    }

    isLoading.value = true;

    try {
      // Get the registration controller from GetX
      final registrationController = Get.find<RegistrationController>();
      
      // Normalize and save phone number
      final normalizedPhone = normalizePhoneNumber(phoneController.text.trim());
      registrationController.setPhoneNumber(normalizedPhone);

      // Navigate to OTP verification screen
      await Get.toNamed('/registration/otp');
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
}
