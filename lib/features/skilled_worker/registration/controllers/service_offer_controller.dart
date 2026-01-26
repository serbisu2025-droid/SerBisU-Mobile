import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import './registration_controller.dart';

/// Controller for Service Offer Selection (Step 8 of registration)
class ServiceOfferController extends GetxController {
  final selectedServices = <String>{}.obs;
  final selectedExperience = ''.obs;
  final selectedArea = ''.obs;
  final serviceCategories = <String, List<String>>{}.obs;
  final isLoadingCategories = true.obs;
  final isLoading = false.obs;

  // Experience levels (original from service_offer_selection)
  final List<String> experienceLevels = [
    'Beginner',
    'Intermediate',
    'Expert',
  ];

  // Service areas (original from service_offer_selection)
  final List<String> serviceAreas = [
    'Within 5km',
    'Within 10km',
    'Within 15km',
    'Within 20km',
    'Entire City',
  ];

  @override
  void onInit() {
    super.onInit();
    _loadServiceCategories();
  }

  /// Load service categories from Firestore
  Future<void> _loadServiceCategories() async {
    try {
      // First try to load from cache
      await _loadCachedServiceCategories();

      // Then fetch from Firestore
      final snapshot = await FirebaseFirestore.instance
          .collection('services')
          .where('active', isEqualTo: true)
          .get();

      if (snapshot.docs.isNotEmpty) {
        final Map<String, List<String>> categories = {};

        for (var doc in snapshot.docs) {
          final data = doc.data();
          final category = data['category'] ?? 'Other services';
          final name = data['name'] ?? '';

          if (name.isNotEmpty) {
            if (!categories.containsKey(category)) {
              categories[category] = [];
            }
            if (!categories[category]!.contains(name)) {
              categories[category]!.add(name);
            }
          }
        }

        if (categories.isNotEmpty) {
          serviceCategories.value = categories;
          isLoadingCategories.value = false;
          // Cache the categories
          _cacheServiceCategories(categories);
        }
      }
    } catch (e) {
      debugPrint('Error loading service categories: $e');
    } finally {
      isLoadingCategories.value = false;
    }
  }

  /// Load cached service categories
  Future<void> _loadCachedServiceCategories() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final categoriesString = prefs.getString('service_categories');
      if (categoriesString != null) {
        final Map<String, dynamic> decoded = jsonDecode(categoriesString);
        final Map<String, List<String>> categories = decoded.map(
          (key, value) => MapEntry(key, List<String>.from(value)),
        );
        serviceCategories.value = categories;
        isLoadingCategories.value = false;
      }
    } catch (e) {
      debugPrint('Error loading cached categories: $e');
    }
  }

  /// Cache service categories
  Future<void> _cacheServiceCategories(
      Map<String, List<String>> categories) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('service_categories', jsonEncode(categories));
    } catch (e) {
      debugPrint('Error caching categories: $e');
    }
  }

  /// Toggle service selection
  void toggleService(String service) {
    if (selectedServices.contains(service)) {
      selectedServices.remove(service);
    } else {
      selectedServices.add(service);
    }
  }

  /// Select experience level
  void selectExperience(String experience) {
    selectedExperience.value = experience;
  }

  /// Select service area
  void selectArea(String area) {
    selectedArea.value = area;
  }

  /// Validate and proceed to next step
  Future<void> proceedToNextStep() async {
    // Validate services selected
    if (selectedServices.isEmpty) {
      Get.snackbar(
        'Service Required',
        'Please select at least one service',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange[700],
        colorText: Colors.white,
      );
      return;
    }

    // Validate experience
    if (selectedExperience.value.isEmpty) {
      Get.snackbar(
        'Experience Required',
        'Please select your experience level',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange[700],
        colorText: Colors.white,
      );
      return;
    }

    // Validate area
    if (selectedArea.value.isEmpty) {
      Get.snackbar(
        'Service Area Required',
        'Please select your service area',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange[700],
        colorText: Colors.white,
      );
      return;
    }

    isLoading.value = true;

    try {
      final registrationController = Get.find<RegistrationController>();

      // Save services
      registrationController.setServices(selectedServices.toList());

      // Set the first selected service as the primary serviceType
      // This is what Skills Selection uses to load skills
      final primaryService = selectedServices.first;
      registrationController.userData['serviceInfo']['serviceType'] = primaryService;

      // Save experience and service area (will be used in setWorkingHours later)
      registrationController.experience.value = selectedExperience.value;
      registrationController.serviceArea.value = selectedArea.value;
      registrationController.userData['serviceInfo']['experience'] = selectedExperience.value;
      registrationController.userData['serviceInfo']['serviceArea'] = selectedArea.value;
      registrationController.userData.refresh();

      // DEBUG: Print what's being passed
      debugPrint('═══════════════════════════════════════');
      debugPrint('🛠️ SERVICE OFFERS - Data being passed:');
      debugPrint('   Selected Services: ${selectedServices.toList()}');
      debugPrint('   Primary Service Type: $primaryService');
      debugPrint('   Experience Level: ${selectedExperience.value}');
      debugPrint('   Service Area: ${selectedArea.value}');
      debugPrint('   ServiceInfo: ${registrationController.userData['serviceInfo']}');
      debugPrint('   UserData: ${registrationController.userData}');
      debugPrint('═══════════════════════════════════════');

      // Navigate to skills selection
      await Get.toNamed('/registration/skills');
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
