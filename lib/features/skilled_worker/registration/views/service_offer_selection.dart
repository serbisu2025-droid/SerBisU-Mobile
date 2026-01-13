import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'service_working_hours.dart';
import '../utils/registration_progress.dart';

class ServiceOfferSelectionScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const ServiceOfferSelectionScreen({
    super.key,
    required this.userData,
  });

  @override
  State<ServiceOfferSelectionScreen> createState() =>
      _ServiceOfferSelectionScreenState();
}

class _ServiceOfferSelectionScreenState
    extends State<ServiceOfferSelectionScreen> {
  final Set<String> _selectedServices = {};
  String? _selectedExperience;
  String? _selectedArea;

  // Service categories - will be dynamically loaded from Firestore
  Map<String, List<String>> _serviceCategories = {};

  // Flag to track if we're loading service categories
  bool _loadingCategories = true;

  @override
  void initState() {
    super.initState();
    _loadServiceCategories();
  }

  // Load service categories from Firestore
  Future<void> _loadServiceCategories() async {
    try {
      // First try to load from cache for immediate display
      await _loadCachedServiceCategories();

      // Then fetch from Firestore
      final snapshot = await FirebaseFirestore.instance
          .collection('services')
          .where('active', isEqualTo: true)
          .get();

      if (snapshot.docs.isNotEmpty) {
        // Group services by category
        final Map<String, List<String>> categories = {};

        for (var doc in snapshot.docs) {
          final data = doc.data();
          final category = data['category'] ?? 'Other services';
          final name = data['name'] ?? '';

          if (name.isNotEmpty) {
            // Add to categories
            if (!categories.containsKey(category)) {
              categories[category] = [];
            }

            if (!categories[category]!.contains(name)) {
              categories[category]!.add(name);
            }
          }
        }

        // Only update if we got categories from Firestore
        if (categories.isNotEmpty && mounted) {
          setState(() {
            _serviceCategories = categories;
            _loadingCategories = false;
          });

          // Cache the categories
          _cacheServiceCategories(categories);
        }
      }
    } catch (e) {
      debugPrint('Error loading service categories: $e');
    } finally {
      if (mounted) {
        setState(() {
          _loadingCategories = false;
        });
      }
    }
  }

  // Load cached service categories
  Future<void> _loadCachedServiceCategories() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final categoriesString = prefs.getString('service_categories');

      if (categoriesString != null) {
        final Map<String, dynamic> decoded = jsonDecode(categoriesString);
        final Map<String, List<String>> result = {};

        decoded.forEach((key, value) {
          if (value is List) {
            result[key] = List<String>.from(value);
          }
        });

        if (result.isNotEmpty && mounted) {
          setState(() {
            _serviceCategories = result;
            _loadingCategories = false;
          });
          debugPrint('Loaded service categories from cache');
        }
      }
    } catch (e) {
      debugPrint('Error loading cached service categories: $e');
    }
  }

  // Cache service categories
  Future<void> _cacheServiceCategories(
      Map<String, List<String>> categories) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Convert to a format that can be stored in shared preferences
      final Map<String, dynamic> serializableCategories = {};
      categories.forEach((key, value) {
        serializableCategories[key] = value;
      });

      await prefs.setString(
          'service_categories', jsonEncode(serializableCategories));
      debugPrint('Cached service categories');
    } catch (e) {
      debugPrint('Error caching service categories: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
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
      body: SafeArea(
        child: Column(
          children: [
            // Progress bar
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: RegistrationProgress.buildProgressIndicator(
                SkilledWorkerRegistrationScreen.offerSelection,
                isFreelancer: widget.userData['serviceInfo']?['workerType'] ==
                    'Freelancer',
              ),
            ),

            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Service Offers',
                      style: GoogleFonts.poppins(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF1E1E1E),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Select the service offers you want to provide',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Select Your Services',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (_loadingCategories)
                              Center(
                                child: Column(
                                  children: [
                                    const SizedBox(height: 20),
                                    CircularProgressIndicator(
                                      strokeWidth: 3,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        const Color(0xFF003B73),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      'Loading services...',
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                  ],
                                ),
                              )
                            else if (_serviceCategories.isEmpty)
                              Center(
                                child: Text(
                                  'No services available at the moment',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    color: Colors.grey[600],
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              )
                            else
                              ..._serviceCategories.entries.map((entry) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 8.0),
                                      child: Text(
                                        entry.key,
                                        style: GoogleFonts.poppins(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.grey[700],
                                        ),
                                      ),
                                    ),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: entry.value.map((service) {
                                        final isSelected =
                                            _selectedServices.contains(service);
                                        return FilterChip(
                                          selected: isSelected,
                                          label: Text(service),
                                          onSelected: (selected) {
                                            setState(() {
                                              if (selected) {
                                                _selectedServices.add(service);
                                              } else {
                                                _selectedServices
                                                    .remove(service);
                                              }
                                            });
                                          },
                                          backgroundColor: Colors.grey[100],
                                          selectedColor:
                                              const Color(0xFF003B73),
                                          checkmarkColor: Colors.white,
                                          labelStyle: GoogleFonts.poppins(
                                            color: isSelected
                                                ? Colors.white
                                                : Colors.black87,
                                            fontSize: 14,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 8,
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                    const SizedBox(height: 16),
                                  ],
                                );
                              }),
                            const SizedBox(height: 24),
                            _buildDropdown(
                              'Select Your Experience',
                              _selectedExperience,
                              (value) {
                                setState(() {
                                  _selectedExperience = value;
                                });
                              },
                              [
                                '0-1 years',
                                '1-3 years',
                                '3-5 years',
                                '5-10 years',
                                '10+ years'
                              ],
                            ),
                            const SizedBox(height: 20),
                            _buildDropdown(
                              'Select Service Area',
                              _selectedArea,
                              (value) {
                                setState(() {
                                  _selectedArea = value;
                                });
                              },
                              [
                                'Within 5km',
                                'Within 10km',
                                'Within 15km',
                                'Within 20km',
                                'Entire City'
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: _selectedServices.isNotEmpty &&
                              _selectedExperience != null &&
                              _selectedArea != null
                          ? () {
                              // Get data from previous screens (assuming it was passed to this screen)
                              final userData = {
                                ...widget
                                    .userData, // Pass data from previous screen
                                'serviceInfo': {
                                  ...widget.userData['serviceInfo'] ?? {},
                                  'experience': _selectedExperience,
                                  'serviceArea': _selectedArea,
                                  'serviceType': _selectedServices.isNotEmpty
                                      ? _selectedServices.first
                                      : '',
                                },
                                'services': _selectedServices.toList(),
                                // Ensure verificationData is preserved
                                'verificationData':
                                    widget.userData['verificationData'] ?? {},
                              };

                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      ServiceWorkingHoursScreen(
                                    userData: userData,
                                  ),
                                ),
                              );
                            }
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF003B73),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                        minimumSize: const Size(double.infinity, 56),
                      ),
                      child: Text(
                        'Next',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDropdown(
    String hint,
    String? selectedValue,
    ValueChanged<String?> onChanged,
    List<String> items,
  ) {
    return DropdownButtonFormField<String>(
      decoration: InputDecoration(
        hintText: hint,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey[300]!),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF003B73), width: 1.5),
        ),
      ),
      initialValue: selectedValue,
      items: items.map<DropdownMenuItem<String>>((String value) {
        return DropdownMenuItem<String>(
          value: value,
          child: Text(value),
        );
      }).toList(),
      onChanged: onChanged,
      isExpanded: true,
      icon: const Icon(Icons.keyboard_arrow_down_rounded),
    );
  }
}
