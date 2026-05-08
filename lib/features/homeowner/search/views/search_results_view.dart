import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:serbisu/features/homeowner/search/views/all_services_view.dart';
import 'package:shimmer/shimmer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:serbisu/core/utils/distance_utils.dart';
import 'package:serbisu/features/homeowner/search/views/search_filter_view.dart';
import 'package:unicons/unicons.dart';
import 'package:lottie/lottie.dart';
import 'dart:convert';
import 'package:get/get.dart';
import 'package:serbisu/core/utils/match_score_utils.dart';
import 'worker_details_view.dart';

class SearchResultsScreen extends StatefulWidget {
  final String searchQuery;
  final List<Map<String, dynamic>> workers;
  final List<ServiceItem>? matchingServices;

  const SearchResultsScreen({
    super.key,
    required this.searchQuery,
    required this.workers,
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
  List<Map<String, dynamic>> _filteredWorkers = [];
  List<Map<String, dynamic>> _unsortedWorkers =
      []; // Current list for sort (filtered from base)
  /// Workers matching the search query only; never overwritten by filter. Used when opening filter.
  List<Map<String, dynamic>> _baseSearchWorkers = [];
  final SortOption _currentSort = SortOption.available;
  Position? _userPosition;

  /// Last applied filter state; passed back when reopening the filter screen.
  SearchFilterState? _lastFilterState;

  static const int _pageSize = 10;
  int _currentPage = 0;

  // Dynamic service icons map that will be populated from Firestore
  Map<String, String> _serviceIcons = {};

  List<Map<String, dynamic>> get _visibleWorkers {
    if (_filteredWorkers.isEmpty) return [];
    final start = _currentPage * _pageSize;
    if (start >= _filteredWorkers.length) return [];
    final end = (start + _pageSize).clamp(0, _filteredWorkers.length);
    return _filteredWorkers.sublist(start, end);
  }

  int get _totalPages => _filteredWorkers.isEmpty
      ? 0
      : (_filteredWorkers.length / _pageSize).ceil();

  @override
  void initState() {
    super.initState();
    // Get user location first (same pattern as dashboard/all_workers) so distanceKm is set when building workers.
    _getUserLocation().then((_) {
      if (!mounted) return;
      _loadServiceIcons().then((_) {
        if (!mounted) return;
        _searchWorkers();
        if (widget.matchingServices != null &&
            widget.matchingServices!.isNotEmpty) {
          _processMatchingServices();
        }
      });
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
          final coords = DistanceUtils.extractHomeownerCoordinates(data);
          if (coords != null && mounted) {
            setState(() {
              _userPosition = Position(
                latitude: coords['lat']!,
                longitude: coords['lng']!,
                timestamp: DateTime.now(),
                accuracy: 0,
                altitude: 0,
                altitudeAccuracy: 0,
                heading: 0,
                headingAccuracy: 0,
                speed: 0,
                speedAccuracy: 0,
              );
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

  // Process matching services loaded from Firestore (used for search/filter logic; no UI)
  void _processMatchingServicesFromFirestore(List<ServiceItem> _services) {
    // Services from Firestore are used via _serviceIcons in _searchWorkers; no UI state.
  }

  // Process matching services from all_services_screen (used for search filter logic)
  void _processMatchingServices() {
    // Matching services from parent are used in _searchWorkers; no UI state needed.
  }

  // Filter workers based on selected sort option (using same logic as home_dashboard.dart)
  List<Map<String, dynamic>> _filterWorkers(
      List<Map<String, dynamic>> workers) {
    final List<Map<String, dynamic>> filteredList = [];

    switch (_currentSort) {
      case SortOption.available:
        // Filter to show only available workers (same logic as home_dashboard.dart)
        for (var worker in workers) {
          // Check availability - if isAvailable is not set, consider it available
          final isAvailable = worker['isAvailable'] ?? true;

          // Handle different data types
          bool available = true;
          if (isAvailable is bool) {
            available = isAvailable;
          } else if (isAvailable is String) {
            available = isAvailable.toLowerCase() == 'true';
          }

          if (available) {
            filteredList.add(worker);
          }
        }
        break;

      case SortOption.mostRated:
        // Filter to show only 4+ star workers (4.0 and above)
        for (var worker in workers) {
          final rating = _getRatingAsDouble(worker);
          if (rating >= 4.0) {
            filteredList.add(worker);
          }
        }
        break;

      case SortOption.nearby:
        // Filter to show only workers within 5km (same logic as home_dashboard.dart)
        if (_userPosition != null) {
          for (var worker in workers) {
            // Check availability first (same as home_dashboard.dart)
            final isAvailable = worker['isAvailable'] ?? true;

            // Handle different data types
            bool available = true;
            if (isAvailable is bool) {
              available = isAvailable;
            } else if (isAvailable is String) {
              available = isAvailable.toLowerCase() == 'true';
            }

            if (!available) {
              continue; // Skip unavailable workers
            }

            final location = DistanceUtils.extractWorkerCoordinates(worker);
            if (location != null) {
              final distance = DistanceUtils.distanceInKm(
                _userPosition!.latitude,
                _userPosition!.longitude,
                location['lat']!,
                location['lng']!,
              );

              // Only include workers within 5km
              if (distance <= 5.0) {
                // Update distance in worker data for display
                final updateWorker = Map<String, dynamic>.from(worker);
                updateWorker['distanceKm'] = distance;
                filteredList.add(updateWorker);
              }
            }
          }
        } else {
          // If no location, show all available workers
          for (var worker in workers) {
            final isAvailable = worker['isAvailable'] ?? true;

            // Handle different data types
            bool available = true;
            if (isAvailable is bool) {
              available = isAvailable;
            } else if (isAvailable is String) {
              available = isAvailable.toLowerCase() == 'true';
            }

            if (available) {
              filteredList.add(worker);
            }
          }
        }
        break;
    }

    return filteredList;
  }

  // Sort workers based on Match Score logic
  List<Map<String, dynamic>> _sortWorkers(List<Map<String, dynamic>> workers) {
    final List<Map<String, dynamic>> sortedList = List.from(workers);

    // Compute match score for all workers before sorting
    for (final w in sortedList) {
      MatchScoreUtils.computeMatchScore(w);
    }

    switch (_currentSort) {
      case SortOption.nearby:
        // Sort by distance (nearest first), then match score
        sortedList.sort((a, b) {
          final aKm = a['distanceKm'] as num?;
          final bKm = b['distanceKm'] as num?;

          if (aKm == null && bKm == null) {
            final aScore = (a['matchScore'] as num?)?.toDouble() ?? 0.0;
            final bScore = (b['matchScore'] as num?)?.toDouble() ?? 0.0;
            return bScore.compareTo(aScore);
          }
          if (aKm == null) return 1;
          if (bKm == null) return -1;

          final byDist = aKm.toDouble().compareTo(bKm.toDouble());
          if (byDist != 0) return byDist;

          final aScore = (a['matchScore'] as num?)?.toDouble() ?? 0.0;
          final bScore = (b['matchScore'] as num?)?.toDouble() ?? 0.0;
          return bScore.compareTo(aScore);
        });
        break;

      default:
        // Sort by match score (highest first)
        sortedList.sort((a, b) {
          final aScore = (a['matchScore'] as num?)?.toDouble() ?? 0.0;
          final bScore = (b['matchScore'] as num?)?.toDouble() ?? 0.0;
          return bScore.compareTo(aScore);
        });
        break;
    }

    return sortedList;
  }

  // Helper method to safely convert rating to double
  double _getRatingAsDouble(Map<String, dynamic> worker) {
    final rating = worker['rating'];
    if (rating == null) return 0.0;

    if (rating is double) return rating;
    if (rating is int) return rating.toDouble();
    if (rating is String) {
      return double.tryParse(rating) ?? 0.0;
    }
    return 0.0;
  }

  /// Resolves price and priceType for the given service name from worker's servicePricing.
  /// Falls back to worker's priceRate if no service-specific rate is found.
  void _applyServicePriceToWorker(
      Map<String, dynamic> worker, String searchQuery) {
    final sp = worker['servicePricing'];
    if (sp is! Map<String, dynamic> || sp.isEmpty) return;

    final queryLower = searchQuery.trim().toLowerCase();
    String? matchedKey;

    if (queryLower.isNotEmpty) {
      for (final key in sp.keys) {
        final k = key.toString();
        final kLower = k.toLowerCase();
        if (kLower == queryLower) {
          matchedKey = k;
          break;
        }
        if (kLower.contains(queryLower) || queryLower.contains(kLower)) {
          matchedKey = k;
          break;
        }
      }
    }

    // Fallback 1: If no direct match with query, try matching with worker's serviceType
    if (matchedKey == null) {
      final st = worker['serviceType']?.toString().toLowerCase() ?? '';
      if (st.isNotEmpty) {
        for (final key in sp.keys) {
          final k = key.toString().toLowerCase();
          if (k == st || k.contains(st) || st.contains(k)) {
            matchedKey = key.toString();
            break;
          }
        }
      }
    }

    // Fallback 2: Still no match, just take the first available service pricing
    if (matchedKey == null && sp.isNotEmpty) {
      matchedKey = sp.keys.first.toString();
    }

    if (matchedKey == null) return;

    final entry = sp[matchedKey];
    if (entry is! Map<String, dynamic>) return;
    final baseRate = entry['baseRate'];
    double? rate;
    if (baseRate is num) {
      rate = baseRate.toDouble();
    } else if (baseRate != null) {
      rate = double.tryParse(baseRate.toString());
    }
    if (rate != null) {
      worker['price'] = rate.toStringAsFixed(0);
      worker['priceType'] = entry['rateType']?.toString() ?? 'Per Hour';
    }
  }

  Future<void> _searchWorkers() async {
    setState(() => _isLoading = true);

    try {
      // Always fetch complete worker data from Firestore for search results
      final querySnapshot = await FirebaseFirestore.instance
          .collection('skilled_workers')
          .where('status', isEqualTo: 'verified')
          .get();

      final workers = querySnapshot.docs.map((doc) {
        final data = doc.data();

        // Debug: Print the raw data structure to see what fields exist
        if (doc.id == querySnapshot.docs.first.id) {
          debugPrint('Raw worker data structure: $data');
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

        // Debug: Print the extracted service type for the first worker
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
          final workerCoords = DistanceUtils.extractWorkerCoordinates({
            'location': data['location'],
            'coordinates': data['coordinates'],
            'serviceInfo': data['serviceInfo'],
            'businessInfo': data['businessInfo'],
            'serviceArea': data['serviceArea'],
            'locationInfo': data['locationInfo'],
          });
          if (workerCoords != null) {
            distanceKm = DistanceUtils.distanceInKm(
              _userPosition!.latitude,
              _userPosition!.longitude,
              workerCoords['lat']!,
              workerCoords['lng']!,
            );
          }
        }

        final priceRate = data['priceRate'] as Map<String, dynamic>?;
        final servicePricing =
            data['servicePricing'] as Map<String, dynamic>? ?? {};
        return {
          'id': doc.id,
          'name': data['personalInfo']?['fullName'] ?? 'Unknown',
          'businessName': businessName,
          'profileImage': data['profileImage'] ?? '',
          'rating': data['rating'] ?? 4.5,
          'price': priceRate?['baseRate']?.toString() ?? '0',
          'priceType': priceRate?['rateType'] ?? 'Per Hour',
          'servicePricing': servicePricing,
          'priceRate': priceRate ?? {},
          'experience': data['serviceInfo']?['experience'] ?? 'Beginner',
          'serviceType': serviceType,
          'services': data['services'] ?? [],
          'skills': data['skills'] ?? [],
          'isAvailable': data['isAvailable'] ?? true,
          'location': data['location'] ?? {},
          'distanceKm': distanceKm,
          'workStatus': data['workStatus'] ?? 'Available',
        };
      }).toList();

      // Filter workers based on search query
      final List<Map<String, dynamic>> filteredWorkers = [];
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

      // Then check each worker
      for (final worker in workers) {
        // Check if worker name contains search query
        final name = (worker['name']?.toString() ?? '').toLowerCase();
        final businessName =
            (worker['businessName']?.toString() ?? '').toLowerCase();
        final serviceType =
            (worker['serviceType']?.toString() ?? '').toLowerCase();

        // Check if services contain the search query
        final services = List<String>.from(worker['services'] ?? []);
        final skills = List<String>.from(worker['skills'] ?? []);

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

        // Add worker to filtered list if matches any criteria
        if (name.contains(query) ||
            businessName.contains(query) ||
            serviceType.contains(query) ||
            matchesService ||
            matchesSkill) {
          filteredWorkers.add(worker);
        }
      }

      // Apply service-specific pricing for the search query (e.g. Deep Cleaning rate)
      for (final w in filteredWorkers) {
        _applyServicePriceToWorker(w, widget.searchQuery);
      }

      // Debug: Print worker data to see what we're getting
      if (filteredWorkers.isNotEmpty) {
        debugPrint('First worker data: ${filteredWorkers.first}');
        debugPrint(
            'First worker serviceType: ${filteredWorkers.first['serviceType']}');
      }

      // Store base list (search-matched only); never overwrite when applying filter
      _baseSearchWorkers = List.from(filteredWorkers);
      _unsortedWorkers = List.from(filteredWorkers);

      // Apply filtering based on sort option
      final filteredBySort = _filterWorkers(filteredWorkers);

      // Apply sorting
      final sortedWorkers = _sortWorkers(filteredBySort);

      setState(() {
        _filteredWorkers = sortedWorkers;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error searching workers: $e');
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFF003B73),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.back(),
        ),
        title: Text(
          widget.searchQuery,
          style: GoogleFonts.poppins(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            color: Colors.white,
            letterSpacing: 0.2,
          ),
        ),
        actions: [
          if (!_isLoading &&
              (widget.workers.isNotEmpty ||
                  _baseSearchWorkers.isNotEmpty ||
                  _unsortedWorkers.isNotEmpty ||
                  _filteredWorkers.isNotEmpty))
            IconButton(
              icon: const Icon(Icons.tune_rounded, color: Colors.white),
              tooltip: 'Filter & sort',
              onPressed: () {
                // Always use search-matched list so filters respect the search query (e.g. Deep Cleaning).
                final workersToFilter = _baseSearchWorkers.isNotEmpty
                    ? _baseSearchWorkers
                    : _unsortedWorkers.isNotEmpty
                        ? _unsortedWorkers
                        : _filteredWorkers.isNotEmpty
                            ? _filteredWorkers
                            : widget.workers;
                if (workersToFilter.isEmpty) return;
                showSearchFilterDropdown(
                  context,
                  workers: workersToFilter,
                  initialFilterState: _lastFilterState,
                  onApplyFilters: (filtered, state) {
                    if (mounted) {
                      setState(() {
                        _lastFilterState = state;
                        _unsortedWorkers = filtered;
                        _filteredWorkers = List.from(filtered);
                        _currentPage = 0;
                      });
                    }
                  },
                );
              },
            ),
        ],
      ),
      body: _isLoading
          ? _buildSkeletonUI()
          : _filteredWorkers.isEmpty
              ? _buildNoResultsMessage()
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          'Top results',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      _buildWorkersList(),
                      if (_totalPages > 1) _buildPaginationButtons(),
                    ],
                  ),
                ),
    );
  }

  Widget _buildSkeletonUI() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
      child: Shimmer.fromColors(
        baseColor: Colors.grey[300]!,
        highlightColor: Colors.grey[100]!,
        child: ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: 4,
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
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 140,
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
                              width: 56,
                              height: 24,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              width: 72,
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
      ),
    );
  }

  Widget _buildNoResultsMessage() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: 200,
              width: 200,
              child: Lottie.asset(
                'assets/lottie/Empty List.json',
                fit: BoxFit.contain,
                repeat: true,
                animate: true,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No results',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey[800],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'No skilled workers match your search. Try a different term or adjust your filters.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[600],
                height: 1.4,
              ),
            ),
            const SizedBox(height: 28),
            TextButton.icon(
              onPressed: () => Get.back(),
              icon: const Icon(Icons.arrow_back,
                  size: 18, color: Color(0xFF1e40af)),
              label: Text(
                'Back to search',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF1e40af),
                ),
              ),
              style: TextButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaginationButtons() {
    final canGoPrev = _currentPage > 0;
    final canGoNext = _currentPage < _totalPages - 1;
    final start = _currentPage * _pageSize + 1;
    final end =
        (start + _visibleWorkers.length - 1).clamp(0, _filteredWorkers.length);

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$start–$end of ${_filteredWorkers.length}',
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: Colors.grey[600],
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton.icon(
                onPressed:
                    canGoPrev ? () => setState(() => _currentPage--) : null,
                icon: const Icon(Icons.chevron_left, size: 20),
                label: Text(
                  'Previous',
                  style: GoogleFonts.poppins(
                      fontSize: 14, fontWeight: FontWeight.w500),
                ),
              ),
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed:
                    canGoNext ? () => setState(() => _currentPage++) : null,
                icon: const Icon(Icons.chevron_right, size: 20),
                label: Text(
                  'Next',
                  style: GoogleFonts.poppins(
                      fontSize: 14, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWorkersList() {
    final visible = _visibleWorkers;
    return AnimationLimiter(
      child: ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: visible.length,
        padding: EdgeInsets.zero,
        itemBuilder: (context, index) {
          final worker = visible[index];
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
                          // Get complete worker data
                          final doc = await FirebaseFirestore.instance
                              .collection('skilled_workers')
                              .doc(worker['id'])
                              .get();

                          if (doc.exists && mounted && currentContext.mounted) {
                            final data = doc.data()!;

                            // Use service-specific price when available (e.g. Deep Cleaning rate)
                            final displayPrice = worker['price'];
                            final displayPriceType = worker['priceType'];
                            final Map<String, dynamic> priceRateForDetails =
                                (displayPrice != null &&
                                        displayPriceType != null)
                                    ? {
                                        'baseRate': double.tryParse(
                                                displayPrice.toString()) ??
                                            0,
                                        'rateType': displayPriceType.toString(),
                                      }
                                    : (data['priceRate'] ?? {});

                            Get.to(
                              () => WorkerDetailsScreen(
                                worker: {
                                  'uid': worker['id'],
                                  'name': worker['name'],
                                  'serviceType': worker['serviceType'],
                                  'profileImage': worker['profileImage'],
                                  'rating': worker['rating'],
                                  'serviceInfo': data['serviceInfo'] ?? {},
                                  'skills':
                                      List<String>.from(data['skills'] ?? []),
                                  'experience': worker['experience'],
                                  'priceRate': priceRateForDetails,
                                  'servicePricing':
                                      data['servicePricing'] ?? {},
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
                            Stack(
                              children: [
                                CircleAvatar(
                                  radius: 30,
                                  backgroundColor: Colors.grey[200],
                                  backgroundImage:
                                      (worker['profileImage']?.toString() ?? '')
                                              .trim()
                                              .isNotEmpty
                                          ? NetworkImage(
                                              worker['profileImage'].toString())
                                          : null,
                                  child: (worker['profileImage']?.toString() ??
                                              '')
                                          .trim()
                                          .isEmpty
                                      ? Icon(
                                          UniconsLine.user,
                                          color: const Color(0xFF003B73),
                                          size: 30,
                                        )
                                      : null,
                                ),
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Container(
                                    width: 14,
                                    height: 14,
                                    decoration: BoxDecoration(
                                      color: (worker['workStatus'] == 'Busy')
                                          ? Colors.red
                                          : Colors.green,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: Colors.white, width: 2),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    worker['name']?.toString() ?? 'Unknown',
                                    style: GoogleFonts.poppins(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  if (worker['businessName']
                                          ?.toString()
                                          .isNotEmpty ==
                                      true) ...[
                                    Text(
                                      worker['businessName'].toString(),
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                  ],
                                  Text(
                                    worker['serviceType']?.toString() ??
                                        'Unknown Service',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: const Color(0xFF003B73),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  // Distance (km) - always show; use "— km" when unknown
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
                                        worker['distanceKm'] != null &&
                                                worker['distanceKm'] is num
                                            ? '${(worker['distanceKm'] as num).toStringAsFixed(1)} km away'
                                            : '— km',
                                        style: GoogleFonts.poppins(
                                          fontSize: 11,
                                          color: Colors.grey[700],
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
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
                                              (worker['rating'] ?? 0.0)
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
                                              Icons.workspace_premium_rounded,
                                              size: 14,
                                              color: Color(0xFF003B73),
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              worker['experience']?.toString() ?? 'Beginner',
                                              style: GoogleFonts.poppins(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                                color: Colors.black87,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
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
                                        child: Text(
                                          '₱${worker['price'] ?? '0'} ${worker['priceType'] ?? 'Per Hour'}',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: Colors.black87,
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
