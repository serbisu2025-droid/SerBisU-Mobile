import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'booking_summary_view.dart';
import '../widgets/booking_timeline.dart';

class BookingAddressScreen extends StatefulWidget {
  final Map<String, dynamic> worker;
  final DateTime selectedDate;
  final String selectedTime;
  final String notes;
  final String? selectedService;
  final bool isEditing;

  const BookingAddressScreen({
    super.key,
    required this.worker,
    required this.selectedDate,
    required this.selectedTime,
    this.notes = '',
    this.selectedService,
    this.isEditing = false,
  });

  @override
  State<BookingAddressScreen> createState() => _BookingAddressScreenState();
}

class _BookingAddressScreenState extends State<BookingAddressScreen> {
  final TextEditingController _addressController = TextEditingController();
  LatLng? _selectedPosition;
  bool _isLoading = true;
  GoogleMapController? mapController;
  List<dynamic> _places = [];
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _loadUserAddress();
    _checkLocationPermission();
  }

  @override
  void dispose() {
    _addressController.dispose();
    _debounce?.cancel();
    mapController?.dispose();
    super.dispose();
  }

  Future<bool> _isInternetAvailable() async {
    var connectivityResult = await Connectivity().checkConnectivity();
    return connectivityResult.isNotEmpty &&
        connectivityResult.any((result) => result != ConnectivityResult.none);
  }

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
      _getCurrentLocation();
    } else {
      _showErrorDialog("Location permission denied. Enable it in settings.");
    }
  }

  Future<void> _getCurrentLocation() async {
    try {
      if (!await _isInternetAvailable()) {
        throw Exception("No internet connection. Please check your network.");
      }

      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      setState(() {
        _selectedPosition = LatLng(position.latitude, position.longitude);
        if (mapController != null) {
          mapController!
              .animateCamera(CameraUpdate.newLatLng(_selectedPosition!));
        }
      });
    } catch (e) {
      _showErrorDialog("Error getting location: $e");
    }
  }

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
              "Error: ${response.statusCode} - ${response.reasonPhrase}");
        }
      } catch (e) {
        debugPrint("Network Error: $e");
      }
    });
  }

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

  Future<void> _loadUserAddress() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final userDoc = await FirebaseFirestore.instance
            .collection('homeowners')
            .doc(user.uid)
            .get();

        if (userDoc.exists) {
          final data = userDoc.data();
          if (data != null && data['location'] != null) {
            setState(() {
              _addressController.text = data['location'];
              if (data['coordinates'] != null) {
                final GeoPoint coordinates = data['coordinates'];
                _selectedPosition = LatLng(
                  coordinates.latitude,
                  coordinates.longitude,
                );
              }
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading user address: $e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Save user address to their profile
  Future<void> _saveUserAddress() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && _addressController.text.isNotEmpty) {
        final updateData = <String, dynamic>{
          'location': _addressController.text,
        };

        // Add coordinates if available
        if (_selectedPosition != null) {
          updateData['coordinates'] = GeoPoint(
            _selectedPosition!.latitude,
            _selectedPosition!.longitude,
          );
        }

        // Update the user's profile with the new address
        await FirebaseFirestore.instance
            .collection('homeowners')
            .doc(user.uid)
            .update(updateData);

        debugPrint('User address saved successfully');
      }
    } catch (e) {
      debugPrint('Error saving user address: $e');
      // Don't show error to user as this is a background operation
    }
  }

  // Capture map snapshot
  Future<Uint8List?> _captureMapSnapshot() async {
    try {
      if (mapController == null || _selectedPosition == null) {
        return null;
      }

      // Wait for the map to be ready
      await Future.delayed(const Duration(milliseconds: 500));

      // Capture the map as a snapshot
      final Uint8List? imageBytes = await mapController!.takeSnapshot();

      if (imageBytes != null) {
        debugPrint('Map snapshot captured successfully');
        return imageBytes;
      } else {
        debugPrint('Failed to capture map snapshot');
        return null;
      }
    } catch (e) {
      debugPrint('Error capturing map snapshot: $e');
      return null;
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
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Booking Address',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                const BookingTimeline(currentStep: 2),
                Expanded(
                  child: Stack(
                    children: [
                      // 1. Full screen map
                      GoogleMap(
                        initialCameraPosition: CameraPosition(
                          target: _selectedPosition ??
                              const LatLng(8.3252, 123.8550),
                          zoom: 16,
                        ),
                        onMapCreated: (GoogleMapController controller) {
                          setState(() {
                            mapController = controller;
                          });
                          // 🌐 Apply Custom Map Style
                          controller.setMapStyle(_mapStyle);
                        },
                        onTap: (LatLng position) {
                          setState(() {
                            _selectedPosition = position;
                            _places = []; // Close dropdown on map tap
                          });
                          _reverseGeocode(
                              position.latitude, position.longitude);
                        },
                        markers: _selectedPosition != null
                            ? {
                                Marker(
                                  markerId: const MarkerId('selected'),
                                  position: _selectedPosition!,
                                  icon: BitmapDescriptor.defaultMarkerWithHue(
                                      225.0), // Unique Electric Blue
                                  infoWindow: const InfoWindow(
                                      title: 'Selected Location'),
                                ),
                              }
                            : {},
                        myLocationEnabled: true,
                        myLocationButtonEnabled: false,
                        zoomControlsEnabled: false,
                        mapToolbarEnabled: false,
                        padding: const EdgeInsets.only(
                            bottom: 250), // Padding for Bottom Card
                      ),

                      // 2. Floating Search Bar at Top (UI from HomeownerLocationScreen)
                      Positioned(
                        top: 20,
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
                                          icon: const Icon(Icons.clear_rounded,
                                              size: 20),
                                          onPressed: () {
                                            setState(() {
                                              _addressController.clear();
                                              _places = [];
                                            });
                                          },
                                        )
                                      : IconButton(
                                          icon: const Icon(
                                              Icons.my_location_rounded,
                                              color: Colors.redAccent,
                                              size: 20),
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
                                constraints:
                                    const BoxConstraints(maxHeight: 300),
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
                                    separatorBuilder: (context, index) =>
                                        Divider(
                                      height: 1,
                                      color: Colors.grey[100],
                                    ),
                                    itemBuilder: (context, index) {
                                      final place = _places[index];
                                      return ListTile(
                                        leading: Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF003B73)
                                                .withOpacity(0.05),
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
                                        onTap: () {
                                          _selectPlace(
                                            place['place_id'],
                                            place['description'],
                                          );
                                          // Places cleared in _selectPlace
                                        },
                                      );
                                    },
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                      // 3. Bottom card with location details (Booking Address Style)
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
                                          _addressController.text,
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
                                ],
                              ),
                              const SizedBox(height: 12),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                  horizontal: 16,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE3F2FD),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.info,
                                      color: Color(0xFF2196F3),
                                      size: 20,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        'Your Skilled Worker will arrive at the pinned location.',
                                        style: GoogleFonts.poppins(
                                          fontSize: 13,
                                          color: const Color(0xFF2196F3),
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              SizedBox(
                                height: 52,
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: _addressController.text.isNotEmpty
                                      ? () async {
                                          if (widget.isEditing) {
                                            // If we're editing, return to the summary screen with the new address
                                            Navigator.pop(context, {
                                              'address':
                                                  _addressController.text,
                                              'coordinates': _selectedPosition,
                                            });
                                          } else {
                                            // Save the address to user's profile before proceeding
                                            await _saveUserAddress();

                                            // Capture map snapshot
                                            final mapSnapshot =
                                                await _captureMapSnapshot();

                                            // Navigate to the summary screen
                                            Navigator.push(
                                              // ignore: use_build_context_synchronously
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) =>
                                                    BookingSummaryScreen(
                                                  worker: widget.worker,
                                                  selectedDate:
                                                      widget.selectedDate,
                                                  selectedTime:
                                                      widget.selectedTime,
                                                  serviceAddress:
                                                      _addressController.text,
                                                  notes: widget.notes,
                                                  mapSnapshot: mapSnapshot,
                                                  selectedService:
                                                      widget.selectedService,
                                                ),
                                              ),
                                            );
                                          }
                                        }
                                      : null,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF003B73),
                                    foregroundColor: Colors.white,
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 0),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                    elevation: 0,
                                  ),
                                  child: Text(
                                    widget.isEditing
                                        ? 'Save Address'
                                        : 'Checkout',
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
                ),
              ],
            ),
    );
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
}
