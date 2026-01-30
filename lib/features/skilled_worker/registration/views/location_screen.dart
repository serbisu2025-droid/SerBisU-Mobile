import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:serbisu/core/widgets/lottie_loading.dart';
import '../utils/registration_progress.dart';
import '../controllers/registration_controller.dart';
// Import the service selection screen

class LocationScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const LocationScreen({super.key, required this.userData});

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
  bool _isMapReady = false;

  static const CameraPosition _initialPosition = CameraPosition(
    target: LatLng(8.3252, 123.8550), // Default coordinates
    zoom: 14,
  );

  @override
  void initState() {
    super.initState();
    _initializeMap();
  }

  /// Initialize map - on web, wait for Google Maps API to be ready
  Future<void> _initializeMap() async {
    if (kIsWeb) {
      // On web, add a small delay to ensure Google Maps API is loaded
      await Future.delayed(const Duration(milliseconds: 500));
    }
    setState(() {
      _isMapReady = true;
    });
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
    return connectivityResult.isNotEmpty &&
        connectivityResult.any((result) => result != ConnectivityResult.none);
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
        desiredAccuracy: LocationAccuracy.high,
      );

      if (!mounted) return;

      setState(() {
        _currentPosition = LatLng(position.latitude, position.longitude);
        _selectedPosition = _currentPosition;
        mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(_currentPosition!, 15),
        );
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
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final url = Uri.parse(
        "https://us-central1-serbisu-d3fef.cloudfunctions.net/maps/places?input=$query",
      );

      try {
        final response = await http.get(url);
        if (!mounted) return;

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          setState(() => _places = data['predictions'] ?? []);
        } else {
          debugPrint(
            "Error: ${response.statusCode} - ${response.reasonPhrase}",
          );
        }
      } catch (e) {
        if (!mounted) return;
        debugPrint("Network Error: $e");
      }
    });
  }

  /// 📍 Select a place and update the address field
  void _selectPlace(String placeId, String description) async {
    // Set the address field with  void _selectPlace(String placeId, String description) async {
    _addressController.text = description;

    final url = Uri.parse(
      "https://us-central1-serbisu-d3fef.cloudfunctions.net/maps/place-details?place_id=$placeId",
    );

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
              _selectedPosition = LatLng(lat, lng);
              _places = [];
            });
            mapController?.animateCamera(
              CameraUpdate.newLatLngZoom(_selectedPosition!, 15),
            ); // Zoom into the selected location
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
    return _addressController.text.trim().isNotEmpty &&
        _selectedPosition != null;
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
          'Skilled Worker Setup',
          style: GoogleFonts.poppins(
            color: const Color(0xFF003B73),
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // Progress bar
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 24.0,
              vertical: 16.0,
            ),
            child: RegistrationProgress.buildProgressIndicator(
              SkilledWorkerRegistrationScreen.location,
            ),
          ),

          Expanded(
            child: _isMapReady
                ? Stack(
                    children: [
                      // Full screen map
                      GoogleMap(
                        initialCameraPosition: _initialPosition,
                        onMapCreated: (GoogleMapController controller) {
                          setState(() {
                            mapController = controller;
                          });
                          if (_currentPosition != null) {
                            controller.animateCamera(
                              CameraUpdate.newLatLngZoom(_currentPosition!, 15),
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
                        myLocationButtonEnabled: false,
                        zoomControlsEnabled: false,
                        mapToolbarEnabled: false,
                      ),

                      // My location button
                      Positioned(
                        bottom: 200,
                        right: 16,
                        child: Container(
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
                            icon: const Icon(
                              Icons.my_location,
                              color: Colors.red,
                            ),
                            onPressed: _getCurrentLocation,
                          ),
                        ),
                      ),

                      // Bottom card with location details
                      Positioned(
                        bottom: 20,
                        left: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          margin: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withAlpha(26),
                                blurRadius: 10,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_on_outlined,
                                    color: Colors.black54,
                                    size: 32,
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _getLocationName(),
                                          style: GoogleFonts.poppins(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          _addressController.text.isEmpty
                                              ? 'Select your service location'
                                              : _addressController.text,
                                          style: GoogleFonts.poppins(
                                            fontSize: 14,
                                            color: Colors.grey[600],
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.edit,
                                      color: Colors.grey,
                                    ),
                                    onPressed: () => _showAddressEditDialog(),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              if (_places.isNotEmpty)
                                Container(
                                  height: 150,
                                  margin: const EdgeInsets.only(top: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Colors.grey[200]!,
                                    ),
                                  ),
                                  child: ListView.builder(
                                    itemCount: _places.length,
                                    shrinkWrap: true,
                                    padding: EdgeInsets.zero,
                                    itemBuilder: (context, index) {
                                      final place = _places[index];
                                      return ListTile(
                                        title: Text(
                                          place['description'] ?? '',
                                          style: GoogleFonts.poppins(
                                            fontSize: 14,
                                          ),
                                        ),
                                        onTap: () => _selectPlace(
                                          place['place_id'],
                                          place['description'],
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                  horizontal: 16,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE3F2FD),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.info,
                                      color: const Color(0xFF2196F3),
                                      size: 24,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        'This will be your primary service area. You can update this later in your profile.',
                                        style: GoogleFonts.poppins(
                                          fontSize: 14,
                                          color: const Color(0xFF2196F3),
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 52,
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: _isLocationSelected()
                                      ? () {
                                          // Save location to RegistrationController
                                          Get.find<RegistrationController>()
                                              .setLocation(
                                                address:
                                                    _addressController.text,
                                                lat:
                                                    _selectedPosition!.latitude,
                                                lng: _selectedPosition!
                                                    .longitude,
                                              );

                                          // DEBUG: Print what's being passed
                                          final regController =
                                              Get.find<
                                                RegistrationController
                                              >();
                                          debugPrint(
                                            '═══════════════════════════════════════',
                                          );
                                          debugPrint(
                                            '📍 LOCATION - Data being passed:',
                                          );
                                          debugPrint(
                                            '   Address: ${_addressController.text}',
                                          );
                                          debugPrint(
                                            '   Latitude: ${_selectedPosition!.latitude}',
                                          );
                                          debugPrint(
                                            '   Longitude: ${_selectedPosition!.longitude}',
                                          );
                                          debugPrint(
                                            '   UserData: ${regController.userData}',
                                          );
                                          debugPrint(
                                            '═══════════════════════════════════════',
                                          );

                                          // Navigate to Face Scan screen (Step 5)
                                          Get.toNamed(
                                            '/registration/face-scan',
                                          );
                                        }
                                      : null,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: _isLocationSelected()
                                        ? const Color(0xFF003B73)
                                        : Colors.grey[300],
                                    foregroundColor: _isLocationSelected()
                                        ? Colors.white
                                        : Colors.grey[600],
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 0,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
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
                            ],
                          ),
                        ),
                      ),
                    ],
                  )
                : Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: LottieLoading(
                        size: 120,
                        message: 'Loading map...',
                      ),
                    ),
                  ),
          ),
        ],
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
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueAzure,
          ),
        ),
      );
    }
    return markers;
  }

  String _getLocationName() {
    if (_addressController.text.isEmpty) {
      return 'Select Location';
    }

    final parts = _addressController.text.split(',');
    if (parts.isNotEmpty) {
      return parts.first.trim();
    }

    return 'Selected Location';
  }

  void _showAddressEditDialog() {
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
                top: 20,
                left: 16,
                right: 16,
                bottom: 16,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFF87CEEB),
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
              ),
              child: Column(
                children: [
                  // Close and target buttons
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
                          icon: const Icon(
                            Icons.arrow_back,
                            color: Colors.black54,
                          ),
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
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 16,
                              ),
                            ),
                            style: GoogleFonts.poppins(fontSize: 16),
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
                            horizontal: 20,
                            vertical: 12,
                          ),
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
}
