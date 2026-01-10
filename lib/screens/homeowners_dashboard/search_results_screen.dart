import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shimmer/shimmer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:convert';
import 'provider_details_screen.dart';
import 'service_details_screen.dart';
import 'all_services_screen.dart';

class SearchResultsScreen extends StatefulWidget {
  final String searchQuery;
  final List<Map<String, dynamic>> providers;
  final List<ServiceItem>? matchingServices;

  const SearchResultsScreen({
    super.key,
    required this.searchQuery,
    required this.providers,
    this.matchingServices,
  });

  @override
  State<SearchResultsScreen> createState() => _SearchResultsScreenState();
}

enum SortOption {
  available,
  mostRated,
  nearby,
}

class _SearchResultsScreenState extends State<SearchResultsScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _filteredProviders = [];
  List<Map<String, dynamic>> _unsortedProviders =
      []; // Store original unsorted list
  List<String> _matchedServices = [];
  SortOption _currentSort = SortOption.available;
  Position? _userPosition;

  // Dynamic service icons map that will be populated from Firestore
  Map<String, String> _serviceIcons = {};

  @override
  void initState() {
    super.initState();
    // Get user location for nearby sorting
    _getUserLocation();
    // Load service icons first
    _loadServiceIcons().then((_) {
      _searchProviders();

      // If we have matching services from all_services_screen, use them
      if (widget.matchingServices != null &&
          widget.matchingServices!.isNotEmpty) {
        _processMatchingServices();
      }
    });
  }

  // Get user's current location (same logic as home_dashboard.dart)
  Future<void> _getUserLocation() async {
    try {
      // First try to get current GPS location
      final currentPos = await _getCurrentPosition();
      if (currentPos != null) {
        if (mounted) {
          setState(() {
            _userPosition = currentPos;
          });
        }
        return;
      }

      // Fallback to stored homeowner location
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final doc = await FirebaseFirestore.instance
            .collection('homeowners')
            .doc(user.uid)
            .get();

        if (doc.exists) {
          final data = doc.data()!;
          final coords = _extractHomeownerCoordinates(data);
          if (coords != null && mounted) {
            // Create a Position-like object from coordinates
            // We'll store as Position for consistency
            final position = await Geolocator.getCurrentPosition(
                desiredAccuracy: LocationAccuracy.high);
            setState(() {
              _userPosition = position;
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Error getting user location: $e');
    }
  }

  // Helper to get current GPS position
  Future<Position?> _getCurrentPosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return null;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      return position;
    } catch (e) {
      debugPrint('Error getting current position: $e');
      return null;
    }
  }

  // Extract coordinates from homeowner data (same as home_dashboard.dart)
  Map<String, double>? _extractHomeownerCoordinates(Map<String, dynamic> data) {
    try {
      // Try coordinates field first (GeoPoint)
      final coords = data['coordinates'];
      if (coords is GeoPoint) {
        return {
          'lat': coords.latitude,
          'lng': coords.longitude,
        };
      }

      // Try location field
      final loc = data['location'];
      if (loc is Map) {
        final lat = loc['latitude'] ?? loc['lat'];
        final lng = loc['longitude'] ?? loc['lng'] ?? loc['long'];

        if (lat is num && lng is num) {
          return {
            'lat': lat.toDouble(),
            'lng': lng.toDouble(),
          };
        } else if (lat is String && lng is String) {
          final latDouble = double.tryParse(lat);
          final lngDouble = double.tryParse(lng);
          if (latDouble != null && lngDouble != null) {
            return {
              'lat': latDouble,
              'lng': lngDouble,
            };
          }
        }
      }

      return null;
    } catch (e) {
      debugPrint('Error extracting homeowner coordinates: $e');
      return null;
    }
  }

  // Calculate distance between two coordinates in kilometers
  double _calculateDistance(
      double fromLat, double fromLng, double toLat, double toLng) {
    return Geolocator.distanceBetween(fromLat, fromLng, toLat, toLng) / 1000.0;
  }

  // Extract coordinates from service provider data (same comprehensive logic as home_dashboard.dart)
  Map<String, double>? _extractProviderLocation(Map<String, dynamic> provider) {
    try {
      // 1) Try coordinates field (GeoPoint)
      final coords = provider['coordinates'];
      if (coords is GeoPoint) {
        return {
          'lat': coords.latitude,
          'lng': coords.longitude,
        };
      }

      // 2) Try location field (most common for service providers)
      final loc = provider['location'];
      if (loc is Map) {
        // Check for lat/lng format (service provider format)
        final lat = loc['lat'];
        final lng = loc['lng'];

        if (lat is num && lng is num) {
          return {
            'lat': lat.toDouble(),
            'lng': lng.toDouble(),
          };
        }

        // Check for latitude/longitude format
        final latitude = loc['latitude'];
        final longitude = loc['longitude'] ?? loc['long'];

        if (latitude is num && longitude is num) {
          return {
            'lat': latitude.toDouble(),
            'lng': longitude.toDouble(),
          };
        }

        // Check for nested coordinates
        final nestedCoords = loc['coordinates'];
        if (nestedCoords is GeoPoint) {
          return {
            'lat': nestedCoords.latitude,
            'lng': nestedCoords.longitude,
          };
        }
      }

      // 3) Try serviceInfo.coordinates
      final serviceInfo = provider['serviceInfo'];
      if (serviceInfo is Map) {
        final siCoords = serviceInfo['coordinates'];
        if (siCoords is GeoPoint) {
          return {
            'lat': siCoords.latitude,
            'lng': siCoords.longitude,
          };
        }

        final siLoc = serviceInfo['location'];
        if (siLoc is Map) {
          final lat = siLoc['lat'] ?? siLoc['latitude'];
          final lng = siLoc['lng'] ?? siLoc['longitude'] ?? siLoc['long'];

          if (lat is num && lng is num) {
            return {
              'lat': lat.toDouble(),
              'lng': lng.toDouble(),
            };
          }
        }
      }

      // 4) Try businessInfo.coordinates
      final businessInfo = provider['businessInfo'];
      if (businessInfo is Map) {
        final biCoords = businessInfo['coordinates'];
        if (biCoords is GeoPoint) {
          return {
            'lat': biCoords.latitude,
            'lng': biCoords.longitude,
          };
        }

        final biLoc = businessInfo['location'];
        if (biLoc is Map) {
          final lat = biLoc['lat'] ?? biLoc['latitude'];
          final lng = biLoc['lng'] ?? biLoc['longitude'] ?? biLoc['long'];

          if (lat is num && lng is num) {
            return {
              'lat': lat.toDouble(),
              'lng': lng.toDouble(),
            };
          }
        }
      }

      // 5) Try serviceArea.center
      final serviceArea = provider['serviceArea'];
      if (serviceArea is Map) {
        final center = serviceArea['center'];
        if (center is GeoPoint) {
          return {
            'lat': center.latitude,
            'lng': center.longitude,
          };
        }
      }

      return null;
    } catch (e) {
      debugPrint('Error extracting provider location: $e');
      return null;
    }
  }

  // Load service icons and other service data from Firestore
  Future<void> _loadServiceIcons() async {
    try {
      // First try to load from cache for immediate display
      await _loadCachedServiceIcons();

      // Then fetch fresh data from Firestore
      final snapshot = await FirebaseFirestore.instance
          .collection('services')
          .where('active', isEqualTo: true)
          .get();

      final Map<String, String> icons = {};
      final List<ServiceItem> services = [];

      for (var doc in snapshot.docs) {
        final data = doc.data();
        final name = data['name'] as String?;
        final iconUrl = data['icon'] as String?;
        final description = data['description'] as String?;
        final skills = data['skills'] as List<dynamic>?;
        final category = data['category'] as String?;

        if (name != null && iconUrl != null) {
          icons[name] = iconUrl;

          // Check if the iconUrl is valid
          bool isNetworkImage =
              iconUrl.startsWith('http://') || iconUrl.startsWith('https://');

          // Create a service item for potential matching
          services.add(ServiceItem(
            name,
            iconUrl,
            isNetworkImage: isNetworkImage,
            id: doc.id,
            description: description,
            skills: skills != null ? List<String>.from(skills) : null,
            category: category,
          ));
        }
      }

      if (mounted) {
        setState(() {
          _serviceIcons = icons;

          // If we don't have matching services from the parent, use the ones we just loaded
          if (widget.matchingServices == null ||
              widget.matchingServices!.isEmpty) {
            _processMatchingServicesFromFirestore(services);
          }
        });

        // Cache the service icons for future use
        _cacheServiceIcons(icons, services);
      }
    } catch (e) {
      debugPrint('Error loading service icons: $e');
      // Use default icon for all services if loading fails
    }
  }

  // Load cached service icons
  Future<void> _loadCachedServiceIcons() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedIconsJson = prefs.getString('service_icons');
      final cachedServicesJson = prefs.getString('service_items');

      if (cachedIconsJson != null) {
        final Map<String, dynamic> decodedIcons = jsonDecode(cachedIconsJson);
        final Map<String, String> icons = {};

        decodedIcons.forEach((key, value) {
          icons[key] = value.toString();
        });

        if (mounted) {
          setState(() {
            _serviceIcons = icons;
          });
        }
      }

      if (cachedServicesJson != null &&
          (widget.matchingServices == null ||
              widget.matchingServices!.isEmpty)) {
        final List<dynamic> decodedServices = jsonDecode(cachedServicesJson);
        final List<ServiceItem> services = [];

        for (var item in decodedServices) {
          services.add(ServiceItem(
            item['name'],
            item['iconPath'],
            isNetworkImage: item['isNetworkImage'] ?? false,
            id: item['id'],
            description: item['description'],
            skills: item['skills'] != null
                ? List<String>.from(item['skills'])
                : null,
            category: item['category'],
          ));
        }

        if (mounted) {
          _processMatchingServicesFromFirestore(services);
        }
      }
    } catch (e) {
      debugPrint('Error loading cached service icons: $e');
    }
  }

  // Cache service icons for future use
  Future<void> _cacheServiceIcons(
      Map<String, String> icons, List<ServiceItem> services) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Cache icons
      await prefs.setString('service_icons', jsonEncode(icons));

      // Cache service items
      final List<Map<String, dynamic>> serializedServices = services
          .map((service) => {
                'name': service.name,
                'iconPath': service.iconPath,
                'isNetworkImage': service.isNetworkImage,
                'id': service.id,
                'description': service.description,
                'skills': service.skills,
                'category': service.category,
              })
          .toList();

      await prefs.setString('service_items', jsonEncode(serializedServices));
    } catch (e) {
      debugPrint('Error caching service icons: $e');
    }
  }

  // Process matching services loaded directly from Firestore
  void _processMatchingServicesFromFirestore(List<ServiceItem> services) {
    if (services.isEmpty) return;

    final List<String> serviceNames = [];

    // Add each service name to the matched services list
    for (var service in services) {
      if (!serviceNames.contains(service.name)) {
        serviceNames.add(service.name);
      }
    }

    if (mounted) {
      setState(() {
        _matchedServices = serviceNames;
      });
    }
  }

  // Process matching services from all_services_screen
  void _processMatchingServices() {
    if (widget.matchingServices == null) return;

    final List<String> serviceNames = [];

    // Add each service name to the matched services list
    for (var service in widget.matchingServices!) {
      if (!serviceNames.contains(service.name)) {
        serviceNames.add(service.name);
      }
    }

    setState(() {
      _matchedServices = serviceNames;
    });
  }

  // Filter providers based on selected sort option (using same logic as home_dashboard.dart)
  List<Map<String, dynamic>> _filterProviders(
      List<Map<String, dynamic>> providers) {
    final List<Map<String, dynamic>> filteredList = [];

    switch (_currentSort) {
      case SortOption.available:
        // Filter to show only available providers (same logic as home_dashboard.dart)
        for (var provider in providers) {
          // Check availability - if isAvailable is not set, consider it available
          final isAvailable = provider['isAvailable'] ?? true;

          // Handle different data types
          bool available = true;
          if (isAvailable is bool) {
            available = isAvailable;
          } else if (isAvailable is String) {
            available = isAvailable.toLowerCase() == 'true';
          }

          if (available) {
            filteredList.add(provider);
          }
        }
        break;

      case SortOption.mostRated:
        // Filter to show only 4+ star providers (4.0 and above)
        for (var provider in providers) {
          final rating = _getRatingAsDouble(provider);
          if (rating >= 4.0) {
            filteredList.add(provider);
          }
        }
        break;

      case SortOption.nearby:
        // Filter to show only providers within 5km (same logic as home_dashboard.dart)
        if (_userPosition != null) {
          for (var provider in providers) {
            // Check availability first (same as home_dashboard.dart)
            final isAvailable = provider['isAvailable'] ?? true;

            // Handle different data types
            bool available = true;
            if (isAvailable is bool) {
              available = isAvailable;
            } else if (isAvailable is String) {
              available = isAvailable.toLowerCase() == 'true';
            }

            if (!available) {
              continue; // Skip unavailable providers
            }

            final location = _extractProviderLocation(provider);
            if (location != null) {
              final distance = _calculateDistance(
                _userPosition!.latitude,
                _userPosition!.longitude,
                location['lat']!,
                location['lng']!,
              );

              // Only include providers within 5km
              if (distance <= 5.0) {
                // Update distance in provider data for display
                final updatedProvider = Map<String, dynamic>.from(provider);
                updatedProvider['distanceKm'] = distance;
                filteredList.add(updatedProvider);
              }
            }
          }
        } else {
          // If no location, show all available providers
          for (var provider in providers) {
            final isAvailable = provider['isAvailable'] ?? true;

            // Handle different data types
            bool available = true;
            if (isAvailable is bool) {
              available = isAvailable;
            } else if (isAvailable is String) {
              available = isAvailable.toLowerCase() == 'true';
            }

            if (available) {
              filteredList.add(provider);
            }
          }
        }
        break;
    }

    return filteredList;
  }

  // Sort providers based on selected sort option
  List<Map<String, dynamic>> _sortProviders(
      List<Map<String, dynamic>> providers) {
    final List<Map<String, dynamic>> sortedList = List.from(providers);

    switch (_currentSort) {
      case SortOption.available:
        // Sort by rating (highest first) since we already filtered for available
        sortedList.sort((a, b) {
          final aRating = _getRatingAsDouble(a);
          final bRating = _getRatingAsDouble(b);
          return bRating.compareTo(aRating);
        });
        break;

      case SortOption.mostRated:
        // Sort by rating (highest first)
        sortedList.sort((a, b) {
          final aRating = _getRatingAsDouble(a);
          final bRating = _getRatingAsDouble(b);
          return bRating.compareTo(aRating);
        });
        break;

      case SortOption.nearby:
        // Sort by distance (nearest first)
        if (_userPosition != null) {
          sortedList.sort((a, b) {
            final aLoc = _extractProviderLocation(a);
            final bLoc = _extractProviderLocation(b);

            if (aLoc == null && bLoc == null) return 0;
            if (aLoc == null) return 1; // Put providers without location at end
            if (bLoc == null) return -1;

            final aDistance = _calculateDistance(
              _userPosition!.latitude,
              _userPosition!.longitude,
              aLoc['lat']!,
              aLoc['lng']!,
            );
            final bDistance = _calculateDistance(
              _userPosition!.latitude,
              _userPosition!.longitude,
              bLoc['lat']!,
              bLoc['lng']!,
            );

            return aDistance.compareTo(bDistance);
          });
        } else {
          // If no location, sort by rating
          sortedList.sort((a, b) {
            final aRating = _getRatingAsDouble(a);
            final bRating = _getRatingAsDouble(b);
            return bRating.compareTo(aRating);
          });
        }
        break;
    }

    return sortedList;
  }

  // Helper method to safely convert rating to double
  double _getRatingAsDouble(Map<String, dynamic> provider) {
    final rating = provider['rating'];
    if (rating == null) return 0.0;

    if (rating is double) return rating;
    if (rating is int) return rating.toDouble();
    if (rating is String) {
      return double.tryParse(rating) ?? 0.0;
    }
    return 0.0;
  }

  Future<void> _searchProviders() async {
    setState(() => _isLoading = true);

    try {
      // Always fetch complete provider data from Firestore for search results
      final querySnapshot = await FirebaseFirestore.instance
          .collection('service_providers')
          .where('status', isEqualTo: 'verified')
          .get();

      final providers = querySnapshot.docs.map((doc) {
        final data = doc.data();

        // Debug: Print the raw data structure to see what fields exist
        if (doc.id == querySnapshot.docs.first.id) {
          debugPrint('Raw provider data structure: $data');
          debugPrint('serviceInfo: ${data['serviceInfo']}');
          debugPrint('personalInfo: ${data['personalInfo']}');
          debugPrint('businessInfo: ${data['businessInfo']}');
          debugPrint('serviceType direct: ${data['serviceType']}');
          debugPrint('type direct: ${data['type']}');
        }

        // Extract service type with proper fallback logic
        String serviceType = 'Unknown';
        if (data['serviceInfo']?['serviceType'] != null &&
            data['serviceInfo']['serviceType'].toString().isNotEmpty) {
          serviceType = data['serviceInfo']['serviceType'].toString();
        } else if (data['serviceType'] != null &&
            data['serviceType'].toString().isNotEmpty) {
          serviceType = data['serviceType'].toString();
        } else if (data['type'] != null && data['type'].toString().isNotEmpty) {
          serviceType = data['type'].toString();
        } else if (data['services'] != null &&
            (data['services'] as List).isNotEmpty) {
          // Use first service as service type if available
          serviceType = (data['services'] as List).first.toString();
        }

        // Debug: Print the extracted service type for the first provider
        if (doc.id == querySnapshot.docs.first.id) {
          debugPrint('Extracted serviceType: $serviceType');
          debugPrint(
              'serviceInfo.serviceType: ${data['serviceInfo']?['serviceType']}');
          debugPrint('direct serviceType: ${data['serviceType']}');
          debugPrint('direct type: ${data['type']}');
          debugPrint('services list: ${data['services']}');
        }

        // Extract business name with proper fallback logic
        String businessName = '';
        if (data['businessInfo']?['businessName'] != null &&
            data['businessInfo']['businessName'].toString().isNotEmpty) {
          businessName = data['businessInfo']['businessName'].toString();
        } else if (data['businessName'] != null &&
            data['businessName'].toString().isNotEmpty) {
          businessName = data['businessName'].toString();
        }
        // Don't use personal name as business name to avoid duplication

        // Calculate distance if user location is available
        double? distanceKm;
        if (_userPosition != null) {
          final providerCoords = _extractProviderLocation({
            'location': data['location'],
            'coordinates': data['coordinates'],
            'serviceInfo': data['serviceInfo'],
            'businessInfo': data['businessInfo'],
            'serviceArea': data['serviceArea'],
          });
          if (providerCoords != null) {
            distanceKm = _calculateDistance(
              _userPosition!.latitude,
              _userPosition!.longitude,
              providerCoords['lat']!,
              providerCoords['lng']!,
            );
          }
        }

        return {
          'id': doc.id,
          'name': data['personalInfo']?['fullName'] ?? 'Unknown',
          'businessName': businessName,
          'profileImage': data['profileImage'] ?? '',
          'rating': data['rating'] ?? 4.5,
          'price': data['priceRate']?['baseRate']?.toString() ?? '0',
          'priceType': data['priceRate']?['rateType'] ?? 'Per Hour',
          'experience': data['serviceInfo']?['experience'] ?? '0-1 years',
          'serviceType': serviceType,
          'services': data['services'] ?? [],
          'skills': data['skills'] ?? [],
          'isAvailable': data['isAvailable'] ?? true,
          'location': data['location'] ?? {},
          'distanceKm': distanceKm, // Add distance to provider data
        };
      }).toList();

      // Filter providers based on search query
      final List<Map<String, dynamic>> filteredProviders = [];
      List<String> matchedServices = [];
      final query = widget.searchQuery.toLowerCase();

      // If we have matching services from the parent, use them
      if (widget.matchingServices != null &&
          widget.matchingServices!.isNotEmpty) {
        for (var service in widget.matchingServices!) {
          if (!matchedServices.contains(service.name)) {
            matchedServices.add(service.name);
          }
        }
      } else {
        // Otherwise search in our service icons and Firestore

        // First look for matching services in our dynamic service list
        for (var service in _serviceIcons.keys) {
          if (service.toLowerCase().contains(query)) {
            matchedServices.add(service);
          }
        }

        // If we have no matches yet, try to find matches in the Firestore services collection directly
        try {
          final servicesSnapshot = await FirebaseFirestore.instance
              .collection('services')
              .where('active', isEqualTo: true)
              .get();

          for (var doc in servicesSnapshot.docs) {
            final data = doc.data();
            final name = data['name'] as String?;
            final description = data['description'] as String?;
            final skills = data['skills'] as List<dynamic>?;
            final category = data['category'] as String?;

            bool isMatch = false;

            // Check if name matches
            if (name != null && name.toLowerCase().contains(query)) {
              isMatch = true;
            }

            // Check if description matches
            if (!isMatch &&
                description != null &&
                description.toLowerCase().contains(query)) {
              isMatch = true;
            }

            // Check if category matches
            if (!isMatch &&
                category != null &&
                category.toLowerCase().contains(query)) {
              isMatch = true;
            }

            // Check if any skill matches
            if (!isMatch && skills != null) {
              for (var skill in skills) {
                if (skill is String && skill.toLowerCase().contains(query)) {
                  isMatch = true;
                  break;
                }
              }
            }

            // If we found a match, add it to the matched services
            if (isMatch && name != null && !matchedServices.contains(name)) {
              matchedServices.add(name);

              // Also add to service icons if not already there
              if (!_serviceIcons.containsKey(name) && data['icon'] != null) {
                _serviceIcons[name] = data['icon'] as String;
              }
            }
          }
        } catch (e) {
          debugPrint('Error searching services in Firestore: $e');
        }
      }

      // Then check each provider
      for (final provider in providers) {
        // Check if provider name contains search query
        final name = (provider['name']?.toString() ?? '').toLowerCase();
        final businessName =
            (provider['businessName']?.toString() ?? '').toLowerCase();
        final serviceType =
            (provider['serviceType']?.toString() ?? '').toLowerCase();

        // Check if services contain the search query
        final services = List<String>.from(provider['services'] ?? []);
        final skills = List<String>.from(provider['skills'] ?? []);

        bool matchesService = false;
        for (final service in services) {
          if (service.toLowerCase().contains(query)) {
            matchesService = true;
            if (!matchedServices.contains(service)) {
              matchedServices.add(service);
            }
          }
        }

        // Check if skills contain the search query
        bool matchesSkill = false;
        for (final skill in skills) {
          if (skill.toLowerCase().contains(query)) {
            matchesSkill = true;
            // Add skills as searchable service categories
            if (!matchedServices.contains(skill)) {
              matchedServices.add(skill);
            }
          }
        }

        // Add provider to filtered list if matches any criteria
        if (name.contains(query) ||
            businessName.contains(query) ||
            serviceType.contains(query) ||
            matchesService ||
            matchesSkill) {
          filteredProviders.add(provider);
        }
      }

      // Debug: Print provider data to see what we're getting
      if (filteredProviders.isNotEmpty) {
        debugPrint('First provider data: ${filteredProviders.first}');
        debugPrint(
            'First provider serviceType: ${filteredProviders.first['serviceType']}');
      }

      // Store unsorted list for re-filtering and re-sorting
      _unsortedProviders = List.from(filteredProviders);

      // Apply filtering based on sort option
      final filteredBySort = _filterProviders(filteredProviders);

      // Apply sorting
      final sortedProviders = _sortProviders(filteredBySort);

      setState(() {
        _filteredProviders = sortedProviders;
        _matchedServices = matchedServices;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error searching providers: $e');
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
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
          'Search: "${widget.searchQuery}"',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        actions: [
          // Only show sort button if there are providers to sort
          if (!_isLoading && _filteredProviders.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: _buildSortButtonForAppBar(),
            ),
        ],
      ),
      body: _isLoading
          ? _buildSkeletonUI()
          : _filteredProviders.isEmpty && _matchedServices.isEmpty
              ? _buildNoResultsMessage()
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_matchedServices.isNotEmpty) ...[
                        _buildSectionHeader('Matching Services'),
                        _buildMatchedServicesList(),
                        const SizedBox(height: 16),
                      ],
                      if (_filteredProviders.isNotEmpty) ...[
                        _buildSectionHeaderWithSort(
                            'Found ${_filteredProviders.length} Service Provider${_filteredProviders.length != 1 ? 's' : ''}'),
                        const SizedBox(height: 16),
                        _buildProvidersList(),
                      ],
                    ],
                  ),
                ),
    );
  }

  Widget _buildSkeletonUI() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Services section skeleton
          Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 150,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 16),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 1.0,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: 6,
                  itemBuilder: (context, index) {
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: 60,
                            height: 12,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 32),

          // Providers section skeleton
          Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 200,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 16),
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 3,
                  itemBuilder: (context, index) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 120,
                                  height: 16,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  width: 100,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Container(
                                      width: 60,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      width: 80,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNoResultsMessage() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.search_off_rounded,
            size: 80,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'No results found',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              'We couldn\'t find any service providers matching "${widget.searchQuery}"',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF003B73),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Try a different search',
              style: GoogleFonts.poppins(
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
      ),
    );
  }

  Widget _buildSectionHeaderWithSort(String title) {
    return Text(
      title,
      style: GoogleFonts.poppins(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: Colors.black87,
      ),
    );
  }

  // Sort button for AppBar
  Widget _buildSortButtonForAppBar() {
    String sortLabel;
    switch (_currentSort) {
      case SortOption.available:
        sortLabel = 'Available';
        break;
      case SortOption.mostRated:
        sortLabel = 'Most Rated';
        break;
      case SortOption.nearby:
        sortLabel = 'Nearby';
        break;
    }

    return PopupMenuButton<SortOption>(
      icon: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sort, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Text(
              sortLabel,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.arrow_drop_down, color: Colors.white, size: 18),
          ],
        ),
      ),
      offset: const Offset(0, 50),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      color: Colors.white,
      itemBuilder: (context) => [
        PopupMenuItem<SortOption>(
          value: SortOption.available,
          child: Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                size: 20,
                color: _currentSort == SortOption.available
                    ? const Color(0xFF1e40af)
                    : Colors.grey,
              ),
              const SizedBox(width: 12),
              Text(
                'Available',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: _currentSort == SortOption.available
                      ? FontWeight.w600
                      : FontWeight.normal,
                  color: _currentSort == SortOption.available
                      ? const Color(0xFF1e40af)
                      : Colors.black87,
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem<SortOption>(
          value: SortOption.mostRated,
          child: Row(
            children: [
              Icon(
                Icons.star_outline,
                size: 20,
                color: _currentSort == SortOption.mostRated
                    ? const Color(0xFF1e40af)
                    : Colors.grey,
              ),
              const SizedBox(width: 12),
              Text(
                'Most Rated',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: _currentSort == SortOption.mostRated
                      ? FontWeight.w600
                      : FontWeight.normal,
                  color: _currentSort == SortOption.mostRated
                      ? const Color(0xFF1e40af)
                      : Colors.black87,
                ),
              ),
            ],
          ),
        ),
        PopupMenuItem<SortOption>(
          value: SortOption.nearby,
          child: Row(
            children: [
              Icon(
                Icons.location_on_outlined,
                size: 20,
                color: _currentSort == SortOption.nearby
                    ? const Color(0xFF1e40af)
                    : Colors.grey,
              ),
              const SizedBox(width: 12),
              Text(
                'Nearby',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: _currentSort == SortOption.nearby
                      ? FontWeight.w600
                      : FontWeight.normal,
                  color: _currentSort == SortOption.nearby
                      ? const Color(0xFF1e40af)
                      : Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ],
      onSelected: (SortOption option) {
        setState(() {
          _currentSort = option;
          // Re-filter and re-sort from the original unsorted list
          if (_unsortedProviders.isNotEmpty) {
            // First filter based on the new sort option
            final filtered = _filterProviders(_unsortedProviders);
            // Then sort the filtered results
            _filteredProviders = _sortProviders(filtered);
          } else {
            // Fallback: filter and sort the current list if unsorted list is empty
            final filtered = _filterProviders(_filteredProviders);
            _filteredProviders = _sortProviders(filtered);
          }
        });
      },
    );
  }

  Widget _buildMatchedServicesList() {
    return Container(
      padding: const EdgeInsets.only(bottom: 16),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          childAspectRatio: 1.0,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: _matchedServices.length,
        itemBuilder: (context, index) {
          final service = _matchedServices[index];

          // Try to find the service in the matching services list first
          bool isNetworkImage = false;
          String iconPath = 'assets/icons/service_default.png';
          String? serviceId;

          // First check if we have this service in the matching services from all_services_screen
          if (widget.matchingServices != null) {
            for (var item in widget.matchingServices!) {
              if (item.name == service) {
                iconPath = item.iconPath;
                isNetworkImage = item.isNetworkImage;
                serviceId = item.id;
                break;
              }
            }
          }

          // If not found in matching services, check our dynamic service icons map
          if (iconPath == 'assets/icons/service_default.png' &&
              _serviceIcons.containsKey(service)) {
            String iconUrl = _serviceIcons[service]!;
            if (iconUrl.startsWith('http://') ||
                iconUrl.startsWith('https://')) {
              iconPath = iconUrl;
              isNetworkImage = true;
            } else {
              // For local assets from the service icons map
              iconPath = 'assets/icons/${iconUrl.split('/').last}';
            }
          }

          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ServiceDetailsScreen(
                    serviceName: service,
                    iconPath: iconPath,
                    isNetworkImage: isNetworkImage,
                    serviceId: serviceId,
                  ),
                ),
              );
            },
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF003B73).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: isNetworkImage
                        ? Image.network(
                            iconPath,
                            width: 32,
                            height: 32,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Icon(
                                Icons.handyman,
                                size: 32,
                                color: const Color(0xFF003B73),
                              );
                            },
                          )
                        : Image.asset(
                            iconPath,
                            width: 32,
                            height: 32,
                            errorBuilder: (context, error, stackTrace) {
                              return Icon(
                                Icons.handyman,
                                size: 32,
                                color: const Color(0xFF003B73),
                              );
                            },
                          ),
                  ),
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      service,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildProvidersList() {
    return AnimationLimiter(
      child: ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: _filteredProviders.length,
        padding: EdgeInsets.zero,
        itemBuilder: (context, index) {
          final provider = _filteredProviders[index];
          return AnimationConfiguration.staggeredList(
            position: index,
            duration: const Duration(milliseconds: 375),
            child: SlideAnimation(
              verticalOffset: 50.0,
              child: FadeInAnimation(
                child: Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () async {
                        final currentContext = context;
                        try {
                          // Get complete provider data
                          final doc = await FirebaseFirestore.instance
                              .collection('service_providers')
                              .doc(provider['id'])
                              .get();

                          if (doc.exists && mounted && currentContext.mounted) {
                            final data = doc.data()!;

                            Navigator.push(
                              currentContext,
                              MaterialPageRoute(
                                builder: (context) => ProviderDetailsScreen(
                                  provider: {
                                    'uid': provider['id'],
                                    'name': provider['name'],
                                    'serviceType': provider['serviceType'],
                                    'profileImage': provider['profileImage'],
                                    'rating': provider['rating'],
                                    'serviceInfo': data['serviceInfo'] ?? {},
                                    'skills':
                                        List<String>.from(data['skills'] ?? []),
                                    'experience': provider['experience'],
                                    'priceRate': data['priceRate'] ?? {},
                                    'location': data['location'] ?? {},
                                    'businessInfo': data['businessInfo'] ?? {},
                                    'personalInfo': data['personalInfo'] ?? {},
                                    'address': data['personalInfo']
                                            ?['address'] ??
                                        data['location']?['address'] ??
                                        '',
                                    'orders': data['orders'] ?? 0,
                                    'gallery': data['gallery'] ?? [],
                                  },
                                ),
                              ),
                            );
                          }
                        } catch (e) {
                          // Silently handle error
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: Colors.grey[200],
                              backgroundImage:
                                  (provider['profileImage']?.toString() ?? '')
                                          .isNotEmpty
                                      ? NetworkImage(
                                          provider['profileImage'].toString())
                                      : const AssetImage(
                                              'assets/default_profile.png')
                                          as ImageProvider,
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    provider['name']?.toString() ?? 'Unknown',
                                    style: GoogleFonts.poppins(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  if (provider['businessName']
                                          ?.toString()
                                          .isNotEmpty ==
                                      true) ...[
                                    Text(
                                      provider['businessName'].toString(),
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                  ],
                                  Text(
                                    provider['serviceType']?.toString() ??
                                        'Unknown Service',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: const Color(0xFF003B73),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  // Distance display (if available) - same as home dashboard
                                  if (provider['distanceKm'] != null) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.near_me,
                                          color: Color(0xFF003B73),
                                          size: 14,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${(provider['distanceKm'] as double).toStringAsFixed(1)} km away',
                                          style: GoogleFonts.poppins(
                                            fontSize: 11,
                                            color: Colors.grey[700],
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF003B73)
                                              .withValues(alpha: 0.1),
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.star,
                                              size: 14,
                                              color: Color(0xFFFFD700),
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              (provider['rating'] ?? 0.0)
                                                  .toStringAsFixed(1),
                                              style: GoogleFonts.poppins(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                                color: Colors.black87,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF003B73)
                                                .withValues(alpha: 0.1),
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            'P${provider['price'] ?? '0'} ${provider['priceType'] ?? 'Per Hour'}',
                                            style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w500,
                                              color: Colors.black87,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.arrow_forward_ios,
                                size: 16,
                                color: Color(0xFF003B73),
                              ),
                              onPressed: () {},
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
