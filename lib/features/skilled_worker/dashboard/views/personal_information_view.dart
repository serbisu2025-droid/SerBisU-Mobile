import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:serbisu/core/widgets/dob_bottom_picker.dart';
import 'package:shimmer/shimmer.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:settings_ui/settings_ui.dart';
import 'package:unicons/unicons.dart';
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
  String? _selectedGender;

  static const List<String> _genderOptions = ['Male', 'Female'];

  // Location-related variables
  GoogleMapController? _mapController;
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
              _selectedLocation = LatLng(
                coordinates.latitude,
                coordinates.longitude,
              );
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
              _selectedGender = personalInfo['gender'] as String?;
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
          desiredAccuracy: LocationAccuracy.high,
        );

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
      final url =
          Uri.parse("https://maps-ohnpss3o4q-uc.a.run.app/places?input=$query");

      try {
        final response = await http.get(url);
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          final List predictions = data['predictions'] ?? [];

          setState(() {
            // Priority: Filter out results that are just Plus Codes (e.g., FQ8H+264)
            var descriptiveResults = predictions.where((p) {
              final desc = p['description']?.toString() ?? "";
              return !desc.contains('+');
            }).toList();

            _places = descriptiveResults.isNotEmpty
                ? descriptiveResults
                : predictions;
          });
        } else {
          debugPrint(
            "Error: ${response.statusCode} - ${response.reasonPhrase}",
          );
        }
      } catch (e) {
        debugPrint("Network Error: $e");
      }
    });
  }

  /// Select a place and update the address field
  void _selectPlace(String placeId, String description) async {
    // Show the selected description immediately
    setState(() {
      _addressController.text = description;
      _addressController.selection = TextSelection.fromPosition(
        TextPosition(offset: description.length),
      );
    });

    final url = Uri.parse(
        "https://maps-ohnpss3o4q-uc.a.run.app/place-details?place_id=$placeId");

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true && data['result'] != null) {
          final result = data['result'];
          final location = result['geometry']?['location'];
          final String? formattedAddress = result['formatted_address'];

          if (location != null) {
            final double lat = location['lat'];
            final double lng = location['lng'];

            setState(() {
              _selectedLocation = LatLng(lat, lng);
              _places = []; // Clear search results after selection

              // If we got a formatted address, check if it's better (doesn't contain a Plus Code)
              if (formattedAddress != null) {
                // If the description had a plus code but formattedAddress doesn't, or vice-versa
                if (formattedAddress.contains('+') &&
                    !description.contains('+')) {
                  _addressController.text = description;
                } else {
                  _addressController.text = formattedAddress;
                }
              }
            });

            // 📍 CRITICAL: If the address still contains a Plus Code (e.g., FQ8P+79),
            // trigger a reverse geocode to get the underlying street address.
            if (_addressController.text.contains('+')) {
              await _reverseGeocode(lat, lng);
            }
          }
        }
      }
    } catch (e) {
      debugPrint("Error fetching place details: $e");
    }
  }

  /// 📍 Reverse Geocode Lat/Lng to Address (with snap-to-landmark logic)
  Future<void> _reverseGeocode(double lat, double lng) async {
    final url = Uri.parse(
        "https://maps-ohnpss3o4q-uc.a.run.app/reverse-geocode?lat=$lat&lng=$lng");

    debugPrint("📡 Calling Reverse Geocode: $url");

    try {
      final response = await http.get(url).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body);

        if (data['success'] == true &&
            data['results'] != null &&
            data['results'].isNotEmpty) {
          final List results = data['results'];
          String? landmarkAddr;
          LatLng? landmarkCoords;
          String? descriptiveAddr;
          LatLng? descriptiveCoords;

          for (var result in results) {
            final String addr = result['formatted_address'] ?? "";
            final List types = result['types'] ?? [];
            final geometry = result['geometry']?['location'];
            final LatLng resultCoords = geometry != null
                ? LatLng(geometry['lat'], geometry['lng'])
                : LatLng(lat, lng);

            if (addr.contains('+')) continue;

            bool isUnnamed = addr.toLowerCase().contains('unnamed');
            bool isSpecific = types.contains('neighborhood') ||
                types.contains('premise') ||
                types.contains('subpremise') ||
                types.contains('point_of_interest') ||
                types.contains('establishment');

            if (isSpecific && !isUnnamed) {
              if (landmarkAddr == null || types.contains('neighborhood')) {
                landmarkAddr = addr;
                landmarkCoords = resultCoords;
              }
              if (types.contains('neighborhood')) break;
            } else if (!isUnnamed && descriptiveAddr == null) {
              descriptiveAddr = addr;
              descriptiveCoords = resultCoords;
            }
          }

          final String bestAddress = landmarkAddr ??
              descriptiveAddr ??
              results[0]['formatted_address'];
          final LatLng bestCoords =
              landmarkCoords ?? descriptiveCoords ?? LatLng(lat, lng);

          debugPrint("✅ Best Address: $bestAddress");
          debugPrint(
              "📍 Snapping Coordinates to Landmark: ${bestCoords.latitude}, ${bestCoords.longitude}");

          if (mounted) {
            setState(() {
              _addressController.text = bestAddress;
              _selectedLocation =
                  bestCoords; // 🎯 This makes the coordinates 'Right'
              _addressController.selection = TextSelection.fromPosition(
                TextPosition(offset: bestAddress.length),
              );
            });
          }
        }
      }
    } catch (e) {
      debugPrint("❌ Reverse Geocode Exception: $e");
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

  void _showLocationPicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => SizedBox(
          height: MediaQuery.of(context).size.height * 0.85,
          child: Column(
            children: [
              // Top Search Bar & Header
              Container(
                padding: const EdgeInsets.only(
                    top: 20, left: 16, right: 16, bottom: 16),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF1e40af), Color(0xFF3b82f6)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(30),
                    bottomRight: Radius.circular(30),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(26),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon:
                                const Icon(Icons.close, color: Colors.black54),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ),
                        Text(
                          'Service Location',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                        Container(
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon:
                                const Icon(Icons.gps_fixed, color: Colors.red),
                            onPressed: () async {
                              await _getCurrentLocation();
                              if (_currentLocation != null) {
                                _mapController?.animateCamera(
                                  CameraUpdate.newLatLngZoom(
                                      _currentLocation!, 15),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(13),
                            blurRadius: 5,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(left: 12.0),
                            child: Icon(Icons.search, color: Colors.grey),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _addressController,
                              onChanged: (val) {
                                _searchPlaces(val);
                                // Need to trigger rebuild for search results
                                setModalState(() {});
                              },
                              decoration: InputDecoration(
                                hintText: 'Search for your address...',
                                hintStyle: GoogleFonts.poppins(
                                  color: Colors.grey[400],
                                  fontSize: 14,
                                ),
                                border: InputBorder.none,
                                contentPadding:
                                    const EdgeInsets.symmetric(vertical: 16),
                              ),
                              style: GoogleFonts.poppins(fontSize: 15),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // UI Content: Map + Search Results
              Expanded(
                child: Stack(
                  children: [
                    // The Map
                    GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: _selectedLocation ??
                            const LatLng(8.4822, 124.6472), // Default CDO
                        zoom: 15,
                      ),
                      myLocationEnabled: true,
                      myLocationButtonEnabled: false,
                      zoomControlsEnabled: false,
                      onMapCreated: (controller) {
                        _mapController = controller;
                        controller.setMapStyle(_mapStyle);
                      },
                      onTap: (pos) async {
                        setModalState(() {
                          _selectedLocation = pos;
                        });
                        await _reverseGeocode(pos.latitude, pos.longitude);
                        // Trigger root rebuild to update address field in modal
                        setModalState(() {});
                      },
                      markers: _selectedLocation != null
                          ? {
                              Marker(
                                markerId: const MarkerId('selected'),
                                position: _selectedLocation!,
                                icon: BitmapDescriptor.defaultMarkerWithHue(
                                    225.0),
                              ),
                            }
                          : {},
                    ),

                    // Search Results Overlay
                    if (_places.isNotEmpty)
                      Positioned(
                        top: 10,
                        left: 16,
                        right: 16,
                        child: Container(
                          constraints: const BoxConstraints(maxHeight: 300),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withAlpha(26),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            padding: EdgeInsets.zero,
                            itemCount: _places.length,
                            separatorBuilder: (c, i) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final place = _places[index];
                              return ListTile(
                                leading: Icon(Icons.location_on_outlined,
                                    color:
                                        Theme.of(context).colorScheme.primary),
                                title: Text(
                                  place['description'] ?? '',
                                  style: GoogleFonts.poppins(fontSize: 13),
                                ),
                                onTap: () async {
                                  _selectPlace(
                                    place['place_id'],
                                    place['description'],
                                  );
                                  if (_selectedLocation != null) {
                                    _mapController?.animateCamera(
                                      CameraUpdate.newLatLngZoom(
                                          _selectedLocation!, 16),
                                    );
                                  }
                                  setModalState(() {
                                    _places = []; // Close results
                                  });
                                },
                              );
                            },
                          ),
                        ),
                      ),

                    // Confirm Selection Button
                    Positioned(
                      bottom: 24,
                      left: 24,
                      right: 24,
                      child: SizedBox(
                        height: 54,
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF003B73),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 8,
                            shadowColor: const Color(0xFF003B73).withAlpha(100),
                          ),
                          child: Text(
                            'Confirm Location',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 🎨 High-End Modern Map Style (Inspired by Clean UI)
  final String _mapStyle = jsonEncode([
    {
      "featureType": "administrative",
      "elementType": "labels.text.fill",
      "stylers": [
        {"color": "#616770"}
      ]
    },
    {
      "featureType": "landscape",
      "elementType": "geometry",
      "stylers": [
        {"color": "#f7f8fa"}
      ]
    },
    {
      "featureType": "poi",
      "elementType": "geometry",
      "stylers": [
        {"color": "#fdfdfd"}
      ]
    },
    {
      "featureType": "poi",
      "elementType": "labels.text.fill",
      "stylers": [
        {"color": "#93a1ad"}
      ]
    },
    {
      "featureType": "poi.park",
      "elementType": "geometry",
      "stylers": [
        {"color": "#e0ebd4"}
      ]
    },
    {
      "featureType": "road",
      "elementType": "geometry",
      "stylers": [
        {"color": "#ffffff"}
      ]
    },
    {
      "featureType": "road",
      "elementType": "labels.text.fill",
      "stylers": [
        {"color": "#919191"}
      ]
    },
    {
      "featureType": "road.highway",
      "elementType": "geometry",
      "stylers": [
        {"color": "#f5f5f5"}
      ]
    },
    {
      "featureType": "road.arterial",
      "elementType": "geometry",
      "stylers": [
        {"color": "#ffffff"}
      ]
    },
    {
      "featureType": "road.local",
      "elementType": "geometry",
      "stylers": [
        {"color": "#ffffff"}
      ]
    },
    {
      "featureType": "transit",
      "elementType": "geometry",
      "stylers": [
        {"color": "#f2f2f2"}
      ]
    },
    {
      "featureType": "water",
      "elementType": "geometry",
      "stylers": [
        {"color": "#e0efff"}
      ]
    },
    {
      "featureType": "water",
      "elementType": "labels.text.fill",
      "stylers": [
        {"color": "#a5c2e0"}
      ]
    }
  ]);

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
            },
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
            'location': {'address': _addressController.text},
          };
        }

        // Use dot notation so only these fields are updated; other personalInfo
        // fields (e.g. age) are preserved and not replaced.
        final Map<String, dynamic> updateData = {
          'personalInfo.fullName': _fullNameController.text,
          'personalInfo.dateOfBirth': dateOfBirthToSave,
          'personalInfo.address': _addressController.text,
          'personalInfo.mobileNumber': _mobileController.text,
          'serviceInfo.bio': _bioController.text.trim(),
          'serviceInfo.serviceType': _serviceTypeController.text.trim(),
        };
        if (_selectedGender != null && _selectedGender!.isNotEmpty) {
          updateData['personalInfo.gender'] = _selectedGender;
        }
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
          ? _buildSkeletonLoading()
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
                      color: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: GestureDetector(
                          onTap: _pickImage,
                          child: Stack(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.black.withValues(alpha: 0.1),
                                    width: 2,
                                  ),
                                ),
                                child: CircleAvatar(
                                  radius: 50,
                                  backgroundColor: Colors.grey[200],
                                  backgroundImage: _imageFile != null
                                      ? FileImage(_imageFile!)
                                      : (_profileImageUrl.isNotEmpty
                                          ? NetworkImage(_profileImageUrl)
                                          : null) as ImageProvider?,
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
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF003B73),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 2,
                                    ),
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
                    ),
                  ),
                  SettingsSection(
                    title: Text(
                      _isFreelancer
                          ? 'Personal Information'
                          : 'Representative Information',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF003B73),
                      ),
                    ),
                    tiles: [
                      CustomSettingsTile(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          child: _buildTextField(
                            'Full Name',
                            _fullNameController,
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your full name';
                              }
                              return null;
                            },
                          ),
                        ),
                      ),
                      CustomSettingsTile(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          child: TextFormField(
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
                                  color: Color(0xFF0074B7),
                                  width: 2,
                                ),
                              ),
                              errorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: const BorderSide(color: Colors.red),
                              ),
                              filled: true,
                              fillColor: Colors.grey[50], // Match other inputs
                              suffixIcon: IconButton(
                                icon: const Icon(UniconsLine.calendar_alt,
                                    color: Color(0xFF003B73)),
                                onPressed: () async {
                                  DateTime initial = DateTime.now();
                                  if (_dateOfBirthController.text
                                      .trim()
                                      .isNotEmpty) {
                                    final p = _dateOfBirthController.text
                                        .trim()
                                        .split('/');
                                    if (p.length == 3) {
                                      final y = int.tryParse(p[0]);
                                      final m = int.tryParse(p[1]);
                                      final d = int.tryParse(p[2]);
                                      if (y != null && m != null && d != null) {
                                        initial = DateTime(y, m, d);
                                      }
                                    }
                                  }
                                  final DateTime? pickedDate =
                                      await showDateOfBirthPicker(
                                    context,
                                    initialDate: initial,
                                    minDate: DateTime(1900),
                                    maxDate: DateTime.now(),
                                    title: 'Date of Birth',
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
                                horizontal: 16,
                                vertical: 16,
                              ),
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
                        ),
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
                                  color: Color(0xFF0074B7),
                                  width: 2,
                                ),
                              ),
                              filled: true,
                              fillColor: Colors.grey[50],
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
                      CustomSettingsTile(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          child: _buildAddressField(),
                        ),
                      ),
                      CustomSettingsTile(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          child: _buildTextField(
                            'Email',
                            _emailController,
                            enabled: false,
                          ),
                        ),
                      ),
                      CustomSettingsTile(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          child: _buildPhoneNumberField(),
                        ),
                      ),
                    ],
                  ),
                  SettingsSection(
                    title: Text(
                      'About You',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF003B73),
                      ),
                    ),
                    tiles: [
                      CustomSettingsTile(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          child: _buildTextField(
                            'Service Type',
                            _serviceTypeController,
                            enabled: false,
                          ),
                        ),
                      ),
                      CustomSettingsTile(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          child: TextFormField(
                            controller: _bioController,
                            maxLength: 150,
                            maxLines: 8,
                            decoration: InputDecoration(
                              labelText: 'Bio',
                              labelStyle: GoogleFonts.poppins(
                                color: const Color(0xFF666666),
                              ),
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
                                  color: Color(0xFF0074B7),
                                  width: 2,
                                ),
                              ),
                              filled: true,
                              fillColor: Colors.grey[50],
                              contentPadding: const EdgeInsets.all(16),
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please write a bio';
                              }
                              return null;
                            },
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              color: const Color(0xFF1E1E1E),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  // Spacing
                  CustomSettingsSection(
                    child: const SizedBox(height: 100),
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
                    ? SizedBox(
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
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            ),
    );
  }

  Widget _buildSkeletonLoading() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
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
            6,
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
                      height: 16,
                      color: Colors.white,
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
    );
  }

  Widget _buildAddressField() {
    return TextFormField(
      controller: _addressController,
      validator: (value) => value?.isEmpty ?? true ? 'Required' : null,
      decoration: InputDecoration(
        labelText: 'Service Address',
        labelStyle: GoogleFonts.poppins(color: const Color(0xFF666666)),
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
        fillColor: Colors.grey[50], // Consistent
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        suffixIcon: IconButton(
          icon:
              const Icon(UniconsLine.location_point, color: Color(0xFF003B73)),
          onPressed: _showLocationPicker,
          tooltip: 'Pick Location',
        ),
      ),
      style: GoogleFonts.poppins(
        fontSize: 16,
        color: const Color(0xFF1E1E1E),
      ),
    );
  }

  Widget _buildPhoneNumberField() {
    final currentPhone = _mobileController.text.trim();
    final hasChanged = currentPhone != _verifiedPhoneNumber;
    final needsVerification = hasChanged && currentPhone.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                  labelText: 'Mobile Number',
                  labelStyle:
                      GoogleFonts.poppins(color: const Color(0xFF666666)),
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
                    borderSide: const BorderSide(
                      color: Color(0xFF0074B7),
                      width: 2,
                    ),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.red),
                  ),
                  filled: true,
                  fillColor: Colors.grey[50],
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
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
              const SizedBox(width: 8),
              SizedBox(
                height: 54, // Match text field height generally
                child: ElevatedButton(
                  onPressed: _handlePhoneNumberChange,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF003B73),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                  ),
                  child: Text(
                    'Verify',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (needsVerification) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 4),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 14, color: Colors.orange[800]),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Phone number changed. Please verify to update.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.orange[800],
                    ),
                  ),
                ),
              ],
            ),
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
        labelStyle: GoogleFonts.poppins(color: const Color(0xFF666666)),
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
        fillColor: Colors.grey[50], // Consistent
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
      style: GoogleFonts.poppins(fontSize: 16, color: const Color(0xFF1E1E1E)),
    );
  }
}
