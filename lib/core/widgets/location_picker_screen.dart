import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

/// Result returned when user confirms a location.
/// Pop with this map: { 'address': String, 'lat': double, 'lng': double }
class LocationPickerResult {
  const LocationPickerResult({
    required this.address,
    required this.lat,
    required this.lng,
  });
  final String address;
  final double lat;
  final double lng;

  Map<String, dynamic> toMap() => {'address': address, 'lat': lat, 'lng': lng};
}

/// Reusable full-screen map picker: tap map or search to select a location,
/// then confirm to return address + lat/lng. Used by homeowner and skilled
/// worker dashboards to change their location from the app bar.
class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({
    super.key,
    this.initialAddress,
    this.initialLat,
    this.initialLng,
  });

  final String? initialAddress;
  final double? initialLat;
  final double? initialLng;

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  GoogleMapController? mapController;
  LatLng? _currentPosition;
  LatLng? _selectedPosition;
  final TextEditingController _addressController = TextEditingController();
  List<dynamic> _places = [];
  Timer? _debounce;
  bool _isMapReady = false;

  static const CameraPosition _initialPosition = CameraPosition(
    target: LatLng(8.3252, 123.8550),
    zoom: 14,
  );

  static final String _mapStyle = jsonEncode([
    {
      "featureType": "administrative",
      "elementType": "labels.text.fill",
      "stylers": [
        {"color": "#616770"},
      ],
    },
    {
      "featureType": "landscape",
      "elementType": "geometry",
      "stylers": [
        {"color": "#f7f8fa"},
      ],
    },
    {
      "featureType": "poi",
      "elementType": "geometry",
      "stylers": [
        {"color": "#fdfdfd"},
      ],
    },
    {
      "featureType": "poi",
      "elementType": "labels.text.fill",
      "stylers": [
        {"color": "#93a1ad"},
      ],
    },
    {
      "featureType": "poi.park",
      "elementType": "geometry",
      "stylers": [
        {"color": "#e0ebd4"},
      ],
    },
    {
      "featureType": "road",
      "elementType": "geometry",
      "stylers": [
        {"color": "#ffffff"},
      ],
    },
    {
      "featureType": "road",
      "elementType": "labels.text.fill",
      "stylers": [
        {"color": "#919191"},
      ],
    },
    {
      "featureType": "road.highway",
      "elementType": "geometry",
      "stylers": [
        {"color": "#f5f5f5"},
      ],
    },
    {
      "featureType": "road.arterial",
      "elementType": "geometry",
      "stylers": [
        {"color": "#ffffff"},
      ],
    },
    {
      "featureType": "road.local",
      "elementType": "geometry",
      "stylers": [
        {"color": "#ffffff"},
      ],
    },
    {
      "featureType": "transit",
      "elementType": "geometry",
      "stylers": [
        {"color": "#f2f2f2"},
      ],
    },
    {
      "featureType": "water",
      "elementType": "geometry",
      "stylers": [
        {"color": "#e0efff"},
      ],
    },
    {
      "featureType": "water",
      "elementType": "labels.text.fill",
      "stylers": [
        {"color": "#a5c2e0"},
      ],
    },
  ]);

  @override
  void initState() {
    super.initState();
    if (widget.initialAddress != null && widget.initialAddress!.isNotEmpty) {
      _addressController.text = widget.initialAddress!;
    }
    if (widget.initialLat != null && widget.initialLng != null) {
      _selectedPosition = LatLng(widget.initialLat!, widget.initialLng!);
      _currentPosition = _selectedPosition;
    }
    setState(() => _isMapReady = true);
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
    var result = await Connectivity().checkConnectivity();
    return result.isNotEmpty && result.any((r) => r != ConnectivityResult.none);
  }

  Future<void> _checkLocationPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showErrorDialog('Location services are disabled. Please enable GPS.');
      return;
    }
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always) {
      await _getCurrentLocation();
    } else if (_selectedPosition == null) {
      _showErrorDialog('Location permission denied. Enable it in settings.');
    }
  }

  Future<void> _getCurrentLocation() async {
    try {
      if (!await _isInternetAvailable()) {
        throw Exception('No internet connection.');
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
      await _reverseGeocode(position.latitude, position.longitude);
    } catch (e) {
      if (!mounted) return;
      _showErrorDialog('Error getting location: ${e.toString()}');
    }
  }

  Future<void> _reverseGeocode(double lat, double lng) async {
    final url = Uri.parse(
      'https://maps-ohnpss3o4q-uc.a.run.app/reverse-geocode?lat=$lat&lng=$lng',
    );
    try {
      final response = await http.get(url).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return;
      final data = json.decode(response.body);
      if (data['success'] != true ||
          data['results'] == null ||
          (data['results'] as List).isEmpty)
        return;
      final List results = data['results'];
      String? landmarkAddr;
      LatLng? landmarkCoords;
      String? descriptiveAddr;
      LatLng? descriptiveCoords;
      for (var result in results) {
        final String addr = result['formatted_address'] ?? '';
        final List types = result['types'] ?? [];
        final geometry = result['geometry']?['location'];
        final LatLng resultCoords = geometry != null
            ? LatLng(geometry['lat'], geometry['lng'])
            : LatLng(lat, lng);
        if (addr.contains('+')) continue;
        bool isUnnamed = addr.toLowerCase().contains('unnamed');
        bool isSpecific =
            types.contains('neighborhood') ||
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
      final String bestAddress =
          landmarkAddr ?? descriptiveAddr ?? results[0]['formatted_address'];
      final LatLng bestCoords =
          landmarkCoords ?? descriptiveCoords ?? LatLng(lat, lng);
      if (!mounted) return;
      setState(() {
        _addressController.text = bestAddress;
        _selectedPosition = bestCoords;
        _addressController.selection = TextSelection.fromPosition(
          TextPosition(offset: bestAddress.length),
        );
      });
    } catch (_) {}
  }

  void _searchPlaces(String query) {
    if (query.isEmpty) {
      setState(() => _places = []);
      return;
    }
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final url = Uri.parse(
        'https://maps-ohnpss3o4q-uc.a.run.app/places?input=$query',
      );
      try {
        final response = await http.get(url);
        if (!mounted) return;
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          final List predictions = data['predictions'] ?? [];
          var filtered = predictions.where((p) {
            final desc = p['description']?.toString() ?? '';
            return !desc.contains('+');
          }).toList();
          setState(() {
            _places = filtered.isNotEmpty ? filtered : predictions;
          });
        }
      } catch (_) {
        if (mounted) setState(() => _places = []);
      }
    });
  }

  Future<void> _selectPlace(String placeId, String description) async {
    setState(() {
      _addressController.text = description;
      _addressController.selection = TextSelection.fromPosition(
        TextPosition(offset: description.length),
      );
    });
    final url = Uri.parse(
      'https://maps-ohnpss3o4q-uc.a.run.app/place-details?place_id=$placeId',
    );
    try {
      final response = await http.get(url);
      if (response.statusCode != 200) return;
      final data = json.decode(response.body);
      if (data['success'] != true || data['result'] == null) return;
      final result = data['result'];
      final location = result['geometry']?['location'];
      final String? formattedAddress = result['formatted_address'];
      if (location == null) return;
      final double lat = location['lat'];
      final double lng = location['lng'];
      if (!mounted) return;
      setState(() {
        _selectedPosition = LatLng(lat, lng);
        _places = [];
        if (formattedAddress != null) {
          if (formattedAddress.contains('+') && !description.contains('+')) {
            _addressController.text = description;
          } else {
            _addressController.text = formattedAddress;
          }
        }
      });
      mapController?.animateCamera(
        CameraUpdate.newLatLngZoom(_selectedPosition!, 15),
      );
      if (_addressController.text.contains('+')) {
        await _reverseGeocode(lat, lng);
      }
    } catch (_) {}
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Location Error'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _confirm() {
    final address = _addressController.text.trim();
    if (address.isEmpty) {
      _showErrorDialog('Please select or search for an address.');
      return;
    }
    if (_selectedPosition == null) {
      _showErrorDialog('Please tap on the map to set a location.');
      return;
    }
    Navigator.pop(
      context,
      LocationPickerResult(
        address: address,
        lat: _selectedPosition!.latitude,
        lng: _selectedPosition!.longitude,
      ).toMap(),
    );
  }

  Set<Marker> _createMarkers() {
    if (_selectedPosition == null) return {};
    return {
      Marker(
        markerId: const MarkerId('selected'),
        position: _selectedPosition!,
        icon: BitmapDescriptor.defaultMarkerWithHue(225.0),
        infoWindow: const InfoWindow(title: 'Selected'),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          'Change location',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFF003B73),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Stack(
        children: [
          if (_isMapReady)
            GoogleMap(
              initialCameraPosition: _initialPosition,
              onMapCreated: (GoogleMapController controller) {
                mapController = controller;
                controller.setMapStyle(_mapStyle);
                if (_selectedPosition != null) {
                  controller.animateCamera(
                    CameraUpdate.newLatLngZoom(_selectedPosition!, 15),
                  );
                }
              },
              onTap: (LatLng position) {
                setState(() {
                  _selectedPosition = position;
                  _places = [];
                });
                _reverseGeocode(position.latitude, position.longitude);
              },
              markers: _createMarkers(),
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              padding: const EdgeInsets.only(bottom: 220),
            )
          else
            const Center(child: CircularProgressIndicator()),
          Positioned(
            top: 16,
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
                      hintText: 'Search address...',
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
                              icon: const Icon(
                                Icons.my_location_rounded,
                                color: Colors.redAccent,
                                size: 20,
                              ),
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
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: Colors.grey[100]),
                        itemBuilder: (context, index) {
                          final place = _places[index];
                          return ListTile(
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF003B73,
                                ).withOpacity(0.05),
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
                          Icons.location_on_rounded,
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
                              'Confirm location',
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
                      onPressed: _addressController.text.isNotEmpty
                          ? _confirm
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
                        'CONFIRM',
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
