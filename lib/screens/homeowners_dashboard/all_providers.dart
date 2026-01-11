import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shimmer/shimmer.dart';
import 'package:unicons/unicons.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'provider_details_screen.dart';
import 'favorite_button.dart';

class AllProvidersScreen extends StatefulWidget {
  const AllProvidersScreen({super.key});

  @override
  State<AllProvidersScreen> createState() => _AllProvidersScreenState();
}

class _AllProvidersScreenState extends State<AllProvidersScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  bool _isLoading = true;
  List<Map<String, dynamic>> _providers = [];
  List<Map<String, dynamic>> _filteredProviders = [];
  String _errorMessage = '';
  String _currentFilter = 'All';
  List<String> _filterOptions = ['All']; // Will be populated dynamically

  final TextEditingController _searchController = TextEditingController();

  // Distance calculation methods
  double _distanceKm(
      double fromLat, double fromLng, double toLat, double toLng) {
    return Geolocator.distanceBetween(fromLat, fromLng, toLat, toLng) / 1000.0;
  }

  /// Get homeowner's current location from GPS or stored profile data
  Future<Map<String, double>?> _getHomeownerLocation() async {
    try {
      // First try to get current GPS location
      final currentPos = await _getCurrentPosition();
      if (currentPos != null) {
        return {
          'lat': currentPos.latitude,
          'lng': currentPos.longitude,
        };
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
          return _extractHomeownerCoordinates(data);
        }
      }

      return null;
    } catch (e) {
      debugPrint('Error getting homeowner location: $e');
      return null;
    }
  }

  /// Extract coordinates from homeowner data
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

  /// Extract coordinates from service provider data
  Map<String, double>? _extractProviderCoordinates(Map<String, dynamic> data) {
    try {
      // 1) Try coordinates field (GeoPoint)
      final coords = data['coordinates'];
      if (coords is GeoPoint) {
        return {
          'lat': coords.latitude,
          'lng': coords.longitude,
        };
      }

      // 2) Try location field (most common for service providers)
      final loc = data['location'];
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
      final serviceInfo = data['serviceInfo'];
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
      final businessInfo = data['businessInfo'];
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
      final serviceArea = data['serviceArea'];
      if (serviceArea is Map) {
        final center = serviceArea['center'];
        if (center is GeoPoint) {
          return {
            'lat': center.latitude,
            'lng': center.longitude,
          };
        }
      }

      // 6) Try locationInfo field (legacy format)
      final locationInfo = data['locationInfo'];
      if (locationInfo is Map) {
        final lat = locationInfo['lat'] ?? locationInfo['latitude'];
        final lng = locationInfo['lng'] ??
            locationInfo['longitude'] ??
            locationInfo['long'];
        if (lat is num && lng is num) {
          return {
            'lat': lat.toDouble(),
            'lng': lng.toDouble(),
          };
        }
      }

      return null;
    } catch (e) {
      debugPrint('Error extracting provider coordinates: $e');
      return null;
    }
  }

  // Location helper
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

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _animationController.forward();
    _loadAllProviders();

    _searchController.addListener(_filterProviders);
  }

  void _filterProviders() {
    if (mounted) {
      setState(() {
        if (_currentFilter == 'All' && _searchController.text.isEmpty) {
          _filteredProviders = List.from(_providers);
        } else {
          _filteredProviders = _providers.where((provider) {
            bool matchesFilter = _currentFilter == 'All' ||
                provider['serviceType'] == _currentFilter;

            bool matchesSearch = _searchController.text.isEmpty ||
                provider['name']
                    .toLowerCase()
                    .contains(_searchController.text.toLowerCase()) ||
                provider['serviceType']
                    .toLowerCase()
                    .contains(_searchController.text.toLowerCase());

            return matchesFilter && matchesSearch;
          }).toList();
        }
      });
    }
  }

  Future<void> _loadAllProviders() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      // Get homeowner's current location for distance calculation
      final homeownerLocation = await _getHomeownerLocation();

      // Fetch only verified providers, ordered by name for alphabetical sorting
      final snapshot = await FirebaseFirestore.instance
          .collection('skilled_worker')
          .where('status', isEqualTo: 'verified')
          .orderBy('personalInfo.fullName')
          .get();

      if (mounted) {
        final List<Map<String, dynamic>> providers = [];

        for (final doc in snapshot.docs) {
          final data = doc.data();

          // Filter by availability - if isAvailable is not set, consider it available
          final isAvailable = data['isAvailable'] ?? true;
          if (!isAvailable) continue;

          // Calculate distance if homeowner location is available
          double? distanceKm;
          if (homeownerLocation != null) {
            final providerCoords = _extractProviderCoordinates(data);
            if (providerCoords != null) {
              distanceKm = _distanceKm(
                  homeownerLocation['lat']!,
                  homeownerLocation['lng']!,
                  providerCoords['lat']!,
                  providerCoords['lng']!);
            }
          }

          providers.add({
            'id': doc.id,
            'name': data['personalInfo']?['fullName'] ?? 'Unknown',
            'serviceType': data['serviceInfo']?['serviceType'] ?? 'Unknown',
            'profileImage': data['profileImage'] ?? '',
            'rating': data['rating'] ?? 4.0,
            'experience': data['serviceInfo']?['experience'] ?? '0-1 years',
            'businessName': data['businessInfo']?['businessName'] ?? '',
            'isVerified': true,
            'address': data['personalInfo']?['address'] ??
                data['location']?['address'] ??
                '',
            'distanceKm': distanceKm,
          });
        }

        // Extract unique service types from providers
        final Set<String> serviceTypes = {'All'};
        for (final provider in providers) {
          final serviceType = provider['serviceType'] as String;
          if (serviceType.isNotEmpty && serviceType != 'Unknown') {
            serviceTypes.add(serviceType);
          }
        }

        // Also load service types from services collection as fallback
        await _loadServiceTypesFromServices(serviceTypes);

        setState(() {
          _providers = providers;
          _filteredProviders = List.from(_providers);
          // Ensure "All" is always first, then sort the rest
          final sortedServiceTypes = serviceTypes.toList()..sort();
          _filterOptions = ['All'] +
              sortedServiceTypes.where((type) => type != 'All').toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading providers: $e');
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load providers. Please try again.';
          _isLoading = false;
        });
      }
    }
  }

  // Helper method to load service types from services collection
  Future<void> _loadServiceTypesFromServices(Set<String> serviceTypes) async {
    try {
      final servicesSnapshot = await FirebaseFirestore.instance
          .collection('services')
          .where('active', isEqualTo: true)
          .get();

      for (final doc in servicesSnapshot.docs) {
        final data = doc.data();
        final serviceName = data['name'] as String?;
        if (serviceName != null && serviceName.isNotEmpty) {
          serviceTypes.add(serviceName);
        }
      }
    } catch (e) {
      debugPrint('Error loading service types from services collection: $e');
      // Continue without failing - we already have service types from providers
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _searchController.dispose();
    super.dispose();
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
          'Service Providers',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(UniconsLine.sliders_v, color: Color(0xFF003B73)),
            onPressed: () {
              // Show filter options
              showModalBottomSheet(
                context: context,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                builder: (context) => _buildFilterBottomSheet(),
              );
            },
          ),
        ],
      ),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: Column(
          children: [
            _buildSearchBar(),
            _buildFilterChips(),
            Expanded(
              child: _isLoading
                  ? _buildLoadingState()
                  : _errorMessage.isNotEmpty
                      ? _buildErrorState()
                      : _filteredProviders.isEmpty
                          ? _buildEmptyState()
                          : _buildProvidersList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      color: Colors.white,
      child: TextField(
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Search service providers',
          hintStyle: GoogleFonts.poppins(
            color: Colors.grey[400],
            fontSize: 14,
          ),
          prefixIcon: Icon(Icons.search, color: Colors.grey[400]),
          filled: true,
          fillColor: Colors.grey[100],
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          contentPadding:
              const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        ),
      ),
    );
  }

  Widget _buildFilterChips() {
    return Container(
      height: 50,
      color: Colors.white,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: _filterOptions.length,
        itemBuilder: (context, index) {
          final filter = _filterOptions[index];
          final isSelected = _currentFilter == filter;

          return Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ChoiceChip(
              label: Text(filter),
              selected: isSelected,
              onSelected: (selected) {
                if (selected) {
                  setState(() {
                    _currentFilter = filter;
                    _filterProviders();
                  });
                }
              },
              backgroundColor: Colors.grey[100],
              selectedColor: const Color(0xFF003B73),
              checkmarkColor: Colors.white,
              labelStyle: GoogleFonts.poppins(
                color: isSelected ? Colors.white : Colors.grey[700],
                fontWeight: isSelected ? FontWeight.w500 : FontWeight.normal,
                fontSize: 12,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFilterBottomSheet() {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: Row(
              children: [
                Text(
                  'Filter Providers',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.grey[100],
                    shape: const CircleBorder(),
                  ),
                ),
              ],
            ),
          ),
          // Scrollable content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Service Type',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Use a more compact layout for filter options
                  Container(
                    constraints: const BoxConstraints(
                      maxHeight: 150, // Reduced height to make room for button
                    ),
                    child: SingleChildScrollView(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _filterOptions.map((filter) {
                          final isSelected = _currentFilter == filter;
                          return ChoiceChip(
                            label: Text(
                              filter,
                              style: GoogleFonts.poppins(fontSize: 12),
                            ),
                            selected: isSelected,
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _currentFilter = filter;
                                  _filterProviders();
                                  Navigator.pop(context);
                                });
                              }
                            },
                            backgroundColor: Colors.grey[100],
                            selectedColor: const Color(0xFF003B73),
                            checkmarkColor: Colors.white,
                            labelStyle: GoogleFonts.poppins(
                              color:
                                  isSelected ? Colors.white : Colors.grey[700],
                              fontWeight: isSelected
                                  ? FontWeight.w500
                                  : FontWeight.normal,
                              fontSize: 12,
                            ),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Fixed Apply button at bottom
          Container(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(
                  color: Colors.grey[200]!,
                  width: 1,
                ),
              ),
            ),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF003B73),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 2,
                ),
                child: Text(
                  'Apply',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.68,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        itemCount: 10,
        itemBuilder: (context, index) {
          return Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
          );
        },
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'Oops! Something went wrong',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _errorMessage,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _loadAllProviders,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF003B73),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Try Again',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            UniconsLine.search,
            size: 64,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            'No Service Providers Found',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _currentFilter == 'All' && _searchController.text.isEmpty
                ? 'Service providers will be available soon'
                : 'Try changing your search or filter',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProvidersList() {
    return RefreshIndicator(
      onRefresh: _loadAllProviders,
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.63,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        itemCount: _filteredProviders.length,
        itemBuilder: (context, index) {
          final provider = _filteredProviders[index];
          return Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 15,
                  offset: const Offset(0, 5),
                  spreadRadius: 0,
                ),
              ],
            ),
            child: InkWell(
              onTap: () => _viewProviderDetails(provider),
              borderRadius: BorderRadius.circular(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    children: [
                      Container(
                        height: 90,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              const Color(0xFF003B73).withValues(alpha: 0.1),
                              const Color(0xFF3b82f6).withValues(alpha: 0.1),
                            ],
                          ),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(20),
                          ),
                        ),
                        child: Center(
                          child: Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.1),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: provider['profileImage'].isNotEmpty
                                ? ClipOval(
                                    child: Image.network(
                                      provider['profileImage'],
                                      fit: BoxFit.cover,
                                      errorBuilder:
                                          (context, error, stackTrace) {
                                        return Center(
                                          child: Icon(
                                            UniconsLine.user,
                                            color: const Color(0xFF003B73),
                                            size: 28,
                                          ),
                                        );
                                      },
                                    ),
                                  )
                                : Center(
                                    child: Icon(
                                      UniconsLine.user,
                                      color: const Color(0xFF003B73),
                                      size: 28,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                      // Favorite button
                      Positioned(
                        top: 8,
                        right: 8,
                        child: FavoriteButton(
                          providerId: provider['id'],
                          providerData: provider,
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                provider['name'],
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1A1A1A),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 6),
                              // Distance display (if available)
                              if (provider['distanceKm'] != null)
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
                              if (provider['distanceKm'] != null)
                                const SizedBox(height: 4),
                              // Address display
                              Row(
                                children: [
                                  Icon(
                                    UniconsLine.map_marker,
                                    size: 12,
                                    color: Colors.grey[600],
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      provider['address'],
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        color: Colors.grey[600],
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.star,
                                    color: Color(0xFFFFD700),
                                    size: 14,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    provider['rating'].toStringAsFixed(1),
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF1A1A1A),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () => _viewProviderDetails(provider),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF003B73),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                                minimumSize: const Size(0, 40),
                              ),
                              child: Text(
                                'View Details',
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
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
          );
        },
      ),
    );
  }

  Future<void> _viewProviderDetails(Map<String, dynamic> provider) async {
    try {
      // Fetch the complete provider data
      final providerDoc = await FirebaseFirestore.instance
          .collection('skilled_worker')
          .doc(provider['id'])
          .get();

      if (providerDoc.exists && mounted) {
        final completeProviderData = providerDoc.data()!;

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ProviderDetailsScreen(
              provider: {
                'uid': provider['id'],
                'name': provider['name'],
                'serviceType': provider['serviceType'],
                'profileImage': provider['profileImage'],
                'rating': provider['rating'],
                'serviceInfo': completeProviderData['serviceInfo'] ?? {},
                'skills':
                    List<String>.from(completeProviderData['skills'] ?? []),
                'experience': provider['experience'],
                'priceRate': completeProviderData['priceRate'],
                'location': completeProviderData['location'] ?? {},
                'businessInfo': completeProviderData['businessInfo'] ?? {},
                'personalInfo': completeProviderData['personalInfo'] ?? {},
                'orders': completeProviderData['orders'] ?? 0,
                'gallery': completeProviderData['gallery'] ?? [],
              },
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error loading provider details: $e');
      Fluttertoast.showToast(
        msg: 'Error loading provider details',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
  }
}
