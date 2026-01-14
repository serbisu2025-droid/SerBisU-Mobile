import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:google_maps_flutter/google_maps_flutter.dart';

class PlacesSearchScreen extends StatefulWidget {
  const PlacesSearchScreen({super.key});

  @override
  PlacesSearchScreenState createState() => PlacesSearchScreenState();
}

class PlacesSearchScreenState extends State<PlacesSearchScreen> {
  final TextEditingController _controller = TextEditingController();
  List<dynamic> _places = [];
  Timer? _debounce;
  GoogleMapController? _mapController;
  LatLng _selectedLocation = const LatLng(14.5995, 120.9842); // Default: Manila
  final Set<Marker> _markers = {}; // ✅ Stores dynamically added markers

  static const String _firebaseApiUrl =
      "https://us-central1-serbisu-d3fef.cloudfunctions.net/maps/places";

  /// 🔍 Search Places using Firebase Function
  void _searchPlaces(String query) {
    if (query.isEmpty) {
      setState(() => _places = []);
      return;
    }

    // Debounce user input to prevent excessive API calls
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () async {
      final url = Uri.parse("$_firebaseApiUrl?input=$query");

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

  /// 📍 Select a place and update the marker
  void _selectPlace(String? placeId) async {
    if (placeId == null || placeId.isEmpty) {
      debugPrint("Invalid place ID");
      return;
    }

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
              _places = []; // Clear search results after selection
              _controller.clear();

              // ✅ Update marker dynamically
              _markers.clear(); // Clear existing markers
              _markers.add(
                Marker(
                  markerId: const MarkerId("selected_place"),
                  position: _selectedLocation,
                  infoWindow: InfoWindow(
                      title: data['result']?['name'] ?? "Selected Place"),
                ),
              );
            });

            _mapController?.animateCamera(CameraUpdate.newLatLngZoom(
                _selectedLocation, 15)); // Zoom into the selected location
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

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          /// 🗺 Google Map with Dynamic Markers
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: _selectedLocation,
              zoom: 12,
            ),
            onMapCreated: (GoogleMapController controller) {
              _mapController = controller;
            },
            markers: _markers, // ✅ Use the dynamic marker set
          ),

          /// 🔍 Search Bar and List Overlay
          Positioned(
            top: 40,
            left: 20,
            right: 20,
            child: Column(
              children: [
                // Search Bar
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 5,
                        spreadRadius: 2,
                      )
                    ],
                  ),
                  child: TextField(
                    controller: _controller,
                    onChanged: _searchPlaces,
                    decoration: const InputDecoration(
                      hintText: "Search places...",
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.all(16),
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                ),

                // 🔍 Search Results Dropdown
                if (_places.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 5),
                    padding: const EdgeInsets.all(5),
                    color: Colors.white,
                    child: Column(
                      children: _places.map((place) {
                        return ListTile(
                          title: Text(place['description'] ?? "Unknown Place"),
                          onTap: () => _selectPlace(place['place_id']),
                        );
                      }).toList(),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
