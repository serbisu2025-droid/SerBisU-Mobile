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
              _selectedPosition = LatLng(lat, lng);
              _places = [];
            });

            mapController?.animateCamera(
                CameraUpdate.newLatLngZoom(_selectedPosition!, 15));
          }
        } else {
          debugPrint("Failed to fetch place details: ${data['error']}");
        }
      }
    } catch (e) {
      debugPrint("Error fetching place details: $e");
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
      backgroundColor: Colors.grey[50],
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
                      // Full screen map
                      GoogleMap(
                        initialCameraPosition: CameraPosition(
                          target: _selectedPosition ??
                              const LatLng(8.3252, 123.8550),
                          zoom: 16,
                        ),
                        myLocationEnabled: true,
                        myLocationButtonEnabled: false,
                        zoomControlsEnabled: false,
                        mapToolbarEnabled: false,
                        onMapCreated: (GoogleMapController controller) {
                          setState(() {
                            mapController = controller;
                          });
                        },
                        markers: _selectedPosition != null
                            ? {
                                Marker(
                                  markerId: const MarkerId('selected'),
                                  position: _selectedPosition!,
                                  icon: BitmapDescriptor.defaultMarkerWithHue(
                                      BitmapDescriptor.hueAzure),
                                ),
                              }
                            : {},
                      ),

                      // Close button at top left
                      Positioned(
                        top: 16,
                        left: 16,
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
                            icon:
                                const Icon(Icons.close, color: Colors.black54),
                            onPressed: () => Navigator.pop(context),
                          ),
                        ),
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
                            icon: const Icon(Icons.my_location,
                                color: Colors.red),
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
                                  IconButton(
                                    icon: const Icon(Icons.edit,
                                        color: Colors.grey),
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
                                    border:
                                        Border.all(color: Colors.grey[200]!),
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
                                          style:
                                              GoogleFonts.poppins(fontSize: 14),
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
                                        'Your Skilled Worker will arrive at the pinned location. You can edit your written address on the next page.',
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
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    elevation: 0,
                                  ),
                                  child: Text(
                                    widget.isEditing
                                        ? 'Save Address'
                                        : 'Checkout',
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

  void _showAddressEditDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => SizedBox(
        height: MediaQuery.of(context).size.height,
        child: Column(
          children: [
            // Top search bar
            Container(
              padding: const EdgeInsets.only(
                  top: 40, left: 16, right: 16, bottom: 16),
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
                          icon: const Icon(Icons.arrow_back,
                              color: Colors.black54),
                          onPressed: () => Navigator.pop(context),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _addressController,
                            onChanged: _searchPlaces,
                            decoration: InputDecoration(
                              hintText: 'Enter your address',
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
                          // Location illustration
                          Image.asset(
                            'assets/illustrations/location_illustration.png',
                            width: 200,
                            height: 200,
                            errorBuilder: (context, error, stackTrace) {
                              return Image.network(
                                'https://img.freepik.com/free-vector/location-concept-illustration_114360-908.jpg',
                                width: 200,
                                height: 200,
                              );
                            },
                          ),
                          const SizedBox(height: 24),
                          Text(
                            'Enter an address to explore services\naround you',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              color: Colors.grey[700],
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 32),
                          ElevatedButton.icon(
                            onPressed: () async {
                              // Request location permission
                              LocationPermission permission =
                                  await Geolocator.checkPermission();
                              if (permission == LocationPermission.denied) {
                                permission =
                                    await Geolocator.requestPermission();
                              }

                              if (permission == LocationPermission.whileInUse ||
                                  permission == LocationPermission.always) {
                                try {
                                  // Show loading indicator
                                  showDialog(
                                    // ignore: use_build_context_synchronously
                                    context: context,
                                    barrierDismissible: false,
                                    builder: (context) => const Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  );

                                  // Get current position
                                  Position position =
                                      await Geolocator.getCurrentPosition(
                                          desiredAccuracy:
                                              LocationAccuracy.high);

                                  // Get address from coordinates using Cloud Function
                                  final url = Uri.parse(
                                      "https://us-central1-serbisu-d3fef.cloudfunctions.net/maps/reverse-geocode?lat=${position.latitude}&lng=${position.longitude}");

                                  final response = await http.get(url);
                                  if (response.statusCode == 200) {
                                    final data = json.decode(response.body);
                                    if (data['success'] == true &&
                                        data['results'] != null &&
                                        data['results'].isNotEmpty) {
                                      final address = data['results'][0]
                                          ['formatted_address'];
                                      setState(() {
                                        _addressController.text = address;
                                        _selectedPosition = LatLng(
                                            position.latitude,
                                            position.longitude);
                                      });
                                    }
                                  }

                                  // Close loading dialog and edit dialog
                                  // ignore: use_build_context_synchronously
                                  Navigator.pop(context); // Close loading
                                  // ignore: use_build_context_synchronously
                                  Navigator.pop(context); // Close edit dialog
                                } catch (e) {
                                  // Close loading if there was an error
                                  // ignore: use_build_context_synchronously
                                  Navigator.pop(context);
                                  // ignore: use_build_context_synchronously
                                  Fluttertoast.showToast(
                                    msg: 'Error getting location: $e',
                                    toastLength: Toast.LENGTH_SHORT,
                                    gravity: ToastGravity.BOTTOM,
                                    backgroundColor: Colors.red,
                                    textColor: Colors.white,
                                  );
                                }
                              } else {
                                // Show dialog if permission denied
                                showDialog(
                                  // ignore: use_build_context_synchronously
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: Text(
                                      'Location Permission Required',
                                      style: GoogleFonts.poppins(
                                          fontWeight: FontWeight.w600),
                                    ),
                                    content: Text(
                                      'Please enable location permissions in your device settings to use this feature.',
                                      style: GoogleFonts.poppins(),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: Text(
                                          'OK',
                                          style: GoogleFonts.poppins(),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.my_location),
                            label: Text(
                              'Use my current location',
                              style: GoogleFonts.poppins(),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF003B73),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(30),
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
