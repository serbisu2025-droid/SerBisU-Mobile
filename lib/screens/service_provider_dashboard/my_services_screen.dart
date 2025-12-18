import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:shimmer/shimmer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:get_x/get.dart';

class MyServicesScreen extends StatefulWidget {
  const MyServicesScreen({super.key});

  @override
  State<MyServicesScreen> createState() => _MyServicesScreenState();
}

class _MyServicesScreenState extends State<MyServicesScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  bool _isLoading = true;
  bool _isSaving = false;
  Map<String, dynamic> _userData = {};
  Set<String> _selectedServices = {};
  Set<String> _selectedSkills = {};
  String? _selectedExperience;
  String? _selectedArea;
  
  // Service categories - will be dynamically loaded from Firestore
  Map<String, List<String>> _serviceCategories = {};
  
  // Flag to track if we're loading service categories
  bool _loadingCategories = true;
  
  // Skills based on service type - will be dynamically loaded from Firestore
  Map<String, List<String>> _serviceTypeSkills = {};

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadServiceCategories();
  }
  
  // Load service categories and skills from Firestore
  Future<void> _loadServiceCategories() async {
    try {
      // First try to load from cache for immediate display
      await _loadCachedServiceCategories();
      await _loadCachedServiceSkills();
      
      // Then fetch from Firestore
      final snapshot = await _firestore
          .collection('services')
          .where('active', isEqualTo: true)
          .get();
      
      if (snapshot.docs.isNotEmpty) {
        // Group services by category
        final Map<String, List<String>> categories = {};
        final Map<String, List<String>> skills = {};
        
        for (var doc in snapshot.docs) {
          final data = doc.data();
          final category = data['category'] ?? 'Other services';
          final name = data['name'] ?? '';
          final serviceSkills = data['skills'] ?? [];
          
          if (name.isNotEmpty) {
            // Add to categories
            if (!categories.containsKey(category)) {
              categories[category] = [];
            }
            
            if (!categories[category]!.contains(name)) {
              categories[category]!.add(name);
            }
            
            // Add skills for this service
            if (serviceSkills is List && serviceSkills.isNotEmpty) {
              skills[name] = List<String>.from(serviceSkills);
            }
          }
        }
        
        // Only update if we got categories from Firestore
        if (categories.isNotEmpty && mounted) {
          setState(() {
            _serviceCategories = categories;
            _serviceTypeSkills = skills;
            _loadingCategories = false;
          });
          
          // Cache the categories and skills
          _cacheServiceCategories(categories);
          _cacheServiceSkills(skills);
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
  Future<void> _cacheServiceCategories(Map<String, List<String>> categories) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Convert to a format that can be stored in shared preferences
      final Map<String, dynamic> serializableCategories = {};
      categories.forEach((key, value) {
        serializableCategories[key] = value;
      });
      
      await prefs.setString('service_categories', jsonEncode(serializableCategories));
      debugPrint('Cached service categories');
    } catch (e) {
      debugPrint('Error caching service categories: $e');
    }
  }
  
  // Load cached service skills
  Future<void> _loadCachedServiceSkills() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final skillsString = prefs.getString('service_skills');
      
      if (skillsString != null) {
        final Map<String, dynamic> decoded = jsonDecode(skillsString);
        final Map<String, List<String>> result = {};
        
        decoded.forEach((key, value) {
          if (value is List) {
            result[key] = List<String>.from(value);
          }
        });
        
        if (result.isNotEmpty && mounted) {
          setState(() {
            _serviceTypeSkills = result;
          });
          debugPrint('Loaded service skills from cache');
        }
      }
    } catch (e) {
      debugPrint('Error loading cached service skills: $e');
    }
  }
  
  // Cache service skills
  Future<void> _cacheServiceSkills(Map<String, List<String>> skills) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Convert to a format that can be stored in shared preferences
      final Map<String, dynamic> serializableSkills = {};
      skills.forEach((key, value) {
        serializableSkills[key] = value;
      });
      
      await prefs.setString('service_skills', jsonEncode(serializableSkills));
      debugPrint('Cached service skills');
    } catch (e) {
      debugPrint('Error caching service skills: $e');
    }
  }

  Future<void> _loadUserData() async {
    setState(() => _isLoading = true);

    try {
      final user = _auth.currentUser;
      if (user != null) {
        final doc = await _firestore
            .collection('service_providers')
            .doc(user.uid)
            .get();
        
        if (doc.exists && mounted) {
          final data = doc.data() ?? {};
          setState(() {
            _userData = data;
            
            // Load services
            if (data['services'] != null) {
              _selectedServices = Set.from(data['services']);
            }
            
            // Load skills
            if (data['skills'] != null) {
              _selectedSkills = Set.from(data['skills']);
            }
            
            // Load service info
            if (data['serviceInfo'] != null) {
              final serviceInfo = data['serviceInfo'];
              _selectedExperience = serviceInfo['experience'];
              _selectedArea = serviceInfo['serviceArea'];
            }
            
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
      
      if (mounted) {
        Fluttertoast.showToast(
          msg: 'Failed to load your services. Please try again.',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  List<String> _getAvailableSkills() {
    List<String> availableSkills = [];
    
    for (String service in _selectedServices) {
      final skills = _serviceTypeSkills[service] ?? [];
      availableSkills.addAll(skills);
    }
    
    // If no skills are found for selected services, add some default skills
    if (availableSkills.isEmpty && _selectedServices.isNotEmpty) {
      availableSkills = [
        'Installation',
        'Repair',
        'Maintenance',
        'Cleaning',
        'Inspection',
        'Replacement',
        'Emergency Service',
        'Consultation'
      ];
    }
    
    // Remove duplicates and sort alphabetically
    final uniqueSkills = availableSkills.toSet().toList();
    uniqueSkills.sort();
    return uniqueSkills;
  }

  Future<void> _saveChanges() async {
    if (_selectedServices.isEmpty) {
      Fluttertoast.showToast(
        msg: 'Please select at least one service.',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.orange,
        textColor: Colors.white,
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('User not logged in');

      // Get the primary service type (first selected service)
      final String primaryServiceType = _selectedServices.isNotEmpty ? _selectedServices.first : '';
      
      // Update the provider document with the new services and skills
      await _firestore.collection('service_providers').doc(user.uid).update({
        'services': _selectedServices.toList(),
        'skills': _selectedSkills.toList(),
        'serviceInfo': {
          ..._userData['serviceInfo'] ?? {},
          'experience': _selectedExperience,
          'serviceArea': _selectedArea,
          'serviceType': primaryServiceType,
        },
        // Also update the top-level serviceType field for easier access in other screens
        'serviceType': primaryServiceType,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      // Update any related documents that might display the service provider's type
      try {
        // Update active bookings with the new service type
        final bookingsSnapshot = await _firestore
            .collection('bookings')
            .where('providerId', isEqualTo: user.uid)
            .where('status', whereIn: ['Pending', 'Confirmed', 'In Progress'])
            .get();
            
        // Batch update all active bookings
        if (bookingsSnapshot.docs.isNotEmpty) {
          final batch = _firestore.batch();
          for (var doc in bookingsSnapshot.docs) {
            batch.update(doc.reference, {
              'serviceType': primaryServiceType,
              'providerServices': _selectedServices.toList(),
              'providerSkills': _selectedSkills.toList(),
            });
          }
          await batch.commit();
          debugPrint('Updated ${bookingsSnapshot.docs.length} active bookings with new service type');
        }
        
        // Log the service type change for analytics
        await _firestore.collection('logs').add({
          'type': 'service_update',
          'providerId': user.uid,
          'previousServices': _userData['services'] ?? [],
          'newServices': _selectedServices.toList(),
          'previousSkills': _userData['skills'] ?? [],
          'newSkills': _selectedSkills.toList(),
          'primaryServiceType': primaryServiceType,
          'timestamp': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        // Don't fail the main operation if the related updates fail
        debugPrint('Error updating related documents: $e');
      }

      if (mounted) {
        Fluttertoast.showToast(
          msg: 'Your services and skills have been updated.',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: Colors.green,
          textColor: Colors.white,
        );
        Get.back(result: true);
      }
    } catch (e) {
      debugPrint('Error saving changes: $e');
      
      if (mounted) {
        Fluttertoast.showToast(
          msg: 'Failed to update services. Please try again.',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _buildDropdown(
    String hint,
    String? selectedValue,
    ValueChanged<String?> onChanged,
    List<String> items,
  ) {
    // Remove duplicates and ensure unique values
    final uniqueItems = items.toSet().toList();
    
    return DropdownButtonFormField<String>(
      decoration: InputDecoration(
        hintText: hint,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
      value: selectedValue != null && uniqueItems.contains(selectedValue) ? selectedValue : null,
      items: uniqueItems.map<DropdownMenuItem<String>>((String value) {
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

  @override
  Widget build(BuildContext context) {
    final availableSkills = _getAvailableSkills();
    
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF1e40af), // #1e40af
                Color(0xFF3b82f6), // #3b82f6
              ],
            ),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.back(),
        ),
        title: Text(
          'My Services',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
      body: _isLoading
          ? SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header skeleton
                  Container(
                    width: 200,
                    height: 16,
                    color: Colors.grey[200],
                    margin: const EdgeInsets.only(bottom: 24),
                  ),
                  
                  // Services Section skeleton
                  Container(
                    width: 120,
                    height: 18,
                    color: Colors.grey[200],
                    margin: const EdgeInsets.only(bottom: 12),
                  ),
                  Container(
                    width: double.infinity,
                    height: 150,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Service Details Section skeleton
                  Container(
                    width: 150,
                    height: 18,
                    color: Colors.grey[200],
                    margin: const EdgeInsets.only(bottom: 12),
                  ),
                  Container(
                    width: double.infinity,
                    height: 120,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Skills Section skeleton
                  Container(
                    width: 80,
                    height: 18,
                    color: Colors.grey[200],
                    margin: const EdgeInsets.only(bottom: 12),
                  ),
                  Container(
                    width: double.infinity,
                    height: 100,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 32),
                  
                  // Button skeleton
                  Container(
                    width: double.infinity,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Manage your services and skills',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  // Services Section
                  _buildSectionHeader('Services'),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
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
                        else
                          ..._serviceCategories.entries.map((entry) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                                  child: Text(
                                    entry.key,
                                    style: GoogleFonts.poppins(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey[700],
                                    ),
                                  ),
                                ),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: entry.value.map((service) {
                                    final isSelected = _selectedServices.contains(service);
                                    return FilterChip(
                                      selected: isSelected,
                                      label: Text(service),
                                      onSelected: (selected) {
                                        setState(() {
                                          if (selected) {
                                            _selectedServices.add(service);
                                          } else {
                                            _selectedServices.remove(service);
                                          }
                                        });
                                      },
                                      backgroundColor: Colors.grey[100],
                                      selectedColor: const Color(0xFF003B73),
                                      checkmarkColor: Colors.white,
                                      labelStyle: GoogleFonts.poppins(
                                        color: isSelected ? Colors.white : Colors.black87,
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
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Service Details Section
                  _buildSectionHeader('Service Details'),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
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
                        const SizedBox(height: 16),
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
                            'Within 30km',
                            'Entire City'
                          ],
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Skills Section
                  _buildSectionHeader('Skills'),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select skills based on your services',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 16),
                        availableSkills.isEmpty 
                        ? Center(
                            child: Text(
                              'Please select services to see available skills',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                color: Colors.grey[600],
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          )
                        : Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: availableSkills.map((skill) {
                              final isSelected = _selectedSkills.contains(skill);
                              return FilterChip(
                                selected: isSelected,
                                label: Text(skill),
                                onSelected: (selected) {
                                  setState(() {
                                    if (selected) {
                                      _selectedSkills.add(skill);
                                    } else {
                                      _selectedSkills.remove(skill);
                                    }
                                  });
                                },
                                backgroundColor: Colors.grey[100],
                                selectedColor: const Color(0xFF003B73),
                                checkmarkColor: Colors.white,
                                labelStyle: GoogleFonts.poppins(
                                  color: isSelected ? Colors.white : Colors.black87,
                                  fontSize: 14,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              );
                            }).toList(),
                          ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 32),
                  
                  // Save Button
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _saveChanges,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF003B73),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                      child: _isSaving
                          ? Shimmer.fromColors(
                              baseColor: Colors.grey[300]!,
                              highlightColor: Colors.grey[100]!,
                              child: Container(
                                width: double.infinity,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            )
                          : Text(
                              'Save Changes',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
  
  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
      ),
    );
  }
} 