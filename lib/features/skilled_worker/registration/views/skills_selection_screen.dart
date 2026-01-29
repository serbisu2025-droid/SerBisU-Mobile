import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'service_working_hours.dart';
import '../utils/registration_progress.dart';

class SkillsSelectionScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const SkillsSelectionScreen({
    super.key,
    required this.userData,
  });

  @override
  State<SkillsSelectionScreen> createState() => _SkillsSelectionScreenState();
}

class _SkillsSelectionScreenState extends State<SkillsSelectionScreen> {
  final Set<String> _selectedSkills = {};
  final TextEditingController _bioController = TextEditingController();

  // Skills based on service type - will be dynamically loaded from Firestore
  Map<String, List<String>> _serviceTypeSkills = {};

  // Flag to track if we're loading skills
  bool _loadingSkills = true;

  @override
  void initState() {
    super.initState();
    
    // DEBUG: Print received userData
    debugPrint('═══════════════════════════════════════');
    debugPrint('📥 SKILLS SELECTION - Received userData:');
    debugPrint('   Full UserData: ${widget.userData}');
    debugPrint('   Services: ${widget.userData['services']}');
    debugPrint('   Service Info: ${widget.userData['serviceInfo']}');
    debugPrint('   Service Type: ${widget.userData['serviceInfo']?['serviceType']}');
    debugPrint('═══════════════════════════════════════');
    
    _loadServiceSkills();
    // Load bio if it exists
    if (widget.userData['personalInfo']?['bioText'] != null) {
      _bioController.text = widget.userData['personalInfo']['bioText'];
    }
  }

  @override
  void dispose() {
    _bioController.dispose();
    super.dispose();
  }

  // Load service skills from Firestore
  Future<void> _loadServiceSkills() async {
    try {
      // First try to load from cache for immediate display
      await _loadCachedServiceSkills();

      // Then fetch from Firestore
      final snapshot = await FirebaseFirestore.instance
          .collection('services')
          .where('active', isEqualTo: true)
          .get();

      if (snapshot.docs.isNotEmpty) {
        // Create skills mapping
        final Map<String, List<String>> skills = {};

        for (var doc in snapshot.docs) {
          final data = doc.data();
          final name = data['name'] ?? '';
          final serviceSkills = data['skills'] ?? [];

          if (name.isNotEmpty &&
              serviceSkills is List &&
              serviceSkills.isNotEmpty) {
            skills[name] = List<String>.from(serviceSkills);
          }
        }

        // Only update if we got skills from Firestore
        if (skills.isNotEmpty && mounted) {
          setState(() {
            _serviceTypeSkills = skills;
            _loadingSkills = false;
          });

          // Cache the skills
          _cacheServiceSkills(skills);
        }
      }
    } catch (e) {
      debugPrint('Error loading service skills: $e');
    } finally {
      if (mounted) {
        setState(() {
          _loadingSkills = false;
        });
      }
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
            _loadingSkills = false;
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

  @override
  Widget build(BuildContext context) {
    final serviceType = widget.userData['serviceInfo']?['serviceType'] ?? '';
    final availableSkills = _serviceTypeSkills[serviceType] ?? [];

    // DEBUG: Print what skills are available
    debugPrint('═══════════════════════════════════════');
    debugPrint('🔍 SKILLS SELECTION - Build:');
    debugPrint('   Looking for Service Type: $serviceType');
    debugPrint('   All Service Types in Skills Map: ${_serviceTypeSkills.keys.toList()}');
    debugPrint('   Available Skills: $availableSkills');
    debugPrint('   Skills Map Count: ${_serviceTypeSkills.length}');
    debugPrint('═══════════════════════════════════════');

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
                SkilledWorkerRegistrationScreen.skills,
                isFreelancer: widget.userData['serviceInfo']?['workerType'] ==
                    'Freelancer',
              ),
            ),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Select Your Skills',
                          style: GoogleFonts.poppins(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF1E1E1E),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Choose the skills that best describe your expertise',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _loadingSkills
                              ? Center(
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
                                        'Loading skills...',
                                        style: GoogleFonts.poppins(
                                          fontSize: 14,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      const SizedBox(height: 20),
                                    ],
                                  ),
                                )
                              : availableSkills.isEmpty
                                  ? Center(
                                      child: Column(
                                        children: [
                                          Icon(
                                            Icons.construction,
                                            size: 64,
                                            color: Colors.grey[400],
                                          ),
                                          const SizedBox(height: 16),
                                          Text(
                                            'No skills available for this service',
                                            style: GoogleFonts.poppins(
                                              fontSize: 16,
                                              color: Colors.grey[600],
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            'Skills will be loaded based on your selected service',
                                            style: GoogleFonts.poppins(
                                              fontSize: 14,
                                              color: Colors.grey[500],
                                            ),
                                            textAlign: TextAlign.center,
                                          ),
                                        ],
                                      ),
                                    )
                                  : Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: availableSkills.map((skill) {
                                        final isSelected =
                                            _selectedSkills.contains(skill);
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
                          
                          const SizedBox(height: 32),
                          
                          // Bio field
                          Text(
                            'Your Professional Bio',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              color: Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Share your professional background and what makes you unique',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: Colors.grey[600],
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _bioController,
                            maxLength: 500,
                            maxLines: 6,
                            decoration: InputDecoration(
                              hintText:
                                  'Tell potential clients about your experience, skills, and what sets you apart...',
                              hintStyle: GoogleFonts.poppins(
                                color: Colors.grey[400],
                                fontSize: 14,
                              ),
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
                                borderSide: const BorderSide(
                                  color: Color(0xFF003B73),
                                  width: 2,
                                ),
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.all(16),
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: ElevatedButton(
                onPressed: _selectedSkills.isEmpty || _loadingSkills
                    ? null
                    : () {
                        // Validate bio
                        final bioText = _bioController.text.trim();
                        if (bioText.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Please write a professional bio',
                                style: GoogleFonts.poppins(),
                              ),
                              backgroundColor: Colors.orange[700],
                            ),
                          );
                          return;
                        }

                        if (bioText.length < 20) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Your bio must be at least 20 characters',
                                style: GoogleFonts.poppins(),
                              ),
                              backgroundColor: Colors.orange[700],
                            ),
                          );
                          return;
                        }

                        final updatedUserData = {
                          ...widget.userData,
                          'skills': _selectedSkills.toList(),
                          'personalInfo': {
                            ...widget.userData['personalInfo'] ?? {},
                            'bioText': bioText,
                          },
                          // Ensure verificationData is preserved
                          'verificationData':
                              widget.userData['verificationData'] ?? {},
                        };

                        // DEBUG: Print what's being passed
                        debugPrint('═══════════════════════════════════════');
                        debugPrint('✅ SKILLS SELECTION - Data being passed:');
                        debugPrint('   Selected Skills: ${_selectedSkills.toList()}');
                        debugPrint('   Bio Text: $bioText');
                        debugPrint('   Updated UserData: $updatedUserData');
                        debugPrint('═══════════════════════════════════════');

                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ServiceWorkingHoursScreen(
                              userData: updatedUserData,
                            ),
                          ),
                        );
                      },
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
                  'Continue',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
