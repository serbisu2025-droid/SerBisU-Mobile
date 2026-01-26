import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import '../controllers/service_offer_controller.dart';
import '../utils/registration_progress.dart';

class ServiceOfferView extends GetView<ServiceOfferController> {
  const ServiceOfferView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Get.back(),
        ),
        title: Text(
          'Skilled Worker Setup',
          style: GoogleFonts.poppins(
            color: const Color(0xFF003B73),
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RegistrationProgress.buildProgressIndicator(
              SkilledWorkerRegistrationScreen.offerSelection,
            ),
            const SizedBox(height: 24),

            Text(
              'Service Information',
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tell us about your services',
              style: GoogleFonts.poppins(
                fontSize: 16,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 32),

            // Services selection
            Text(
              'Select Your Services',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),

            Obx(() {
              if (controller.isLoadingCategories.value) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32.0),
                    child: CircularProgressIndicator(),
                  ),
                );
              }

              if (controller.serviceCategories.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Text(
                      'No services available',
                      style: GoogleFonts.poppins(color: Colors.grey[600]),
                    ),
                  ),
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: controller.serviceCategories.entries.map((entry) {
                  final category = entry.key;
                  final services = entry.value;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 16, bottom: 8),
                        child: Text(
                          category,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF003B73),
                          ),
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: services.map((service) {
                          return Obx(() {
                            final isSelected =
                                controller.selectedServices.contains(service);
                            return FilterChip(
                              label: Text(service),
                              selected: isSelected,
                              onSelected: (selected) {
                                controller.toggleService(service);
                              },
                              labelStyle: GoogleFonts.poppins(
                                color: isSelected
                                    ? Colors.white
                                    : Colors.grey[700],
                                fontWeight: FontWeight.w500,
                              ),
                              backgroundColor: Colors.grey[100],
                              selectedColor: const Color(0xFF003B73),
                              checkmarkColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20),
                                side: BorderSide(
                                  color: isSelected
                                      ? const Color(0xFF003B73)
                                      : Colors.grey[300]!,
                                ),
                              ),
                            );
                          });
                        }).toList(),
                      ),
                    ],
                  );
                }).toList(),
              );
            }),

            const SizedBox(height: 32),

            // Experience level - Dropdown
            Text(
              'Select Your Experience',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            Obx(() => Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey[300]!),
                borderRadius: BorderRadius.circular(12),
                color: Colors.white,
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: controller.selectedExperience.value.isEmpty
                      ? null
                      : controller.selectedExperience.value,
                  hint: Text(
                    'Select experience level',
                    style: GoogleFonts.poppins(color: Colors.grey[400]),
                  ),
                  isExpanded: true,
                  items: controller.experienceLevels.map((experience) {
                    return DropdownMenuItem<String>(
                      value: experience,
                      child: Text(
                        experience,
                        style: GoogleFonts.poppins(),
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      controller.selectExperience(value);
                    }
                  },
                ),
              ),
            )),

            const SizedBox(height: 20),

            // Service area - Dropdown
            Text(
              'Select Service Area',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 12),
            Obx(() => Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey[300]!),
                borderRadius: BorderRadius.circular(12),
                color: Colors.white,
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: controller.selectedArea.value.isEmpty
                      ? null
                      : controller.selectedArea.value,
                  hint: Text(
                    'Select service area',
                    style: GoogleFonts.poppins(color: Colors.grey[400]),
                  ),
                  isExpanded: true,
                  items: controller.serviceAreas.map((area) {
                    return DropdownMenuItem<String>(
                      value: area,
                      child: Text(
                        area,
                        style: GoogleFonts.poppins(),
                      ),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      controller.selectArea(value);
                    }
                  },
                ),
              ),
            )),

            const SizedBox(height: 40),

            // Continue button
            Obx(() => ElevatedButton(
              onPressed: controller.isLoading.value
                  ? null
                  : controller.proceedToNextStep,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF003B73),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
                minimumSize: const Size(double.infinity, 56),
                disabledBackgroundColor: Colors.grey[300],
              ),
              child: controller.isLoading.value
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Colors.white,
                        ),
                      ),
                    )
                  : Text(
                      'Continue',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            )),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
