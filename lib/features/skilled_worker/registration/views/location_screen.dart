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

      // Automatically fetch address for the current location
      await _reverseGeocode(position.latitude, position.longitude);
    } catch (e) {
      if (!mounted) return;
      _showErrorDialog("Error getting location: ${e.toString()}");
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
              _selectedPosition =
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

  /// 🔍 Search Places using Cloud Function
  void _searchPlaces(String query) {
    if (query.isEmpty) {
      setState(() => _places = []);
      return;
    }

    // Debounce user input to prevent excessive API calls
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final url =
          Uri.parse("https://maps-ohnpss3o4q-uc.a.run.app/places?input=$query");

      try {
        final response = await http.get(url);
        if (!mounted) return;

        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          final List predictions = data['predictions'] ?? [];

          setState(() {
            // Priority: Filter out results that are just Plus Codes (e.g., FQ8H+264)
            // but keep them if the query itself is a Plus Code or no other results exist.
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
        if (!mounted) return;
        debugPrint("Network Error: $e");
      }
    });
  }

  /// 📍 Select a place and update the address field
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
              _selectedPosition = LatLng(lat, lng);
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

            mapController?.animateCamera(
                CameraUpdate.newLatLngZoom(_selectedPosition!, 15));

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

  /// ✅ Creates Markers for the Map
  Set<Marker> _createMarkers() {
    Set<Marker> markers = {};
    if (_selectedPosition != null) {
      markers.add(
        Marker(
          markerId: const MarkerId('selected'),
          position: _selectedPosition!,
          icon: BitmapDescriptor.defaultMarkerWithHue(
              225.0), // Unique Electric Blue
          infoWindow: const InfoWindow(title: 'My Location'),
        ),
      );
    }
    return markers;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // 1. The Map
          _isMapReady
              ? GoogleMap(
                  initialCameraPosition: _initialPosition,
                  onMapCreated: (GoogleMapController controller) {
                    setState(() {
                      mapController = controller;
                    });
                    // 🌐 Apply Custom Map Style
                    controller.setMapStyle(_mapStyle);

                    if (_currentPosition != null) {
                      controller.animateCamera(
                          CameraUpdate.newLatLngZoom(_currentPosition!, 15));
                    }
                  },
                  onTap: (LatLng position) {
                    setState(() {
                      _selectedPosition = position;
                      _places = []; // Close dropdown on map tap
                    });
                    _reverseGeocode(position.latitude, position.longitude);
                  },
                  markers: _createMarkers(),
                  myLocationEnabled: true,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  mapToolbarEnabled: false,
                  padding: const EdgeInsets.only(
                      bottom: 220), // Padding for UI elements
                )
              : Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const CircularProgressIndicator(
                        valueColor:
                            AlwaysStoppedAnimation<Color>(Color(0xFF003B73)),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Loading map...',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),

          // 2. Registration Progress Bar (Moved to top SafeArea)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
                child: RegistrationProgress.buildProgressIndicator(
                  SkilledWorkerRegistrationScreen.location,
                ),
              ),
            ),
          ),

          // 3. Floating Search Bar at Top (Pushed down to avoid overlap with Progress Bar)
          Positioned(
            top: 100, // Adjusted from 50 to accommodate Progress Bar
            left: 20,
            right: 20,
            child: Column(
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(15),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.1),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: TextField(
                    controller: _addressController,
                    onChanged: _searchPlaces,
                    textCapitalization: TextCapitalization.characters,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      color: const Color(0xFF003B73),
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search your address...',
                      hintStyle: GoogleFonts.poppins(
                        color: Colors.grey[400],
                        fontSize: 16,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: Color(0xFF003B73),
                      ),
                      suffixIcon: _addressController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 20),
                              onPressed: () {
                                setState(() {
                                  _addressController.clear();
                                  _places = [];
                                });
                              },
                            )
                          : IconButton(
                              icon: const Icon(Icons.my_location_rounded,
                                  color: Colors.redAccent, size: 20),
                              onPressed: _getCurrentLocation,
                            ),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 15,
                        horizontal: 20,
                      ),
                    ),
                  ),
                ),

                // Dropdown Results
                if (_places.isNotEmpty)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    constraints: const BoxConstraints(maxHeight: 300),
                    margin: const EdgeInsets.only(top: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 15,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: ListView.separated(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        itemCount: _places.length,
                        separatorBuilder: (context, index) => Divider(
                          height: 1,
                          color: Colors.grey[100],
                        ),
                        itemBuilder: (context, index) {
                          final place = _places[index];
                          return ListTile(
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color:
                                    const Color(0xFF003B73).withOpacity(0.05),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.location_on_rounded,
                                color: Color(0xFF003B73),
                                size: 18,
                              ),
                            ),
                            title: Text(
                              place['description'] ?? '',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                color: Colors.black87,
                                fontWeight: FontWeight.w400,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () => _selectPlace(
                              place['place_id'],
                              place['description'],
                            ),
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // 4. Bottom Profile/Next Card
          Positioned(
            bottom: 30,
            left: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.15),
                    blurRadius: 30,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF003B73).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.home_work_rounded,
                          color: Color(0xFF003B73),
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Confirm Location',
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF003B73),
                              ),
                            ),
                            Text(
                              _addressController.text.isEmpty
                                  ? 'Move map or search address'
                                  : _addressController.text,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: Colors.grey[600],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 56,
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _addressController.text.isNotEmpty &&
                              _selectedPosition != null
                          ? () {
                              // Save location to RegistrationController
                              Get.find<RegistrationController>().setLocation(
                                address: _addressController.text,
                                lat: _selectedPosition!.latitude,
                                lng: _selectedPosition!.longitude,
                              );

                              // Navigate to Face Scan screen (Step 5)
                              Get.toNamed('/registration/face-scan');
                            }
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF003B73),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      child: Text(
                        'CONTINUE',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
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
}
