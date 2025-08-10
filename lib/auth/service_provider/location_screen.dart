import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:homemaster/auth/service_provider/utils/registration_progress.dart';

import 'business_info_screen.dart';
import 'service_offer_selection.dart'; // Add this import for freelancers to skip business info
// Import the service selection screen

class LocationScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  
  const LocationScreen({
    super.key,
    required this.userData,
  });

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  GoogleMapController? mapController;
  LatLng? _currentPosition;
  LatLng? _selectedPosition;
  final TextEditingController _addressController = TextEditingController();
  List<dynamic> _places = [];
  Timer? _debounce;

  static const CameraPosition _initialPosition = CameraPosition(
    target: LatLng(8.3252, 123.8550), // Default coordinates
    zoom: 14,
  );

  @override
  void initState() {
    super.initState();
    _checkLocationPermission();
  }

  @override
  void dispose() {
    _addressController.dispose();
    _debounce?.cancel();
    mapController?.dispose();
    super.dispose();
  }

  /// ✅ Checks Internet Connectivity
  Future<bool> _isInternetAvailable() async {
    var connectivityResult = await Connectivity().checkConnectivity();
    return connectivityResult.isNotEmpty && connectivityResult.any((result) => result != ConnectivityResult.none);
  }

  /// ✅ Checks Location Permissions and Gets User's Location
  Future<void> _checkLocationPermission() async {
    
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
      await _getCurrentLocation();
    } else {
      _showErrorDialog("Location permission denied. Enable it in settings.");
    }
    
  }

  /// ✅ Fetches User's Current Location
  Future<void> _getCurrentLocation() async {
    try {
      if (!await _isInternetAvailable()) {
        throw Exception("No internet connection. Please check your network.");
      }

      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      if (!mounted) return;

      setState(() {
        _currentPosition = LatLng(position.latitude, position.longitude);
        _selectedPosition = _currentPosition;
        mapController?.animateCamera(CameraUpdate.newLatLngZoom(_currentPosition!, 15));
      });
    } catch (e) {
      if (!mounted) return;
      _showErrorDialog("Error getting location: ${e.toString()}");
    }
  }

  /// 🔍 Search Places using Cloud Function
  void _searchPlaces(String query) {
    if (query.isEmpty) {
      setState(() => _places = []);
      return;
    }

    // Debounce user input to prevent excessive API calls
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () async {
      final url = Uri.parse(
          "https://us-central1-homemaster-7e7bc.cloudfunctions.net/api/places?input=$query");

      try {
        final response = await http.get(url);
        if (!mounted) return;

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          setState(() => _places = data['predictions'] ?? []);
        } else {
          debugPrint(
              "Error: ${response.statusCode} - ${response.reasonPhrase}");
        }
      } catch (e) {
        if (!mounted) return;
        debugPrint("Network Error: $e");
      }
    });
  }

  /// 📍 Select a place and update the address field
  void _selectPlace(String placeId, String description) async {
    // Set the address field with the selected description
    _addressController.text = description;

    final url = Uri.parse(
        "https://maps.googleapis.com/maps/api/place/details/json?place_id=$placeId&key=AIzaSyCtyhwMzSaAIfsN7FcIPr0wrqSU0uQjK8g");

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        final location = data['result']?['geometry']?['location'];

        if (location != null) {
          final double lat = location['lat'];
          final double lng = location['lng'];

          setState(() {
            _selectedPosition = LatLng(lat, lng);
            _places = []; // Clear search results after selection
          });

          mapController?.animateCamera(CameraUpdate.newLatLngZoom(
              _selectedPosition!, 15)); // Zoom into the selected location
        }
      } else {
        debugPrint("Failed to fetch place details: ${response.statusCode}");
      }
    } catch (e) {
      debugPrint("Error fetching place details: $e");
    }
  }

  /// ✅ Displays an Error Dialog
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

  bool _isLocationSelected() {
    return _addressController.text.trim().isNotEmpty && _selectedPosition != null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF003B73)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Service Provider Setup',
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: RegistrationProgress.buildProgressIndicator(
                ServiceProviderRegistrationScreen.location
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your Service Location',
                        style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1E1E1E),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Where will you provide your services?',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: const Color(0xFF666666),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        height: 200,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: GoogleMap(
                            initialCameraPosition: _initialPosition,
                            onMapCreated: (GoogleMapController controller) {
                              setState(() {
                                mapController = controller;
                              });
                              if (_currentPosition != null) {
                                controller.animateCamera(
                                  CameraUpdate.newLatLngZoom(_currentPosition!, 15)
                                );
                              }
                            },
                            onTap: (LatLng position) {
                              setState(() {
                                _selectedPosition = position;
                              });
                            },
                            markers: _createMarkers(),
                            myLocationEnabled: true,
                            myLocationButtonEnabled: true,
                            compassEnabled: true,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 120),
                        child: TextField(
                          controller: _addressController,
                          onChanged: _searchPlaces,
                          decoration: InputDecoration(
                            labelText: 'Your Address',
                            hintText: 'Enter your service address',
                            prefixIcon: const Icon(
                              Icons.location_on_outlined,
                              color: Color(0xFF003B73),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey[300]!),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFF003B73)),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            filled: true,
                            fillColor: Colors.white,
                          ),
                          style: GoogleFonts.poppins(fontSize: 14),
                          maxLines: 2,
                        ),
                      ),
                      if (_places.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[200]!),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            children: _places.map((place) {
                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 0,
                                ),
                                leading: const Icon(
                                  Icons.location_on_outlined,
                                  color: Color(0xFF003B73),
                                  size: 20,
                                ),
                                title: Text(
                                  place['description'] ?? '',
                                  style: GoogleFonts.poppins(fontSize: 14),
                                ),
                                onTap: () => _selectPlace(
                                  place['place_id'],
                                  place['description'],
                                ),
                                dense: true,
                              );
                            }).toList(),
                          ),
                        ),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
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
          onPressed: _isLocationSelected()
              ? () {
                  final updatedUserData = {
                    ...widget.userData,
                    'location': {
                      'lat': _selectedPosition!.latitude,
                      'lng': _selectedPosition!.longitude,
                      'address': _addressController.text,
                    },
                  };

                  // Check service type to determine next screen
                  final providerType = widget.userData['serviceInfo']?['providerType'];
                  
                  if (providerType == 'Freelancer') {
                    // Skip business info screen for freelancers
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => ServiceOfferSelectionScreen(
                          userData: updatedUserData,
                        ),
                      ),
                    );
                  } else {
                    // Default path for Business type
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => BusinessInfoScreen(
                          userData: updatedUserData,
                        ),
                      ),
                    );
                  }
                }
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: _isLocationSelected() 
                ? const Color(0xFF003B73) 
                : Colors.grey[300],
            foregroundColor: _isLocationSelected() 
                ? Colors.white 
                : Colors.grey[600],
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 0,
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
    );
  }

  /// ✅ Creates Markers for the Map
  Set<Marker> _createMarkers() {
    Set<Marker> markers = {};
    if (_selectedPosition != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('selected'),
          position: _selectedPosition!,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
        ),
      );
    }
    return markers;
  }
}
