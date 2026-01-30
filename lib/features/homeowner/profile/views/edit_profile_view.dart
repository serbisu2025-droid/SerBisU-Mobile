import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:io';
import 'package:shimmer/shimmer.dart';
import 'package:unicons/unicons.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen>
    with AutomaticKeepAliveClientMixin {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _mobileNumberController = TextEditingController();
  final _dateOfBirthController = TextEditingController();
  final _locationController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  String _profileImageUrl = '';
  File? _imageFile;
  final ImagePicker _picker = ImagePicker();
  bool _hasLoadedInitialData = false;

  /// Initial values from Firestore; only changed fields are sent on save.
  String _initialFirstName = '';
  String _initialLastName = '';
  String _initialMobileNumber = '';
  String _initialDateOfBirth = '';
  String _initialLocation = '';
  String _initialProfileImageUrl = '';

  @override
  bool get wantKeepAlive => true; // Keep the state alive

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _mobileNumberController.dispose();
    _dateOfBirthController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  /// Calculate age from date of birth (ISO or YYYY/MM/DD). Same logic as skilled worker registration.
  int _calculateAge(String? dateOfBirth) {
    if (dateOfBirth == null || dateOfBirth.isEmpty) return 0;
    try {
      final DateTime birthDate = DateTime.parse(
        dateOfBirth.contains('/')
            ? _parseDisplayDateToIso(dateOfBirth)
            : dateOfBirth,
      );
      final DateTime today = DateTime.now();
      int age = today.year - birthDate.year;
      final bool hasHadBirthdayThisYear = today.month > birthDate.month ||
          (today.month == birthDate.month && today.day >= birthDate.day);
      if (!hasHadBirthdayThisYear) age--;
      return age.clamp(0, 150);
    } catch (_) {
      return 0;
    }
  }

  /// Parse display date YYYY/MM/DD to ISO string.
  String _parseDisplayDateToIso(String displayDate) {
    final parts = displayDate.trim().split('/');
    if (parts.length != 3) return displayDate;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return displayDate;
    final d = DateTime(year, month, day);
    return d.toIso8601String();
  }

  /// Validate that user is at least 18 years old from date of birth.
  bool _isAtLeast18(DateTime? date) {
    if (date == null) return false;
    final today = DateTime.now();
    final eighteenYearsAgo = DateTime(today.year - 18, today.month, today.day);
    return date.isBefore(eighteenYearsAgo) ||
        date.isAtSameMomentAs(eighteenYearsAgo);
  }

  Future<void> _loadUserData() async {
    if (!mounted) return;

    // Only show loading indicator on first load
    if (!_hasLoadedInitialData) {
      setState(() => _isLoading = true);
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final userData = await FirebaseFirestore.instance
            .collection('homeowners')
            .doc(user.uid)
            .get();

        if (userData.exists && mounted) {
          final data = userData.data();
          if (data != null) {
            final first = data['firstName'] ?? '';
            final last = data['lastName'] ?? '';
            final mobile = data['mobileNumber'] ?? '';
            final loc = data['location'] ?? '';
            final img = data['profileImageUrl'] ?? '';
            // Prefer dateOfBirth (ISO); format for display as YYYY/MM/DD
            String dobDisplay = '';
            String dobInitial = '';
            final dobRaw = data['dateOfBirth']?.toString();
            if (dobRaw != null && dobRaw.isNotEmpty) {
              try {
                final dt = DateTime.parse(dobRaw);
                dobDisplay =
                    '${dt.year}/${dt.month.toString().padLeft(2, '0')}/${dt.day.toString().padLeft(2, '0')}';
                dobInitial =
                    dobRaw.contains('T') ? dobRaw : dt.toIso8601String();
              } catch (_) {}
            }
            setState(() {
              _firstNameController.text = first;
              _lastNameController.text = last;
              _mobileNumberController.text = mobile;
              _dateOfBirthController.text = dobDisplay;
              _locationController.text = loc;
              _profileImageUrl = img;
              _initialFirstName = first;
              _initialLastName = last;
              _initialMobileNumber = mobile;
              _initialDateOfBirth = dobInitial;
              _initialLocation = loc;
              _initialProfileImageUrl = img;
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasLoadedInitialData = true;
        });
      }
    }
  }

  Future<void> _pickImage() async {
    final XFile? pickedFile = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1000,
      maxHeight: 1000,
      imageQuality: 85,
    );

    if (pickedFile != null) {
      setState(() {
        _imageFile = File(pickedFile.path);
      });
    }
  }

  Future<String?> _uploadImage() async {
    if (_imageFile == null) return _profileImageUrl;

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;

      // Add debug print to track progress
      debugPrint('Starting image upload...');

      // Reduce image size before uploading
      final File compressedFile = await _compressImage(_imageFile!);

      final storageRef = FirebaseStorage.instance
          .ref()
          .child('profile_images')
          .child('${user.uid}_${DateTime.now().millisecondsSinceEpoch}.jpg');

      // Track upload progress
      final uploadTask = storageRef.putFile(compressedFile);
      uploadTask.snapshotEvents.listen((TaskSnapshot snapshot) {
        final progress =
            (snapshot.bytesTransferred / snapshot.totalBytes) * 100;
        debugPrint('Upload progress: $progress%');
      });

      // Wait for upload to complete
      await uploadTask;
      debugPrint('Upload completed');

      final downloadUrl = await storageRef.getDownloadURL();
      debugPrint('Download URL obtained: $downloadUrl');

      return downloadUrl;
    } catch (e) {
      debugPrint('Error uploading image: $e');
      return null;
    }
  }

  // Add this helper method to compress images
  Future<File> _compressImage(File file) async {
    debugPrint('Original file size: ${await file.length()} bytes');
    // For simplicity, we're just returning the original file
    // In a real app, you would use a package like flutter_image_compress
    return file;
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        // Set a timeout for the upload
        String? imageUrl;
        try {
          imageUrl = await _uploadImage().timeout(
            const Duration(seconds: 30),
            onTimeout: () {
              debugPrint('Image upload timed out');
              return null;
            },
          );
        } catch (e) {
          debugPrint('Error during image upload: $e');
        }

        // Update only changed fields so existing fields (e.g. coordinates) are not overwritten
        final first = _firstNameController.text.trim();
        final last = _lastNameController.text.trim();
        final mobile = _mobileNumberController.text.trim();
        final loc = _locationController.text.trim();
        final dobDisplay = _dateOfBirthController.text.trim();
        String dobIso = '';
        if (dobDisplay.isNotEmpty) {
          dobIso = dobDisplay.contains('T')
              ? dobDisplay
              : _parseDisplayDateToIso(dobDisplay);
        }

        final Map<String, dynamic> updateData = {};
        if (first != _initialFirstName) updateData['firstName'] = first;
        if (last != _initialLastName) updateData['lastName'] = last;
        if (mobile != _initialMobileNumber) updateData['mobileNumber'] = mobile;
        if (dobDisplay.isNotEmpty && dobIso != _initialDateOfBirth) {
          updateData['dateOfBirth'] = dobIso;
          updateData['age'] = _calculateAge(dobIso);
        }
        if (loc != _initialLocation) updateData['location'] = loc;
        if (imageUrl != null && imageUrl != _initialProfileImageUrl) {
          updateData['profileImageUrl'] = imageUrl;
        }
        if (updateData.isNotEmpty) {
          updateData['updatedAt'] = FieldValue.serverTimestamp();
          await FirebaseFirestore.instance
              .collection('homeowners')
              .doc(user.uid)
              .update(updateData);
        }

        // Log the profile update event
        try {
          await FirebaseFirestore.instance.collection('logs').add({
            'userId': user.uid,
            'event': 'Profile Updated',
            'level': 'INFO',
            'category': 'Profile',
            'source': 'Mobile App',
            'ipAddress': 'Mobile Device',
            'userAgent': 'Flutter App',
            'timestamp': FieldValue.serverTimestamp(),
            'details': {
              'email': user.email,
              'displayName':
                  '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}',
              'userType': 'Homeowner',
              'deviceInfo': 'Mobile Device',
              'fieldsUpdated': {
                'firstName': _firstNameController.text.trim(),
                'lastName': _lastNameController.text.trim(),
                'mobileNumber': _mobileNumberController.text.trim(),
                'dateOfBirth': _dateOfBirthController.text.trim(),
                'age': _calculateAge(_dateOfBirthController.text
                        .trim()
                        .isNotEmpty
                    ? _parseDisplayDateToIso(_dateOfBirthController.text.trim())
                    : null),
                'location': _locationController.text.trim(),
                'profileImageUpdated': imageUrl != null,
              }
            }
          });
        } catch (e) {
          debugPrint('Error logging profile update: $e');
          // Continue even if logging fails
        }

        if (mounted) {
          Fluttertoast.showToast(
            msg: 'Profile updated successfully',
            toastLength: Toast.LENGTH_SHORT,
            gravity: ToastGravity.BOTTOM,
            backgroundColor: Colors.green,
            textColor: Colors.white,
          );
          Navigator.pop(context);
        }
      }
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Error updating profile: ${e.toString()}',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Required for AutomaticKeepAliveClientMixin

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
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
          icon: const Icon(UniconsLine.angle_left_b, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Edit Profile',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: _isLoading && !_hasLoadedInitialData
          ? _buildLoadingShimmer()
          : SingleChildScrollView(
              child: Column(
                children: [
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        GestureDetector(
                          onTap: _pickImage,
                          child: Stack(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: const Color(0xFF003B73)
                                        .withValues(alpha: 0.1),
                                    width: 2,
                                  ),
                                ),
                                child: CircleAvatar(
                                  radius: 50,
                                  backgroundColor: Colors.grey[200],
                                  backgroundImage: _imageFile != null
                                      ? FileImage(_imageFile!)
                                      : _profileImageUrl.isNotEmpty
                                          ? NetworkImage(_profileImageUrl)
                                              as ImageProvider
                                          : null,
                                  child: (_imageFile == null &&
                                          _profileImageUrl.isEmpty)
                                      ? Icon(
                                          UniconsLine.user,
                                          size: 50,
                                          color: const Color(0xFF003B73),
                                        )
                                      : null,
                                ),
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF003B73),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: Colors.white, width: 2),
                                  ),
                                  child: const Icon(
                                    UniconsLine.camera,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 32),
                        Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildSectionTitle('Personal Information'),
                              const SizedBox(height: 16),
                              _buildTextField(
                                controller: _firstNameController,
                                label: 'First Name',
                                prefixIcon: UniconsLine.user,
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter your first name';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 16),
                              _buildTextField(
                                controller: _lastNameController,
                                label: 'Last Name',
                                prefixIcon: UniconsLine.user,
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter your last name';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 24),
                              _buildSectionTitle('Contact Information'),
                              const SizedBox(height: 16),
                              _buildTextField(
                                controller: _mobileNumberController,
                                label: 'Mobile Number',
                                prefixIcon: UniconsLine.phone,
                                keyboardType: TextInputType.phone,
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter your mobile number';
                                  }

                                  // Check for Philippine mobile number format
                                  // Accept both +639XXXXXXXXX (12 chars) and 09XXXXXXXXX (11 chars)
                                  bool isValidPhFormat = false;

                                  if (value.startsWith('+63') &&
                                      value.length == 12) {
                                    isValidPhFormat = RegExp(r'^\+63[0-9]{9}$')
                                        .hasMatch(value);
                                  } else if (value.startsWith('09') &&
                                      value.length == 11) {
                                    isValidPhFormat =
                                        RegExp(r'^09[0-9]{9}$').hasMatch(value);
                                  }

                                  if (!isValidPhFormat) {
                                    return 'Please enter a valid Philippine mobile number\n(09XXXXXXXXX or +639XXXXXXXXX)';
                                  }

                                  return null;
                                },
                              ),
                              const SizedBox(height: 24),
                              _buildSectionTitle('Additional Information'),
                              const SizedBox(height: 16),
                              TextFormField(
                                controller: _dateOfBirthController,
                                readOnly: true,
                                decoration: InputDecoration(
                                  labelText: 'Date of Birth',
                                  hintText: 'Select your date of birth',
                                  prefixIcon: const Icon(
                                    UniconsLine.calendar_alt,
                                    color: Color(0xFF003B73),
                                  ),
                                  suffixIcon: IconButton(
                                    icon: const Icon(Icons.calendar_today),
                                    onPressed: () async {
                                      final DateTime? pickedDate =
                                          await showDatePicker(
                                        context: context,
                                        initialDate: _dateOfBirthController
                                                .text.isEmpty
                                            ? DateTime.now().subtract(
                                                const Duration(days: 365 * 18))
                                            : (() {
                                                final p = _dateOfBirthController
                                                    .text
                                                    .trim()
                                                    .split('/');
                                                if (p.length != 3)
                                                  return DateTime.now();
                                                final y = int.tryParse(p[0]);
                                                final m = int.tryParse(p[1]);
                                                final d = int.tryParse(p[2]);
                                                if (y == null ||
                                                    m == null ||
                                                    d == null)
                                                  return DateTime.now();
                                                return DateTime(y, m, d);
                                              })(),
                                        firstDate: DateTime(1900),
                                        lastDate: DateTime.now(),
                                      );
                                      if (pickedDate != null) {
                                        if (!_isAtLeast18(pickedDate)) {
                                          if (mounted) {
                                            Fluttertoast.showToast(
                                              msg:
                                                  'You must be at least 18 years old',
                                              backgroundColor: Colors.red,
                                              textColor: Colors.white,
                                            );
                                          }
                                          return;
                                        }
                                        setState(() {
                                          _dateOfBirthController.text =
                                              '${pickedDate.year}/${pickedDate.month.toString().padLeft(2, '0')}/${pickedDate.day.toString().padLeft(2, '0')}';
                                        });
                                      }
                                    },
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                        color: Color(0xFFE0E0E0)),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                        color: Color(0xFF003B73), width: 2),
                                  ),
                                  errorBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    borderSide:
                                        const BorderSide(color: Colors.red),
                                  ),
                                  filled: true,
                                  fillColor: Colors.white,
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 16),
                                ),
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please select your date of birth';
                                  }
                                  final iso = _parseDisplayDateToIso(value);
                                  DateTime? birthDate;
                                  try {
                                    birthDate = DateTime.parse(iso);
                                  } catch (_) {}
                                  if (birthDate == null ||
                                      !_isAtLeast18(birthDate)) {
                                    return 'You must be at least 18 years old';
                                  }
                                  return null;
                                },
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  color: const Color(0xFF1E1E1E),
                                ),
                              ),
                              if (_dateOfBirthController.text.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Age: ${_calculateAge(_parseDisplayDateToIso(_dateOfBirthController.text.trim()))} years',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    color: Colors.grey[700],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),
                              _buildTextField(
                                controller: _locationController,
                                label: 'Location',
                                prefixIcon: UniconsLine.location_point,
                                validator: (value) {
                                  if (value == null || value.isEmpty) {
                                    return 'Please enter your location';
                                  }
                                  return null;
                                },
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: _isLoading
          ? null
          : Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF003B73),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  minimumSize: const Size(double.infinity, 50),
                ),
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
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
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.poppins(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: const Color(0xFF003B73),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData prefixIcon,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      style: GoogleFonts.poppins(
        fontSize: 15,
        color: const Color(0xFF1E1E1E),
      ),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.poppins(
          color: Colors.grey[600],
          fontSize: 14,
        ),
        prefixIcon: Icon(
          prefixIcon,
          color: const Color(0xFF003B73),
          size: 20,
        ),
        filled: true,
        fillColor: Colors.grey[50],
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF003B73), width: 1),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 1),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
    );
  }

  Widget _buildLoadingShimmer() {
    return SingleChildScrollView(
      child: Container(
        color: Colors.white,
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Shimmer.fromColors(
                baseColor: Colors.grey[300]!,
                highlightColor: Colors.grey[100]!,
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),
            ...List.generate(
              5,
              (index) => Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Container(
                        width: 120,
                        height: 20,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Container(
                        width: double.infinity,
                        height: 50,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
