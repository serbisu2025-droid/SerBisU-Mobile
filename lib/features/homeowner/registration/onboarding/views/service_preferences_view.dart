import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:unicons/unicons.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:serbisu/features/homeowner/dashboard/views/dashboard_view.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';

class ServicePreferencesScreen extends StatefulWidget {
  const ServicePreferencesScreen({super.key});

  @override
  State<ServicePreferencesScreen> createState() =>
      _ServicePreferencesScreenState();
}

class _ServicePreferencesScreenState extends State<ServicePreferencesScreen> {
  final Set<String> _selectedServices = {};
  final Set<String> _selectedCategories = {};
  bool _isLoading = false;
  List<Map<String, dynamic>> _availableServices = [];
  List<Map<String, dynamic>> _availableCategories = [];

  @override
  void initState() {
    super.initState();
    _loadServicesAndCategories();
  }

  Future<void> _loadServicesAndCategories() async {
    try {
      // Load services
      final servicesSnapshot = await FirebaseFirestore.instance
          .collection('services')
          .where('active', isEqualTo: true)
          .get();

      final services = servicesSnapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'name': data['name'] ?? 'Unknown Service',
          'category': data['category'] ?? 'Other',
          'icon': data['icon'] ?? '',
          'description': data['description'] ?? '',
          'iconBgColor': data['iconBgColor'] ?? '#3b82f6',
        };
      }).toList();

      // Load categories
      final categoriesSnapshot = await FirebaseFirestore.instance
          .collection('categories')
          .where('active', isEqualTo: true)
          .get();

      final categories = categoriesSnapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'name': data['name'] ?? 'Unknown Category',
          'icon': data['icon'] ?? '',
          'color': data['color'] ?? '#3b82f6',
          'description': data['description'] ?? '',
        };
      }).toList();

      if (mounted) {
        setState(() {
          _availableServices = services;
          _availableCategories = categories;
        });
      }
    } catch (e) {
      debugPrint('Error loading services and categories: $e');
    }
  }

  Future<void> _savePreferences() async {
    if (_selectedServices.isEmpty && _selectedCategories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please select at least one service or category',
            style: GoogleFonts.poppins(),
          ),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance
            .collection('homeowners')
            .doc(user.uid)
            .update({
          'preferences': {
            'selectedServices': _selectedServices.toList(),
            'selectedCategories': _selectedCategories.toList(),
            'updatedAt': FieldValue.serverTimestamp(),
          },
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Preferences saved successfully!',
                style: GoogleFonts.poppins(),
              ),
              backgroundColor: Colors.green,
            ),
          );

          // Navigate to dashboard
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(
              builder: (context) => const HomeDashboard(),
            ),
            (route) => false,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Error saving preferences: ${e.toString()}',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _skipSetup() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (context) => const HomeDashboard(),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF003B73)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Service Preferences',
          style: GoogleFonts.poppins(
            color: const Color(0xFF003B73),
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),

              // Header
              Text(
                'What services do you need?',
                style: GoogleFonts.poppins(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1E1E1E),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Select the services you\'re most likely to need. This helps us show you relevant workers and recommendations.',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  color: const Color(0xFF666666),
                ),
              ),

              const SizedBox(height: 32),

              // Categories section
              if (_availableCategories.isNotEmpty) ...[
                Text(
                  'Service Categories',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1A1A1A),
                  ),
                ),
                const SizedBox(height: 16),
                _buildCategoriesGrid(),
                const SizedBox(height: 32),
              ],

              // Services section
              if (_availableServices.isNotEmpty) ...[
                Text(
                  'Specific Services',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1A1A1A),
                  ),
                ),
                const SizedBox(height: 16),
                Expanded(
                  child: _buildServicesList(),
                ),
              ],

              const SizedBox(height: 20),

              // Action buttons
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: _skipSetup,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Skip for now',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey[600],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _savePreferences,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF003B73),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 2,
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              'Save Preferences',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCategoriesGrid() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 2.5,
      ),
      itemCount: _availableCategories.length,
      itemBuilder: (context, index) {
        final category = _availableCategories[index];
        final isSelected = _selectedCategories.contains(category['name']);

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              setState(() {
                if (isSelected) {
                  _selectedCategories.remove(category['name']);
                } else {
                  _selectedCategories.add(category['name']);
                }
              });
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              decoration: BoxDecoration(
                color: isSelected
                    ? _parseColor(category['color']).withValues(alpha: 0.1)
                    : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? _parseColor(category['color'])
                      : const Color(0xFFE6F0F7),
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? _parseColor(category['color'])
                          : const Color(0xFFE6F0F7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: _buildCategoryIcon(category['icon'], isSelected),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      category['name'],
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: isSelected
                            ? _parseColor(category['color'])
                            : const Color(0xFF1A1A1A),
                      ),
                    ),
                  ),
                  if (isSelected)
                    const Padding(
                      padding: EdgeInsets.only(right: 12),
                      child: Icon(
                        Icons.check_circle,
                        color: Color(0xFF003B73),
                        size: 20,
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildServicesList() {
    return ListView.builder(
      itemCount: _availableServices.length,
      itemBuilder: (context, index) {
        final service = _availableServices[index];
        final isSelected = _selectedServices.contains(service['name']);

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              setState(() {
                if (isSelected) {
                  _selectedServices.remove(service['name']);
                } else {
                  _selectedServices.add(service['name']);
                }
              });
            },
            borderRadius: BorderRadius.circular(12),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFFE6F0F7) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? const Color(0xFF003B73)
                      : const Color(0xFFE6F0F7),
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFF003B73)
                          : _parseColor(service['iconBgColor'] ?? '#3b82f6'),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: _buildServiceIcon(service['icon'], isSelected),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          service['name'],
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1A1A1A),
                          ),
                        ),
                        if (service['description'].isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            service['description'],
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: Colors.grey[600],
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const SizedBox(height: 4),
                        Text(
                          service['category'],
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: const Color(0xFF003B73),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isSelected)
                    const Icon(
                      Icons.check_circle,
                      color: Color(0xFF003B73),
                      size: 24,
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildServiceIcon(String iconUrl, bool isSelected) {
    if (iconUrl.isEmpty) {
      // Default icon if no icon provided
      return Icon(
        Icons.build,
        color: isSelected ? Colors.white : const Color(0xFF003B73),
        size: 20,
      );
    }

    // Check if it's a network image
    if (iconUrl.startsWith('http://') || iconUrl.startsWith('https://')) {
      return ClipOval(
        child: CachedNetworkImage(
          imageUrl: iconUrl,
          width: 20,
          height: 20,
          fit: BoxFit.cover,
          placeholder: (context, url) => Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Container(color: Colors.white),
          ),
          errorWidget: (context, url, error) {
            return Icon(
              Icons.build,
              color: isSelected ? Colors.white : const Color(0xFF003B73),
              size: 20,
            );
          },
        ),
      );
    } else {
      // Local asset image
      String assetPath = 'assets/icons/${iconUrl.split('/').last}';
      return ClipOval(
        child: Image.asset(
          assetPath,
          width: 20,
          height: 20,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Icon(
              Icons.build,
              color: isSelected ? Colors.white : const Color(0xFF003B73),
              size: 20,
            );
          },
        ),
      );
    }
  }

  Widget _buildCategoryIcon(String iconUrl, bool isSelected) {
    if (iconUrl.isEmpty) {
      // Default icon if no icon provided
      return Icon(
        UniconsLine.wrench,
        color: isSelected ? Colors.white : const Color(0xFF003B73),
        size: 20,
      );
    }

    // Check if it's a network image
    if (iconUrl.startsWith('http://') || iconUrl.startsWith('https://')) {
      return ClipOval(
        child: CachedNetworkImage(
          imageUrl: iconUrl,
          width: 20,
          height: 20,
          fit: BoxFit.cover,
          placeholder: (context, url) => Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Container(color: Colors.white),
          ),
          errorWidget: (context, url, error) {
            return Icon(
              UniconsLine.wrench,
              color: isSelected ? Colors.white : const Color(0xFF003B73),
              size: 20,
            );
          },
        ),
      );
    } else {
      // Local asset image
      String assetPath = 'assets/icons/${iconUrl.split('/').last}';
      return ClipOval(
        child: Image.asset(
          assetPath,
          width: 20,
          height: 20,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Icon(
              UniconsLine.wrench,
              color: isSelected ? Colors.white : const Color(0xFF003B73),
              size: 20,
            );
          },
        ),
      );
    }
  }

  Color _parseColor(String colorString) {
    try {
      String hexColor =
          colorString.startsWith('#') ? colorString : '#$colorString';
      return Color(
          int.parse(hexColor.replaceAll('#', ''), radix: 16) + 0xFF000000);
    } catch (e) {
      return const Color(0xFF3B82F6);
    }
  }
}
