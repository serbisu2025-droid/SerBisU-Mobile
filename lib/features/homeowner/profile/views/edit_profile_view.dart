import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:io';
import 'package:shimmer/shimmer.dart';
import 'package:unicons/unicons.dart';
import 'package:settings_ui/settings_ui.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen>
    with AutomaticKeepAliveClientMixin {
  static const List<String> _genderOptions = ['Male', 'Female'];

  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _mobileNumberController = TextEditingController();
  final _ageController = TextEditingController();
  final _locationController = TextEditingController();

  String? _selectedGender;
  bool _isLoading = true;
  bool _isSaving = false;
  String _profileImageUrl = '';
  File? _imageFile;
  final ImagePicker _picker = ImagePicker();
  bool _hasLoadedInitialData = false;

  @override
  bool get wantKeepAlive => true; // Keep the state alive

  @override
  void initState() {
    super.initState();
    // Add listeners to update BigUserCard preview in real-time
    _firstNameController.addListener(() => setState(() {}));
    _lastNameController.addListener(() => setState(() {}));
    _mobileNumberController.addListener(() => setState(() {}));
    _loadUserData();
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _mobileNumberController.dispose();
    _ageController.dispose();
    _locationController.dispose();
    super.dispose();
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
            setState(() {
              _firstNameController.text = data['firstName'] ?? '';
              _lastNameController.text = data['lastName'] ?? '';
              _mobileNumberController.text = data['mobileNumber'] ?? '';
              _ageController.text = data['age']?.toString() ?? '';
              _selectedGender = data['gender'] as String?;
              _locationController.text = data['location'] ?? '';
              _profileImageUrl = data['profileImageUrl'] ?? '';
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

        // Continue with profile update even if image upload failed
        await FirebaseFirestore.instance
            .collection('homeowners')
            .doc(user.uid)
            .update({
          'firstName': _firstNameController.text.trim(),
          'lastName': _lastNameController.text.trim(),
          'mobileNumber': _mobileNumberController.text.trim(),
          'age': int.tryParse(_ageController.text.trim()) ?? 0,
          'gender': _selectedGender ?? '',
          'location': _locationController.text.trim(),
          'updatedAt': FieldValue.serverTimestamp(),
          if (imageUrl != null) 'profileImageUrl': imageUrl,
        });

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
                'location': _locationController.text.trim(),
                'profileImageUpdated': imageUrl != null,
              },
            },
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
          Get.back();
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
        title: Text(
          'Edit Profile',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFF003B73),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(UniconsLine.angle_left_b, color: Colors.white),
          onPressed: () => Get.back(),
        ),
      ),
      body: _isLoading && !_hasLoadedInitialData
          ? _buildLoadingShimmer()
          : Form(
              key: _formKey,
              child: SettingsList(
                physics: const AlwaysScrollableScrollPhysics(),
                lightTheme: const SettingsThemeData(
                  settingsListBackground: Color(0xFFF8F9FA),
                  settingsSectionBackground: Colors.white,
                ),
                sections: [
                  CustomSettingsSection(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      color: Colors.white, // Match section background
                      child: Column(
                        children: [
                          GestureDetector(
                            onTap: _pickImage,
                            child: Stack(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black12,
                                        blurRadius: 10,
                                        offset: Offset(0, 5),
                                      ),
                                    ],
                                  ),
                                  child: CircleAvatar(
                                    radius: 50,
                                    backgroundColor: Colors.grey[200],
                                    backgroundImage: _imageFile != null
                                        ? FileImage(_imageFile!)
                                        : (_profileImageUrl.isNotEmpty
                                            ? NetworkImage(_profileImageUrl)
                                            : null) as ImageProvider?,
                                    child: _imageFile == null &&
                                            _profileImageUrl.isEmpty
                                        ? Icon(
                                            UniconsLine.user,
                                            size: 50,
                                            color: const Color(0xFF003B73),
                                          )
                                        : null,
                                  ),
                                ),
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.amber,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                    ),
                                    child: const Icon(
                                      UniconsLine.camera_plus,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            "${_firstNameController.text} ${_lastNameController.text}",
                            style: GoogleFonts.poppins(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF003B73),
                            ),
                          ),
                          Text(
                            _mobileNumberController.text.isNotEmpty
                                ? _mobileNumberController.text
                                : "No number provided",
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SettingsSection(
                    title: Text(
                      'Personal Information',
                      style: GoogleFonts.poppins(
                        color: const Color(0xFF003B73),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    tiles: [
                      _buildSettingsInputTile(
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
                      _buildSettingsInputTile(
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
                    ],
                  ),
                  SettingsSection(
                    title: Text(
                      'Contact Information',
                      style: GoogleFonts.poppins(
                        color: const Color(0xFF003B73),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    tiles: [
                      _buildSettingsInputTile(
                        controller: _mobileNumberController,
                        label: 'Mobile Number',
                        prefixIcon: UniconsLine.phone,
                        keyboardType: TextInputType.phone,
                        enabled: false,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter your mobile number';
                          }
                          bool isValidPhFormat = false;
                          if (value.startsWith('+63') && value.length == 12) {
                            isValidPhFormat =
                                RegExp(r'^\+63[0-9]{9}$').hasMatch(value);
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
                    ],
                  ),
                  SettingsSection(
                    title: Text(
                      'Additional Information',
                      style: GoogleFonts.poppins(
                        color: const Color(0xFF003B73),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    tiles: [
                      _buildSettingsInputTile(
                        controller: _ageController,
                        label: 'Age',
                        prefixIcon: UniconsLine.calendar_alt,
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter your age';
                          }
                          final age = int.tryParse(value);
                          if (age == null || age < 18) {
                            return 'You must be at least 18 years old';
                          }
                          return null;
                        },
                      ),
                      CustomSettingsTile(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          child: DropdownButtonFormField<String>(
                            value: _selectedGender,
                            decoration: InputDecoration(
                              labelText: 'Gender',
                              labelStyle: GoogleFonts.poppins(
                                color: const Color(0xFF666666),
                              ),
                              prefixIcon: const Icon(
                                Icons.wc,
                                color: Color(0xFF003B73),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide:
                                    const BorderSide(color: Color(0xFFE0E0E0)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide:
                                    const BorderSide(color: Color(0xFFE0E0E0)),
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
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 16,
                              ),
                            ),
                            items: _genderOptions
                                .map((String value) =>
                                    DropdownMenuItem<String>(
                                      value: value,
                                      child: Text(
                                        value,
                                        style: GoogleFonts.poppins(
                                          fontSize: 16,
                                          color: const Color(0xFF1E1E1E),
                                        ),
                                      ),
                                    ))
                                .toList(),
                            onChanged: (String? value) {
                              setState(() {
                                _selectedGender = value;
                              });
                            },
                          ),
                        ),
                      ),
                      _buildSettingsInputTile(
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
                  // Add extra space at the bottom for the FAB/BottomBar
                  CustomSettingsSection(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: 24, horizontal: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ElevatedButton(
                            onPressed: _isSaving ? null : _saveProfile,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF003B73),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 48, vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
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
                        ],
                      ),
                    ),
                  ),
                  CustomSettingsSection(
                    child: const SizedBox(height: 40),
                  ),
                ],
              ),
            ),
    );
  }

  AbstractSettingsTile _buildSettingsInputTile({
    required TextEditingController controller,
    required String label,
    required IconData prefixIcon,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    bool enabled = true,
  }) {
    return SettingsTile(
      leading: Icon(prefixIcon, color: const Color(0xFF003B73)),
      title: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        validator: validator,
        enabled: enabled,
        style: GoogleFonts.poppins(
            fontSize: 15,
            color: enabled ? const Color(0xFF1E1E1E) : Colors.grey[600]),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: GoogleFonts.poppins(color: Colors.grey[600], fontSize: 13),
          hintText: label,
          hintStyle: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 13),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          errorBorder: InputBorder.none,
          focusedErrorBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 0),
          isDense: true,
          suffixIcon: !enabled
              ? const Icon(Icons.lock_outline, size: 16, color: Colors.grey)
              : null,
        ),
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
