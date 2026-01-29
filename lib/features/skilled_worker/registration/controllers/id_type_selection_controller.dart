import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:serbisu/features/skilled_worker/registration/controllers/registration_controller.dart';

/// Controller for ID Type Selection (Step 6 of registration)
class IdTypeSelectionController extends GetxController {
  final selectedIdType = ''.obs;
  final isLoading = false.obs;

  // Available ID types
  final List<Map<String, dynamic>> idTypes = [
    {
      'type': 'Driver\'s License',
      'icon': Icons.credit_card,
      'description': 'Philippine Driver\'s License',
    },
    {
      'type': 'National ID',
      'icon': Icons.badge,
      'description': 'Philippine National ID (PhilID)',
    },
    {
      'type': 'UMID',
      'icon': Icons.card_membership,
      'description': 'Unified Multi-Purpose ID',
    },
  ];

  /// Select an ID type
  void selectIdType(String type) {
    selectedIdType.value = type;
  }

  /// Proceed to document upload
  Future<void> proceedToDocumentUpload() async {
    if (selectedIdType.value.isEmpty) {
      Get.snackbar(
        'ID Type Required',
        'Please select your ID type',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange[700],
        colorText: Colors.white,
      );
      return;
    }

    isLoading.value = true;

    try {
      // Get the registration controller from GetX
      final registrationController = Get.find<RegistrationController>();
      
      // Save selected ID type
      registrationController.setIdType(selectedIdType.value);

      // DEBUG: Print what's being passed
      debugPrint('═══════════════════════════════════════');
      debugPrint('🆔 ID TYPE SELECTION - Data being passed:');
      debugPrint('   ID Type: ${selectedIdType.value}');
      debugPrint('   UserData: ${registrationController.userData}');
      debugPrint('═══════════════════════════════════════');

      // Navigate to document upload screen
      await Get.toNamed('/registration/document-upload');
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
