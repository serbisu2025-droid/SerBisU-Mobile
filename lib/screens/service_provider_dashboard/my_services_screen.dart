import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';
import 'package:shimmer/shimmer.dart';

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
  
  // Service categories
  final Map<String, List<String>> _serviceCategories = {
    'Maintenance': [
      'Air Condition',
      'Electric',
      'Sliding repair',
      'Plumber',
    ],
    'Cleaning': [
      'Home Flooring',
      'Gutter',
      'Laundry',
    ],
    'Home Improvement': [
      'Drilling',
      'Lawn',
      'Weed control',
    ],
    'Handyman Services': [
      'Furniture',
      'Carpentry',
      'Door',
      'Shelving',
    ],
    'Painting Services': [
      'Interior',
      'Exterior',
      'Wall',
    ],
    'Other services': [
      'Dish wash',
      'Loading',
      'Cutting',
    ],
  };
  
  // Skills based on service type
  final Map<String, List<String>> _serviceTypeSkills = {
    'Air Condition': [
      'AC Installation',
      'AC Repair',
      'AC Maintenance',
      'Duct Cleaning',
      'Filter Replacement',
      'Refrigerant Charging',
      'Thermostat Installation',
      'Emergency Repair',
    ],
    'Electric': [
      'Wiring',
      'Circuit Installation',
      'Light Fixtures',
      'Outlet Repair',
      'Panel Upgrade',
      'Ceiling Fan',
      'Safety Inspection',
      'Surge Protection',
    ],
    'Plumber': [
      'Sink Installation',
      'Toilet Repair',
      'Pipe Fitting',
      'Drain Cleaning',
      'Water Heater',
      'Shower Installation',
      'Faucet Repair',
      'Leak Detection',
    ],
    'Home Flooring': [
      'Tile Installation',
      'Hardwood Flooring',
      'Carpet Installation',
      'Floor Repair',
      'Laminate Flooring',
      'Floor Polishing',
      'Grout Cleaning',
      'Vinyl Installation',
    ],
    'Carpentry': [
      'Cabinet Making',
      'Door Installation',
      'Furniture Repair',
      'Flooring',
      'Trim Work',
      'Deck Building',
      'Window Installation',
      'Custom Shelving',
    ],
    'Interior': [
      'Wall Painting',
      'Ceiling Painting',
      'Wallpaper Installation',
      'Trim Painting',
      'Color Consultation',
      'Texture Application',
      'Paint Removal',
      'Surface Preparation',
    ],
    'Exterior': [
      'House Painting',
      'Deck Staining',
      'Fence Painting',
      'Pressure Washing',
      'Siding Painting',
      'Weatherproofing',
      'Paint Stripping',
      'Garage Painting',
    ],
    'Door': [
      'Door Installation',
      'Door Repair',
      'Lock Installation',
      'Sliding Door Repair',
      'Door Frame Repair',
      'Door Painting',
      'Security Door Installation',
      'Door Hardware Replacement',
    ],
    'Shelving': [
      'Custom Shelving Design',
      'Shelf Installation',
      'Bookshelf Assembly',
      'Floating Shelf Installation',
      'Storage Solution Design',
      'Shelving Repair',
      'Wall Mounting',
      'Display Shelf Installation',
    ],
    'Sliding repair': [
      'Sliding Door Repair',
      'Sliding Window Repair',
      'Sliding Mechanism Replacement',
      'Track Cleaning',
      'Roller Replacement',
      'Glass Repair',
      'Weatherstripping',
      'Lock Repair',
    ],
    'Gutter': [
      'Gutter Installation',
      'Gutter Cleaning',
      'Gutter Repair',
      'Downspout Installation',
      'Leaf Guard Installation',
      'Gutter Maintenance',
      'Roof Edge Repair',
      'Water Diversion Solutions',
    ],
    'Laundry': [
      'Washing Machine Installation',
      'Dryer Installation',
      'Washer Repair',
      'Dryer Repair',
      'Laundry Room Setup',
      'Vent Cleaning',
      'Water Connection Setup',
      'Laundry Organization',
    ],
    'Drilling': [
      'Wall Drilling',
      'Concrete Drilling',
      'Precise Hole Making',
      'Mounting Installation',
      'Hardware Installation',
      'Tile Drilling',
      'Masonry Drilling',
      'Wood Drilling',
    ],
    'Lawn': [
      'Lawn Mowing',
      'Lawn Edging',
      'Grass Planting',
      'Fertilization',
      'Weed Control',
      'Irrigation Setup',
      'Lawn Aeration',
      'Seasonal Maintenance',
    ],
    'Weed control': [
      'Manual Weed Removal',
      'Herbicide Application',
      'Preventive Treatment',
      'Garden Bed Maintenance',
      'Lawn Weed Control',
      'Organic Weed Solutions',
      'Mulching Services',
      'Landscape Fabric Installation',
    ],
    'Furniture': [
      'Furniture Assembly',
      'Furniture Repair',
      'Upholstery Work',
      'Custom Furniture Making',
      'Furniture Restoration',
      'Furniture Painting',
      'Furniture Moving',
      'Design Consultation',
    ],
    'Wall': [
      'Wall Painting',
      'Wallpaper Installation',
      'Wall Repair',
      'Texture Application',
      'Wall Decoration',
      'Paneling Installation',
      'Wall Insulation',
      'Accent Wall Creation',
    ],
    'Dish wash': [
      'Dishwasher Installation',
      'Dishwasher Repair',
      'Plumbing Connection',
      'Drainage Solutions',
      'Dishwasher Maintenance',
      'Leak Repair',
      'Water Line Installation',
      'Electrical Connection',
    ],
    'Loading': [
      'Furniture Moving',
      'Heavy Item Loading',
      'Truck Loading',
      'Safe Item Transport',
      'Piano Moving',
      'Appliance Loading',
      'Moving Supply Provision',
      'Organization During Loading',
    ],
    'Cutting': [
      'Wood Cutting',
      'Metal Cutting',
      'Precision Cutting',
      'Material Sizing',
      'Custom Cuts',
      'Edge Finishing',
      'Pattern Cutting',
      'Project-based Cutting',
    ],
  };

  @override
  void initState() {
    super.initState();
    _loadUserData();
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Error',
              message: 'Failed to load your services. Please try again.',
              contentType: ContentType.failure,
            ),
          ),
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
    
    // Remove duplicates
    return availableSkills.toSet().toList();
  }

  Future<void> _saveChanges() async {
    if (_selectedServices.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Warning',
            message: 'Please select at least one service.',
            contentType: ContentType.warning,
          ),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('User not logged in');

      await _firestore.collection('service_providers').doc(user.uid).update({
        'services': _selectedServices.toList(),
        'skills': _selectedSkills.toList(),
        'serviceInfo': {
          ..._userData['serviceInfo'] ?? {},
          'experience': _selectedExperience,
          'serviceArea': _selectedArea,
          'serviceType': _selectedServices.isNotEmpty ? _selectedServices.first : null,
        },
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Success',
              message: 'Your services and skills have been updated.',
              contentType: ContentType.success,
            ),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      debugPrint('Error saving changes: $e');
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Error',
              message: 'Failed to update services. Please try again.',
              contentType: ContentType.failure,
            ),
          ),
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
      value: selectedValue,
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

  @override
  Widget build(BuildContext context) {
    final availableSkills = _getAvailableSkills();
    
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'My Services',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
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