import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:shimmer/shimmer.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'phone_verification_view.dart';

class PersonalInformationScreen extends StatefulWidget {
  const PersonalInformationScreen({super.key});

  @override
  State<PersonalInformationScreen> createState() =>
      _PersonalInformationScreenState();
}

class _PersonalInformationScreenState extends State<PersonalInformationScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = true;
  bool _isSaving = false;
  String _profileImageUrl = '';
  File? _imageFile;
  final ImagePicker _picker = ImagePicker();
  bool _isFreelancer = false;

  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _dateOfBirthController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();
  final TextEditingController _serviceTypeController = TextEditingController();
  final TextEditingController _mobileController = TextEditingController();
  String _originalPhoneNumber = '';
  String _verifiedPhoneNumber = '';

  // Location-related variables
  LatLng? _currentLocation;
  LatLng? _selectedLocation;
  List<dynamic> _places = [];
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _dateOfBirthController.dispose();
    _addressController.dispose();
    _emailController.dispose();
    _bioController.dispose();
    _serviceTypeController.dispose();
    _mobileController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final doc = await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(user.uid)
            .get();

        if (doc.exists && mounted) {
          final data = doc.data();
          if (data != null) {
            final personalInfo = data['personalInfo'] ?? {};
            final serviceInfo = data['serviceInfo'] ?? {};

            // Format date of birth for display
            String formattedDateOfBirth = '';
            if (personalInfo['dateOfBirth'] != null &&
                personalInfo['dateOfBirth'].isNotEmpty) {
              try {
                // Handle both ISO format and already formatted dates
                DateTime dateTime;
                if (personalInfo['dateOfBirth'].contains('T')) {
                  // ISO format from service_worker_bio_screen.dart
                  dateTime = DateTime.parse(personalInfo['dateOfBirth']);
                } else {
                  // Already formatted date
                  dateTime = DateTime.parse(personalInfo['dateOfBirth']);
                }
                formattedDateOfBirth =
                    "${dateTime.year}/${dateTime.month.toString().padLeft(2, '0')}/${dateTime.day.toString().padLeft(2, '0')}";
              } catch (e) {
                // If parsing fails, use the original value
                formattedDateOfBirth = personalInfo['dateOfBirth'];
              }
            }

            // Extract location data from nested structure
            final locationData = data['location'] ?? {};
            final coordinates = data['coordinates'];

            // Set location coordinates
            if (coordinates is GeoPoint) {
              _selectedLocation =
                  LatLng(coordinates.latitude, coordinates.longitude);
            } else if (locationData is Map) {
              final lat = locationData['lat'] ?? locationData['latitude'];
              final lng = locationData['lng'] ??
                  locationData['longitude'] ??
                  locationData['long'];
              if (lat is num && lng is num) {
                _selectedLocation = LatLng(lat.toDouble(), lng.toDouble());
              }
            }

            setState(() {
              _fullNameController.text = personalInfo['fullName'] ?? '';
              _dateOfBirthController.text = formattedDateOfBirth;
              _addressController.text =
                  personalInfo['address'] ?? locationData['address'] ?? '';
              _emailController.text = user.email ?? '';
              final String loadedMobile = (personalInfo['mobileNumber'] ??
                  personalInfo['phoneNumber'] ??
                  '') as String;
              _mobileController.text = loadedMobile;
              _originalPhoneNumber = loadedMobile;
              _verifiedPhoneNumber = loadedMobile;
              _bioController.text = serviceInfo['bio'] ?? '';
              _serviceTypeController.text = serviceInfo['serviceType'] ?? '';
              _profileImageUrl = data['profileImage'] ?? '';
              _isLoading = false;
              _isFreelancer = serviceInfo['workerType'] == 'Freelancer';
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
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

      final storageRef = FirebaseStorage.instance
          .ref()
          .child('skilled_worker_profiles')
          .child('${user.uid}_${DateTime.now().millisecondsSinceEpoch}.jpg');

      final uploadTask = storageRef.putFile(_imageFile!);
      await uploadTask;

      return await storageRef.getDownloadURL();
    } catch (e) {
      debugPrint('Error uploading image: $e');
      return null;
    }
  }

  /// Check internet connectivity
  Future<bool> _isInternetAvailable() async {
    var connectivityResult = await Connectivity().checkConnectivity();
    return connectivityResult.isNotEmpty &&
        connectivityResult.any((result) => result != ConnectivityResult.none);
  }

  /// Get current location
  Future<void> _getCurrentLocation() async {
    try {
      if (!await _isInternetAvailable()) {
        _showErrorDialog("No internet connection. Please check your network.");
        return;
      }

      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showErrorDialog("Location services are disabled. Please enable GPS.");
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.whileInUse ||
          permission == LocationPermission.always) {
        Position position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high);

        setState(() {
          _currentLocation = LatLng(position.latitude, position.longitude);
          _selectedLocation = _currentLocation;
        });
      } else {
        _showErrorDialog("Location permission denied. Enable it in settings.");
      }
    } catch (e) {
      _showErrorDialog("Error getting location: $e");
    }
  }

  /// Search places using Cloud Function
  void _searchPlaces(String query) {
    if (query.isEmpty) {
      setState(() => _places = []);
      return;
    }

    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final url = Uri.parse(
          "https://us-central1-serbisu-d3fef.cloudfunctions.net/maps/places?input=$query");

      try {
        final response = await http.get(url);
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          setState(() => _places = data['predictions'] ?? []);
        } else {
          debugPrint(
              "Error: ${response.statusCode} - ${response.reasonPhrase}");
        }
      } catch (e) {
        debugPrint("Network Error: $e");
      }
    });
  }

  /// Select a place and update the address field
  void _selectPlace(String placeId, String description) async {
    _addressController.text = description;

    final url = Uri.parse(
        "https://us-central1-serbisu-d3fef.cloudfunctions.net/maps/place-details?place_id=$placeId");

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true && data['result'] != null) {
          final location = data['result']?['geometry']?['location'];

          if (location != null) {
            final double lat = location['lat'];
            final double lng = location['lng'];

            setState(() {
              _selectedLocation = LatLng(lat, lng);
              _places = [];
            });
          }
        } else {
          debugPrint("Failed to fetch place details: ${data['error']}");
        }
      } else {
        debugPrint("Failed to fetch place details: ${response.statusCode}");
      }
    } catch (e) {
      debugPrint("Error fetching place details: $e");
    }
  }

  /// Show error dialog
  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Location Error'),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  /// Handle phone number change with OTP verification
  void _handlePhoneNumberChange() {
    final newPhoneNumber = _mobileController.text.trim();

    if (newPhoneNumber.isEmpty) {
      Fluttertoast.showToast(
        msg: 'Please enter a phone number',
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
      return;
    }

    if (newPhoneNumber == _originalPhoneNumber) {
      Fluttertoast.showToast(
        msg: 'This is already your current phone number',
        backgroundColor: Colors.orange,
        textColor: Colors.white,
      );
      return;
    }

    // Show OTP verification screen
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PhoneVerificationScreen(
          newPhoneNumber: newPhoneNumber,
          onVerificationSuccess: () {
            // Update both original and verified phone numbers after successful verification
            setState(() {
              _originalPhoneNumber = newPhoneNumber;
              _verifiedPhoneNumber = newPhoneNumber;
            });
            Fluttertoast.showToast(
              msg: 'Phone number updated successfully',
              backgroundColor: Colors.green,
              textColor: Colors.white,
            );
          },
        ),
      ),
    );
  }

  /// Show location picker dialog
  void _showLocationPicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SizedBox(
        height: MediaQuery.of(context).size.height * 0.8,
        child: Column(
          children: [
            // Top search bar
            Container(
              padding: const EdgeInsets.only(
                  top: 20, left: 16, right: 16, bottom: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF87CEEB),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
              ),
              child: Column(
                children: [
                  // Close and GPS buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withAlpha(26),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.close, color: Colors.black54),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withAlpha(26),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.gps_fixed, color: Colors.red),
                          onPressed: () {
                            _getCurrentLocation();
                            Navigator.pop(context);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // Search field
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: Colors.grey[200],
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back,
                              color: Colors.black54),
                          onPressed: () => Navigator.pop(context),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _addressController,
                            onChanged: _searchPlaces,
                            decoration: InputDecoration(
                              hintText: 'Enter your service address',
                              hintStyle: GoogleFonts.poppins(
                                color: Colors.grey[600],
                              ),
                              border: InputBorder.none,
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 16),
                            ),
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                            ),
                            autofocus: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Results or empty state
            Expanded(
              child: _places.isNotEmpty
                  ? ListView.separated(
                      padding: EdgeInsets.zero,
                      itemCount: _places.length,
                      separatorBuilder: (context, index) => Divider(
                        height: 1,
                        color: Colors.grey[300],
                        indent: 56,
                      ),
                      itemBuilder: (context, index) {
                        final place = _places[index];
                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 12),
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.grey[100],
                            ),
                            child: const Icon(
                              Icons.location_on_outlined,
                              color: Colors.black54,
                              size: 24,
                            ),
                          ),
                          title: Text(
                            place['description'] ?? '',
                            style: GoogleFonts.poppins(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          onTap: () {
                            _selectPlace(
                              place['place_id'],
                              place['description'],
                            );
                            Navigator.pop(context);
                          },
                        );
                      },
                    )
                  : Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 64,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Enter an address to search\nfor your service location',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              color: Colors.grey[600],
                              height: 1.4,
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

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        String? imageUrl = _profileImageUrl;
        if (_imageFile != null) {
          imageUrl = await _uploadImage();
        }

        // Convert formatted date back to ISO format for storage
        String dateOfBirthToSave = _dateOfBirthController.text;
        if (_dateOfBirthController.text.isNotEmpty) {
          try {
            // Parse the formatted date (YYYY/MM/DD) and convert to ISO format
            final parts = _dateOfBirthController.text.split('/');
            if (parts.length == 3) {
              final year = int.parse(parts[0]);
              final month = int.parse(parts[1]);
              final day = int.parse(parts[2]);
              final dateTime = DateTime(year, month, day);
              dateOfBirthToSave = dateTime.toIso8601String();
            }
          } catch (e) {
            // If parsing fails, keep the original value
            debugPrint('Error parsing date: $e');
          }
        }

        // Prepare location data to match registration format
        Map<String, dynamic> locationData = {};
        Map<String, dynamic> coordinatesData = {};

        if (_selectedLocation != null) {
          // Create location object with nested structure like in registration
          locationData = {
            'location': {
              'lat': _selectedLocation!.latitude,
              'lng': _selectedLocation!.longitude,
              'address': _addressController.text,
            }
          };
          coordinatesData = {
            'coordinates': GeoPoint(
              _selectedLocation!.latitude,
              _selectedLocation!.longitude,
            ),
          };
        } else if (_addressController.text.isNotEmpty) {
          // If no location selected but address is provided, save address only
          locationData = {
            'location': {
              'address': _addressController.text,
            }
          };
        }

        // Use dot notation so only these fields are updated; other personalInfo
        // fields (e.g. age, gender) are preserved and not replaced.
        final Map<String, dynamic> updateData = {
          'personalInfo.fullName': _fullNameController.text,
          'personalInfo.dateOfBirth': dateOfBirthToSave,
          'personalInfo.address': _addressController.text,
          'personalInfo.mobileNumber': _mobileController.text,
          'serviceInfo.bio': _bioController.text.trim(),
          'serviceInfo.serviceType': _serviceTypeController.text.trim(),
        };
        if (imageUrl != null && imageUrl.isNotEmpty) {
          updateData['profileImage'] = imageUrl;
        }
        updateData.addAll(locationData);
        updateData.addAll(coordinatesData);

        await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(user.uid)
            .update(updateData);

        if (mounted) {
          Fluttertoast.showToast(
            msg: 'Your profile has been updated successfully',
            toastLength: Toast.LENGTH_SHORT,
            gravity: ToastGravity.BOTTOM,
            backgroundColor: Colors.green,
            textColor: Colors.white,
          );
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      if (mounted) {
        Fluttertoast.showToast(
          msg: 'Something went wrong while updating your profile',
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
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
        title: Text(
          _isFreelancer ? 'Personal Information' : 'Representative Information',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Profile image skeleton
                  Center(
                    child: Container(
                      width: 100,
                      height: 100,
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Section header skeleton
                  Container(
                    width: 180,
                    height: 22,
                    color: Colors.grey[200],
                  ),
                  const SizedBox(height: 16),

                  // Form fields skeletons
                  ...List.generate(
                    6,
                    (index) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 80,
                          height: 16,
                          color: Colors.grey[200],
                          margin: const EdgeInsets.only(bottom: 8),
                        ),
                        Container(
                          width: double.infinity,
                          height: 50,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[300]!),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),

                  // Bio section skeleton
                  Container(
                    width: 80,
                    height: 16,
                    color: Colors.grey[200],
                    margin: const EdgeInsets.only(bottom: 8),
                  ),
                  Container(
                    width: double.infinity,
                    height: 180,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[300]!),
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Save button skeleton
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
          : SafeArea(
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: GestureDetector(
                          onTap: _pickImage,
                          child: Stack(
                            children: [
                              CircleAvatar(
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
                                        _isFreelancer
                                            ? Icons.person
                                            : Icons.business,
                                        size: 40,
                                        color: const Color(0xFF003B73),
                                      )
                                    : null,
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF003B73),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: Colors.white, width: 2),
                                  ),
                                  child: const Icon(
                                    Icons.camera_alt,
                                    size: 16,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                      Text(
                        _isFreelancer
                            ? 'Personal Information'
                            : 'Representative Information',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF003B73),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildTextField(
                        'Full Name',
                        _fullNameController,
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please enter your full name';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _dateOfBirthController,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: 'Date of Birth',
                          labelStyle: GoogleFonts.poppins(
                            color: const Color(0xFF666666),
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
                                color: Color(0xFF0074B7), width: 2),
                          ),
                          errorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: Colors.red),
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.calendar_today),
                            onPressed: () async {
                              final DateTime? pickedDate = await showDatePicker(
                                context: context,
                                initialDate: DateTime.now(),
                                firstDate: DateTime(1900),
                                lastDate: DateTime.now(),
                              );
                              if (pickedDate != null) {
                                setState(() {
                                  _dateOfBirthController.text =
                                      "${pickedDate.year}/${pickedDate.month.toString().padLeft(2, '0')}/${pickedDate.day.toString().padLeft(2, '0')}";
                                });
                              }
                            },
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 16),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please select your date of birth';
                          }
                          return null;
                        },
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: const Color(0xFF1E1E1E),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildAddressField(),
                      const SizedBox(height: 16),
                      _buildTextField(
                        'Email',
                        _emailController,
                        enabled: false,
                      ),
                      const SizedBox(height: 16),
                      _buildPhoneNumberField(),
                      const SizedBox(height: 16),
                      _buildTextField(
                        'Service Type',
                        _serviceTypeController,
                        enabled: false,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'About You',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: _bioController,
                        maxLength: 150,
                        maxLines: 8,
                        decoration: InputDecoration(
                          hintText:
                              'Share your professional background, skills, and what makes you unique...',
                          hintStyle: GoogleFonts.poppins(
                            color: Colors.grey[400],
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
                                color: Color(0xFF0074B7), width: 2),
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.all(16),
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Please write a bio';
                          }
                          if (value.isEmpty) {
                            return 'Bio should not be empty';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 32),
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
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildAddressField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Service Address',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF666666),
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: _addressController,
          validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
          decoration: InputDecoration(
            hintText: 'Enter your service address',
            hintStyle: GoogleFonts.poppins(
              color: Colors.grey[400],
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFF0074B7), width: 2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Colors.red),
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            suffixIcon: IconButton(
              icon: const Icon(Icons.location_on),
              onPressed: _showLocationPicker,
              tooltip: 'Pick Location',
            ),
          ),
          style: GoogleFonts.poppins(
            fontSize: 16,
            color: const Color(0xFF1E1E1E),
          ),
        ),
      ],
    );
  }

  Widget _buildPhoneNumberField() {
    final currentPhone = _mobileController.text.trim();
    final hasChanged = currentPhone != _verifiedPhoneNumber;
    final needsVerification = hasChanged && currentPhone.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Mobile Number',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: const Color(0xFF666666),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _mobileController,
                keyboardType: TextInputType.phone,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please enter your mobile number';
                  }
                  if (value.length < 10) {
                    return 'Please enter a valid mobile number';
                  }
                  return null;
                },
                decoration: InputDecoration(
                  hintText: 'Enter your mobile number',
                  hintStyle: GoogleFonts.poppins(
                    color: Colors.grey[400],
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: Color(0xFF0074B7), width: 2),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.red),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  color: const Color(0xFF1E1E1E),
                ),
                onChanged: (value) {
                  setState(() {}); // Rebuild to show/hide verify button
                },
              ),
            ),
            if (needsVerification) ...[
              const SizedBox(width: 12),
              ElevatedButton(
                onPressed: _handlePhoneNumberChange,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF003B73),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
                child: Text(
                  'Verify',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
        if (needsVerification) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                Icons.info_outline,
                size: 16,
                color: Colors.orange[600],
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Phone number changed. Please verify to update.',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.orange[600],
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller, {
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    bool enabled = true,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      enabled: enabled,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.poppins(
          color: const Color(0xFF666666),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF0074B7), width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red),
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      style: GoogleFonts.poppins(
        fontSize: 16,
        color: const Color(0xFF1E1E1E),
      ),
    );
  }
}
