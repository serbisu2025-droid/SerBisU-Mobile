import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:unicons/unicons.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shimmer/shimmer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:convert';
import 'dart:async';
import '../../utils/page_transitions.dart';
import '../../widgets/animated_bottom_nav.dart';
import '../chat/chat_screen.dart';
import 'notifications_screen.dart';
import 'schedule_screen.dart';
import 'profile_screen.dart';
import 'all_providers.dart';
import 'all_services_screen.dart';
import 'messages_screen.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'provider_details_screen.dart';
import 'service_details_screen.dart';
import 'search_screen.dart';
import 'favorite_button.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'edit_profile_screen.dart';
import '../../services/cache_service.dart';

class HomeDashboard extends StatefulWidget {
  final int initialIndex;

  const HomeDashboard({super.key, this.initialIndex = 0});

  @override
  State<HomeDashboard> createState() => _HomeDashboardState();
}

class _HomeDashboardState extends State<HomeDashboard> {
  int _selectedIndex = 0;
  late PageController _pageController;

  // Initialize _screens directly instead of using late
  final List<Widget> _screens = [
    const HomeContent(),
    const ScheduleScreen(),
    const MessagesScreen(),
    const NotificationsScreen(),
    const ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    // Set the initial index from widget parameter
    _selectedIndex = widget.initialIndex;
    // Initialize page controller with initial index
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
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
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody:
            true, // This ensures the body extends behind the bottom navigation bar
        body: PageView.builder(
          controller: _pageController,
          itemCount: _screens.length,
          onPageChanged: (index) {
            setState(() {
              _selectedIndex = index;
            });
          },
          physics: const NeverScrollableScrollPhysics(),
          itemBuilder: (context, index) {
            return _screens[index];
          },
        ),
        bottomNavigationBar: AnimatedBottomNav(
          selectedIndex: _selectedIndex,
          onItemSelected: (index) {
            setState(() {
              _selectedIndex = index;
              _pageController.jumpToPage(index);
            });
          },
        ),
      ),
    );
  }
}

// Content-aware scroll physics for home content
class ContentAwareScrollPhysics extends ScrollPhysics {
  const ContentAwareScrollPhysics({super.parent});

  @override
  ContentAwareScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return ContentAwareScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) {
    // Always allow scrolling regardless of content size
    return true;
  }

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) {
    // Make scrolling more responsive for short content
    if (position.maxScrollExtent < position.viewportDimension) {
      return offset * 0.8; // Reduce resistance for short content
    }
    return offset;
  }
}

class HomeContent extends StatefulWidget {
  const HomeContent({super.key});

  @override
  State<HomeContent> createState() => _HomeContentState();
}

class _HomeContentState extends State<HomeContent> {
  final PageController _bannerController = PageController();
  List<Map<String, dynamic>> _bannerImages = [
    {
      'image': 'assets/banners/banner1.png',
      'title': 'Home Services',
      'description': 'Get professional home services at your doorstep'
    },
    {
      'image': 'assets/banners/banner1.png',
      'title': 'Special Offers',
      'description': 'Exclusive discounts on popular services'
    },
    {
      'image': 'assets/banners/banner1.png',
      'title': 'Top Professionals',
      'description': 'Connect with verified service experts'
    },
  ];
  bool _isLoading = true;
  List<Map<String, dynamic>> _providers = [];

  // Add variables for search functionality
  List<String> _allServices = [];
  Map<String, List<ServiceItem>> _allServicesMap = {};

  // Add user data variables
  String _userName = '';
  String _userAddress = '';
  String _profileImageUrl = '';

  // Initialize cache service
  final CacheService _cacheService = CacheService();
  // Nearest providers state
  List<Map<String, dynamic>> _nearestProviders = [];
  bool _nearestLoading = true;

  @override
  void initState() {
    super.initState();

    // Load all services for search
    _loadAllServicesForSearch();

    // Load data with caching
    _loadDataWithCache();

    // Load categories data
    _loadCategories();

    // Load services data
    _loadPopularServices();
    // Load nearest providers
    _loadNearestProviders();

    // Debug: Print initial state
    debugPrint('HomeDashboard initialized');
  }

  Future<void> _loadDataWithCache() async {
    try {
      // Show shimmer loading initially
      setState(() {
        _isLoading = true;
      });

      // Load cached data first (in parallel) - this will only load if cache is valid
      await Future.wait([
        _loadCachedUserData(),
        _loadCachedBanners(),
        _loadCachedProviders(),
        _loadCachedCategories(),
        _loadCachedServices(),
        _loadCachedNearestProviders(),
      ]);

      // If we have cached data, stop showing shimmer immediately
      if (_providers.isNotEmpty ||
          _bannerImages.isNotEmpty ||
          _userName.isNotEmpty) {
        setState(() {
          _isLoading = false;
        });
      }

      // Only load fresh data from Firestore if cache is missing or expired
      // This will run in background and update UI when complete
      _loadFreshDataInBackground();
    } catch (e) {
      debugPrint('Error loading data with cache: $e');

      // Fallback to direct loading if caching fails
      _loadData();
    }
  }

  // Load fresh data in background without blocking UI
  Future<void> _loadFreshDataInBackground() async {
    try {
      // Load fresh data from Firestore (in parallel)
      await Future.wait([
        _loadUserData(),
        _loadBannerImages(),
        _loadProviders(),
        _loadCategories(),
        _loadPopularServices(),
        _loadNearestProviders(),
      ]);

      // Update UI with fresh data
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading fresh data in background: $e');
    }
  }

  // Original data loading method as fallback
  Future<void> _loadData() async {
    try {
      await Future.wait([
        _loadBannerImages(),
        _loadProviders(),
        _loadUserData(),
      ]);
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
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

  double _distanceKm(
      double fromLat, double fromLng, double toLat, double toLng) {
    return Geolocator.distanceBetween(fromLat, fromLng, toLat, toLng) / 1000.0;
  }

  Future<void> _loadNearestProviders() async {
    try {
      setState(() {
        _nearestLoading = true;
      });

      // Get homeowner's current location
      final homeownerLocation = await _getHomeownerLocation();

      if (homeownerLocation == null) {
        debugPrint('No homeowner location available for nearest providers');
        setState(() {
          _nearestProviders = [];
          _nearestLoading = false;
        });
        return;
      }

      debugPrint(
          'Homeowner location: ${homeownerLocation['lat']}, ${homeownerLocation['lng']}');

      // Fetch verified and available service providers
      final snapshot = await FirebaseFirestore.instance
          .collection('skilled_worker')
          .where('status', isEqualTo: 'verified')
          .limit(200) // Increased limit for better coverage
          .get();

      final List<Map<String, dynamic>> providersWithDistance = [];
      int processed = 0;
      int withValidCoords = 0;

      for (final doc in snapshot.docs) {
        final data = doc.data();
        processed++;

        // Check availability
        final isAvailable = data['isAvailable'] ?? true;
        if (!isAvailable) {
          continue;
        }

        // Extract provider coordinates using improved logic
        final providerCoords = _extractProviderCoordinates(data);

        if (providerCoords == null) {
          debugPrint('No valid coordinates for provider ${doc.id}');
          continue;
        }

        withValidCoords++;

        // Calculate distance
        final distanceKm = _distanceKm(
            homeownerLocation['lat']!,
            homeownerLocation['lng']!,
            providerCoords['lat']!,
            providerCoords['lng']!);

        // Only include providers within reasonable distance (e.g., 50km)
        if (distanceKm <= 50.0) {
          providersWithDistance.add({
            'id': doc.id,
            'name':
                data['personalInfo']?['fullName'] ?? data['name'] ?? 'Unknown',
            'serviceType': data['serviceInfo']?['serviceType'] ?? 'Unknown',
            'profileImage': data['profileImage'] ?? '',
            'rating': (data['rating'] is num)
                ? (data['rating'] as num).toDouble()
                : 4.8,
            'isVerified': data['status'] == 'verified',
            'location': data['location'] ?? {},
            'distanceKm': distanceKm,
            'coordinates': providerCoords,
          });
        }
      }

      debugPrint(
          'Processed $processed providers, with valid coords: $withValidCoords, within 50km: ${providersWithDistance.length}');

      // Sort by distance (nearest first)
      providersWithDistance.sort((a, b) =>
          (a['distanceKm'] as double).compareTo(b['distanceKm'] as double));

      // Take top 10 nearest providers
      final nearestProviders = providersWithDistance.take(10).toList();

      setState(() {
        _nearestProviders = nearestProviders;
        _nearestLoading = false;
      });

      // Cache the nearest providers
      await _cacheService.cacheNearestProviders(nearestProviders);
      debugPrint('Cached ${nearestProviders.length} nearest providers');
    } catch (e) {
      debugPrint('Error loading nearest providers: $e');
      setState(() {
        _nearestProviders = [];
        _nearestLoading = false;
      });
    }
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

      return null;
    } catch (e) {
      debugPrint('Error extracting provider coordinates: $e');
      return null;
    }
  }

  // Load cached user data
  Future<void> _loadCachedUserData() async {
    try {
      final userData = await _cacheService.getCachedUserData();
      if (userData != null && mounted) {
        setState(() {
          _userName = userData['fullName'] ?? '';
          _userAddress = userData['location'] ?? 'Set your address';
          _profileImageUrl = userData['profileImageUrl'] ?? '';
        });
        debugPrint('Loaded user data from cache');
      }
    } catch (e) {
      debugPrint('Error loading cached user data: $e');
    }
  }

  // Load cached banners
  Future<void> _loadCachedBanners() async {
    try {
      final banners = await _cacheService.getCachedBanners();
      if (banners != null && banners.isNotEmpty && mounted) {
        setState(() {
          _bannerImages = banners;
        });
        debugPrint('Loaded ${banners.length} banners from cache');
      }
    } catch (e) {
      debugPrint('Error loading cached banners: $e');
    }
  }

  // Load cached providers
  Future<void> _loadCachedProviders() async {
    try {
      final providers = await _cacheService.getCachedProviders();
      if (providers != null && providers.isNotEmpty && mounted) {
        setState(() {
          _providers = providers;
        });
        debugPrint('Loaded ${providers.length} providers from cache');
      }
    } catch (e) {
      debugPrint('Error loading cached providers: $e');
    }
  }

  // Load cached categories
  Future<void> _loadCachedCategories() async {
    try {
      final categories = await _cacheService.getCachedCategories();
      if (categories != null && categories.isNotEmpty && mounted) {
        setState(() {
          _categories = categories;
          _categoriesLoading = false;
        });
        debugPrint('Loaded ${categories.length} categories from cache');
      }
    } catch (e) {
      debugPrint('Error loading cached categories: $e');
    }
  }

  // Load cached services
  Future<void> _loadCachedServices() async {
    try {
      final services = await _cacheService.getCachedServices();
      if (services != null && services.isNotEmpty && mounted) {
        setState(() {
          _popularServices = services;
          _servicesLoading = false;
        });
        debugPrint('Loaded ${services.length} services from cache');
      }
    } catch (e) {
      debugPrint('Error loading cached services: $e');
    }
  }

  // Load cached nearest providers
  Future<void> _loadCachedNearestProviders() async {
    try {
      final providers = await _cacheService.getCachedNearestProviders();
      if (providers != null && providers.isNotEmpty && mounted) {
        setState(() {
          _nearestProviders = providers;
          _nearestLoading = false;
        });
        debugPrint('Loaded ${providers.length} nearest providers from cache');
      }
    } catch (e) {
      debugPrint('Error loading cached nearest providers: $e');
    }
  }

  Future<void> _loadBannerImages() async {
    try {
      // Fetch banners from Firestore
      final snapshot = await FirebaseFirestore.instance
          .collection('banners')
          .where('active', isEqualTo: true) // Only get active banners
          .get();

      if (snapshot.docs.isNotEmpty && mounted) {
        // Convert to list of banner objects with position
        final List<Map<String, dynamic>> loadedBanners = snapshot.docs
            .map((doc) => {
                  'id': doc.id,
                  'image': doc.data()['image'] ?? 'assets/banners/banner1.png',
                  'title': doc.data()['title'] ?? 'Home Services',
                  'description': doc.data()['description'] ??
                      'Get professional home services at your doorstep',
                  'link': doc.data()['link'] ?? '',
                  'position': doc.data()['position'] ??
                      999, // Default to high number if no position
                })
            .toList();

        // Sort banners by position
        loadedBanners.sort(
            (a, b) => (a['position'] as num).compareTo(b['position'] as num));

        // If we have banners from Firestore, use them
        if (loadedBanners.isNotEmpty) {
          setState(() {
            _bannerImages = loadedBanners;
          });

          // Cache the banners
          await _cacheService.cacheBanners(loadedBanners);
          debugPrint('Cached ${loadedBanners.length} banners');
        }
      }
    } catch (e) {
      debugPrint('Error loading banner images: $e');
      // Keep default banners on error
    }
  }

  Future<void> _loadProviders() async {
    try {
      // Get homeowner's current location for distance calculation
      final homeownerLocation = await _getHomeownerLocation();

      // Fetch only top rated verified providers for the dashboard
      final snapshot = await FirebaseFirestore.instance
          .collection('skilled_worker')
          .where('status', isEqualTo: 'verified')
          .orderBy('rating', descending: true)
          .limit(20)
          .get();

      if (mounted) {
        final List<Map<String, dynamic>> loadedProviders = [];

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

          loadedProviders.add({
            'id': doc.id,
            'name': data['personalInfo']?['fullName'] ?? 'Unknown',
            'serviceType': data['serviceInfo']?['serviceType'] ?? 'Unknown',
            'profileImage': data['profileImage'] ?? '',
            'rating': data['rating'] ?? 4.8,
            'isVerified': data['status'] == 'verified',
            'location': data['location'] ?? {},
            'personalInfo': data['personalInfo'] ?? {},
            'distanceKm': distanceKm,
          });
        }

        setState(() {
          _providers = loadedProviders;
        });

        // Cache the providers
        await _cacheService.cacheProviders(loadedProviders);
        debugPrint('Cached ${loadedProviders.length} providers');
      }
    } catch (e) {
      debugPrint('Error loading providers: $e');
    }
  }

  // Add method to load user data
  Future<void> _loadUserData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final userData = await FirebaseFirestore.instance
            .collection('homeowners')
            .doc(user.uid)
            .get();

        if (userData.exists && mounted) {
          final data = userData.data();
          if (data != null) {
            final fullName =
                '${data['firstName'] ?? ''} ${data['lastName'] ?? ''}';
            final location = data['location'] ?? 'Set your address';
            final profileImageUrl = data['profileImageUrl'] ?? '';

            setState(() {
              _userName = fullName;
              _userAddress = location;
              _profileImageUrl = profileImageUrl;
            });

            // Cache the user data
            await _cacheService.cacheUserData({
              'fullName': fullName,
              'location': location,
              'profileImageUrl': profileImageUrl,
            });
            debugPrint('Cached user data');
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
    }
  }

  // Add method to navigate to edit profile screen
  void _navigateToEditAddress() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const EditProfileScreen(),
      ),
    ).then((_) {
      // Clear user data cache and reload when returning from edit profile
      _cacheService.clearUserDataCache().then((_) {
        _loadUserData();
      });
    });
  }

  @override
  void dispose() {
    _bannerController.dispose();
    _servicesSubscription?.cancel();
    _categoriesSubscription?.cancel();
    super.dispose();
  }

  // New method to handle search query

  // Method to handle pull to refresh
  Future<void> _refreshData() async {
    try {
      // Set loading state
      setState(() {
        _isLoading = true;
      });

      // Clear all cache to force fresh data loading
      await _cacheService.clearAllCache();

      // Refresh all data in parallel
      await Future.wait([
        _loadUserData(),
        _loadBannerImages(),
        _loadProviders(),
        _loadCategories(),
        _loadPopularServices(),
        _loadAllServicesForSearch(),
        _loadNearestProviders(),
      ]);

      // Update UI
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error refreshing data: $e');

      // Reset loading state
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Load all services from Firestore or cache for search functionality
  Future<void> _loadAllServicesForSearch() async {
    try {
      // Try to load from cache first
      final cachedServicesMap = await _loadCachedServicesMap();

      if (cachedServicesMap != null && cachedServicesMap.isNotEmpty) {
        _updateSearchServicesList(cachedServicesMap);
      }

      // Then try to load from Firestore
      final QuerySnapshot snapshot = await FirebaseFirestore.instance
          .collection('services')
          .where('active', isEqualTo: true)
          .get();

      if (snapshot.docs.isNotEmpty) {
        // Group services by category
        final Map<String, List<ServiceItem>> servicesByCategory = {};

        for (var doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          final category = data['category'] ?? 'Other services';
          final name = data['name'] ?? '';
          final iconUrl = data['icon'] ?? '';
          final description = data['description'] ?? '';
          final skills = data['skills'] as List<dynamic>?;

          if (name.isNotEmpty) {
            if (!servicesByCategory.containsKey(category)) {
              servicesByCategory[category] = [];
            }

            // Check if the iconUrl is valid
            bool isValidUrl = iconUrl.isNotEmpty &&
                (iconUrl.startsWith('http://') ||
                    iconUrl.startsWith('https://'));

            // If the URL is not valid or if it's a Firebase Storage URL, handle accordingly
            String iconPath;
            if (isValidUrl) {
              // For network URLs, use as is
              iconPath = iconUrl;
            } else if (iconUrl.isNotEmpty) {
              // For local assets, ensure they exist in the assets folder
              iconPath = 'assets/icons/${iconUrl.split('/').last}';
              // Use default if the icon doesn't match expected format
              iconPath = 'assets/icons/service_default.png';
            } else {
              // Default icon if no icon provided
              iconPath = 'assets/icons/service_default.png';
            }

            // Create a service item with id and description
            servicesByCategory[category]!.add(
              ServiceItem(
                name,
                iconPath,
                isNetworkImage: isValidUrl,
                id: doc.id,
                description: description,
                skills: skills != null ? List<String>.from(skills) : null,
                category: category,
                iconBgColor: data['iconBgColor'] ?? '#3b82f6',
              ),
            );
          }
        }

        // Cache services for search functionality
        _cacheServicesMap(servicesByCategory);

        // Update the search services list
        _updateSearchServicesList(servicesByCategory);
      }
    } catch (e) {
      debugPrint('Error loading services for search: $e');
      // If we couldn't load services, use cache or empty list
      final cachedServicesMap = await _loadCachedServicesMap();
      if (cachedServicesMap != null && cachedServicesMap.isNotEmpty) {
        _updateSearchServicesList(cachedServicesMap);
      } else {
        _updateSearchServicesList(<String, List<ServiceItem>>{});
      }
    }
  }

  // Update the search services list from the services map and include service provider skills
  void _updateSearchServicesList(Map<String, List<ServiceItem>> servicesMap) {
    // Create a flat list of all service names and skills for search
    final Set<String> searchTerms = <String>{};

    // Add services and their details
    servicesMap.forEach((category, services) {
      // Add category as a searchable term
      searchTerms.add(category);

      for (var service in services) {
        // Add service name
        searchTerms.add(service.name);

        // Add service description words if available
        if (service.description != null && service.description!.isNotEmpty) {
          final descriptionWords = service.description!
              .split(' ')
              .where((word) => word.length > 3) // Only add meaningful words
              .map((word) => word
                  .replaceAll(RegExp(r'[^\w\s]'), '')
                  .trim()) // Remove punctuation
              .where((word) => word.isNotEmpty);
          searchTerms.addAll(descriptionWords);
        }

        // Add skills to the search list if available
        if (service.skills != null && service.skills!.isNotEmpty) {
          searchTerms.addAll(service.skills!);
        }
      }
    });

    // Also fetch skills from service providers to ensure comprehensive search
    _fetchServiceProviderSkills().then((providerSkills) {
      searchTerms.addAll(providerSkills);

      // Update state with the new search terms
      if (mounted) {
        setState(() {
          _allServicesMap = servicesMap;
          _allServices = searchTerms.toList()..sort();
        });
      }
    }).catchError((e) {
      // If fetching provider skills fails, still update with what we have
      if (mounted) {
        setState(() {
          _allServicesMap = servicesMap;
          _allServices = searchTerms.toList()..sort();
        });
      }
    });
  }

  // Fetch skills from service providers to include in search
  Future<Set<String>> _fetchServiceProviderSkills() async {
    final Set<String> skills = <String>{};

    try {
      // Try to load from cache first
      final prefs = await SharedPreferences.getInstance();
      final cachedSkills = prefs.getStringList('provider_skills');

      if (cachedSkills != null && cachedSkills.isNotEmpty) {
        skills.addAll(cachedSkills);
      }

      // Then fetch from Firestore
      final snapshot = await FirebaseFirestore.instance
          .collection('skilled_worker')
          .where('status', isEqualTo: 'verified')
          .get();

      for (var doc in snapshot.docs) {
        final data = doc.data();

        // Check availability - if isAvailable is not set, consider it available
        final isAvailable = data['isAvailable'] ?? true;
        if (!isAvailable) {
          continue; // Skip unavailable providers
        }

        final providerSkills = data['skills'] as List<dynamic>?;
        final serviceType = data['serviceInfo']?['serviceType'] as String?;

        if (providerSkills != null && providerSkills.isNotEmpty) {
          for (var skill in providerSkills) {
            if (skill is String && skill.isNotEmpty) {
              skills.add(skill);
            }
          }
        }

        if (serviceType != null && serviceType.isNotEmpty) {
          skills.add(serviceType);
        }
      }

      // Cache the skills for future use
      await prefs.setStringList('provider_skills', skills.toList());

      return skills;
    } catch (e) {
      debugPrint('Error fetching service provider skills: $e');
      return skills; // Return whatever we have
    }
  }

  // Method removed as it's no longer needed

  // Cache services map for search functionality
  Future<void> _cacheServicesMap(
      Map<String, List<ServiceItem>> servicesMap) async {
    try {
      // Convert services to a format that can be stored in SharedPreferences
      final Map<String, List<Map<String, dynamic>>> serializableServices = {};

      servicesMap.forEach((category, items) {
        serializableServices[category] = items
            .map((item) => {
                  'name': item.name,
                  'iconPath': item.iconPath,
                  'isNetworkImage': item.isNetworkImage,
                  'id': item.id ?? '',
                  'description': item.description ?? '',
                  'skills': item.skills ?? [],
                  'iconBgColor': item.iconBgColor,
                })
            .toList();
      });

      // Store in shared preferences as JSON
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('services_map', jsonEncode(serializableServices));
      debugPrint('Services map cached successfully');
    } catch (e) {
      debugPrint('Error caching services map: $e');
    }
  }

  // Load cached services map
  Future<Map<String, List<ServiceItem>>?> _loadCachedServicesMap() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedData = prefs.getString('services_map');

      if (cachedData != null) {
        final Map<String, dynamic> decoded = jsonDecode(cachedData);
        final Map<String, List<ServiceItem>> result = {};

        decoded.forEach((category, items) {
          if (items is List) {
            result[category] = items.map((item) {
              return ServiceItem(
                item['name'],
                item['iconPath'],
                isNetworkImage: item['isNetworkImage'] ?? false,
                id: item['id'],
                description: item['description'] ?? '',
                skills: item['skills'] != null
                    ? List<String>.from(item['skills'])
                    : null,
                iconBgColor: item['iconBgColor'],
              );
            }).toList();
          }
        });

        debugPrint('Loaded services map from cache');
        return result;
      }
      return null;
    } catch (e) {
      debugPrint('Error loading cached services map: $e');
      return null;
    }
  }

  // New method to handle banner taps with navigation based on link format
  void _handleBannerTap(Map<String, dynamic> banner) {
    final link = banner['link'] as String;

    if (link.isEmpty) return;

    try {
      if (link.startsWith('service/')) {
        // Navigate to service details
        final serviceName = link.substring('service/'.length);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ServiceDetailsScreen(
              serviceName: serviceName,
              iconPath: 'assets/icons/${serviceName.toLowerCase()}.png',
            ),
          ),
        );
      } else if (link.startsWith('provider/')) {
        // Navigate to provider details
        final providerId = link.substring('provider/'.length);
        _navigateToProviderDetails(providerId);
      } else {
        Fluttertoast.showToast(
          msg: 'Banner link: $link',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: Colors.blue,
          textColor: Colors.white,
        );
      }
    } catch (e) {
      debugPrint('Error handling banner tap: $e');
      Fluttertoast.showToast(
        msg: 'Could not navigate to this content',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
  }

  // Helper method to navigate to provider details
  Future<void> _navigateToProviderDetails(String providerId) async {
    try {
      final providerDoc = await FirebaseFirestore.instance
          .collection('skilled_worker')
          .doc(providerId)
          .get();

      if (providerDoc.exists && mounted) {
        final completeProviderData = providerDoc.data()!;

        // Create a properly structured provider object
        final providerDetails = {
          'uid': providerId,
          'name':
              completeProviderData['personalInfo']?['fullName'] ?? 'Unknown',
          'serviceType':
              completeProviderData['serviceInfo']?['serviceType'] ?? 'Unknown',
          'profileImage': completeProviderData['profileImage'] ?? '',
          'rating': completeProviderData['rating'] ?? 4.8,
          'serviceInfo': completeProviderData['serviceInfo'] ?? {},
          'skills': List<String>.from(completeProviderData['skills'] ?? []),
          'experience':
              completeProviderData['serviceInfo']?['experience'] ?? '0-1 years',
          'priceRate': completeProviderData['priceRate'],
          'location': completeProviderData['location'] ?? {},
          'personalInfo': completeProviderData['personalInfo'] ?? {},
          'businessInfo': completeProviderData['businessInfo'] ?? {},
          'orders': completeProviderData['orders'] ?? 0,
          'gallery': completeProviderData['gallery'] ?? [],
          'isVerified': completeProviderData['status'] == 'verified',
        };

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ProviderDetailsScreen(
              provider: providerDetails,
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error navigating to provider details: $e');
      Fluttertoast.showToast(
        msg: 'Error loading provider details',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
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
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            // Main content with CustomScrollView and SliverAppBar
            CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // SliverAppBar for the top section with profile and search
                SliverAppBar(
                  expandedHeight: 120, // Height when expanded (profile visible)
                  collapsedHeight:
                      70, // Height when collapsed (search bar only)
                  pinned: true, // Keep search bar visible when scrolling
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
                    child: FlexibleSpaceBar(
                      background: _buildTopSection(),
                      title:
                          _buildSearchBarForTitle(), // Use original search bar as title
                      titlePadding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      expandedTitleScale: 1.0,
                    ),
                  ),
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(0),
                    child: Container(
                      height: 0,
                      decoration: const BoxDecoration(
                        color: Color.fromARGB(255, 255, 255, 255),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(24),
                          topRight: Radius.circular(24),
                        ),
                      ),
                    ),
                  ),
                ),

                // Main content area with pull to refresh
                SliverFillRemaining(
                  child: Container(
                    margin: const EdgeInsets.only(top: 5),
                    decoration: const BoxDecoration(
                      color: Color.fromARGB(255, 255, 255, 255),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(24),
                        topRight: Radius.circular(24),
                      ),
                    ),
                    child: RefreshIndicator(
                      onRefresh: _refreshData,
                      color: const Color(0xFF003B73),
                      backgroundColor: Colors.white,
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Banner section
                            _isLoading
                                ? _buildBannerShimmer()
                                : _buildBannerCarousel(),

                            // Categories/Quick links row
                            _buildCategoriesRow(),

                            // Popular Services
                            _buildSectionHeader('Popular Services',
                                icon: UniconsLine.star, onViewAll: () {
                              _navigateToAllServices(context);
                            }),

                            // Services list with shimmer
                            _isLoading
                                ? _buildServicesShimmer()
                                : _buildServicesList(),

                            // Top Rated Service Providers
                            _buildSectionHeader('Top Rated Service Providers',
                                icon: UniconsLine.users_alt, onViewAll: () {
                              _navigateToAllProviders(context);
                            }),

                            // Providers list with shimmer
                            _isLoading
                                ? _buildProvidersShimmer()
                                : _buildProvidersList(),

                            // Nearest Service Providers
                            _buildNearestProvidersSectionHeader(),
                            _nearestLoading
                                ? _buildProvidersShimmer()
                                : _buildNearestProvidersList(),

                            // Bottom spacing
                            SizedBox(
                                height:
                                    MediaQuery.of(context).size.height * 0.15),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Method to build search bar for SliverAppBar title (extracted from original)
  Widget _buildSearchBarForTitle() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8),
      child: GestureDetector(
        onTap: () {
          // Navigate to search screen when search bar is tapped
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => SearchScreen(
                allServices: _allServices,
                allServicesMap: _allServicesMap,
                providers: _providers,
              ),
            ),
          );
        },
        child: Container(
          height: 50, // Match original height
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(25),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Row(
            children: [
              Icon(UniconsLine.search, color: Colors.grey[600], size: 24),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  'Search for services',
                  style: GoogleFonts.poppins(
                    color: Colors.grey[600],
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // New method to build the top section with gradient background
  Widget _buildTopSection() {
    return Container(
      color: Colors.transparent,
      child: Column(
        children: [
          // Status bar area (simulated)
          Container(
            height: 24,
            color: Colors.transparent,
          ),

          // User info and actions row
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Row(
              children: [
                // User profile and location info
                Expanded(
                  child: GestureDetector(
                    onTap: _navigateToEditAddress,
                    child: Row(
                      children: [
                        // Profile image
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFF003B73)
                                  .withValues(alpha: 0.2),
                              width: 2,
                            ),
                            color: _profileImageUrl.isEmpty
                                ? const Color(0xFF003B73).withValues(alpha: 0.1)
                                : null,
                          ),
                          child: _profileImageUrl.isNotEmpty
                              ? Center(
                                  child: ClipOval(
                                    child: SizedBox(
                                      width: 36,
                                      height: 36,
                                      child: Image.network(
                                        _profileImageUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder:
                                            (context, error, stackTrace) {
                                          return Icon(
                                            UniconsLine.user,
                                            color: Colors.white,
                                            size: 20,
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                )
                              : Center(
                                  child: Icon(
                                    UniconsLine.user,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                        ),
                        const SizedBox(width: 12),
                        // User name and location
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _userName.isNotEmpty ? _userName : 'Hi there',
                                style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              Row(
                                children: [
                                  Icon(
                                    UniconsLine.map_marker,
                                    size: 14,
                                    color: Colors.white.withValues(alpha: 0.9),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      _userAddress,
                                      style: GoogleFonts.poppins(
                                        color:
                                            Colors.white.withValues(alpha: 0.9),
                                        fontSize: 12,
                                        fontWeight: FontWeight.w400,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Action button (chat only)
                IconButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const ChatScreen()),
                    );
                  },
                  icon: Icon(
                    UniconsLine.comment_dots,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ],
            ),
          ),

          // Spacer for search bar (now handled by SliverAppBar title)
          const SizedBox(height: 5),
        ],
      ),
    );
  }

  // New method to build categories row
  Widget _buildCategoriesRow() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Categories',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 16),
          _categoriesLoading
              ? _buildCategoriesShimmer()
              : _buildCategoriesGrid(),
        ],
      ),
    );
  }

  // Build categories grid from categories collection
  Widget _buildCategoriesGrid() {
    if (_categories.isEmpty) {
      return SizedBox(
        height: 200,
        child: Center(
          child: Text(
            'No categories available',
            style: GoogleFonts.poppins(
              color: Colors.grey[600],
              fontSize: 14,
            ),
          ),
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.8,
      ),
      itemCount: _categories.length,
      itemBuilder: (context, index) {
        final category = _categories[index];
        return _buildCategoryCard(category);
      },
    );
  }

  // Helper method to build category cards with grid layout
  Widget _buildCategoryCard(Map<String, dynamic> category) {
    final name = category['name'] ?? 'Unknown';
    final iconUrl = category['icon'] ?? '';
    final color = category['color'] ?? '#3b82f6';
    final isActive = category['active'] ?? true;

    if (!isActive) return const SizedBox.shrink();

    return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _navigateToCategoryServices(name),
          borderRadius: BorderRadius.circular(16),
          splashColor: Colors.white.withValues(alpha: 0.3),
          highlightColor: Colors.white.withValues(alpha: 0.1),
          child: Container(
            decoration: BoxDecoration(
              color: _parseColor(color),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Category Icon
                Container(
                  width: 48,
                  height: 48,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: iconUrl.isNotEmpty
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            iconUrl,
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Icon(
                                UniconsLine.wrench,
                                color: Colors.white,
                                size: 32,
                              );
                            },
                          ),
                        )
                      : Icon(
                          UniconsLine.wrench,
                          color: Colors.white,
                          size: 32,
                        ),
                ),
                // Category Name
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    name,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ));
  }

  // Helper method to parse hex color string to Color
  Color _parseColor(String colorString) {
    try {
      // Remove # if present
      String hexColor =
          colorString.startsWith('#') ? colorString : '#$colorString';
      // Parse hex color
      return Color(
          int.parse(hexColor.replaceAll('#', ''), radix: 16) + 0xFF000000);
    } catch (e) {
      // Return default blue color if parsing fails
      return const Color(0xFF3B82F6);
    }
  }

  // Navigate to category services
  void _navigateToCategoryServices(String category) {
    Navigator.push(
      context,
      CategoryTransitionPageRoute(
        page: AllServicesScreen(selectedCategory: category),
        categoryName: category,
      ),
    );
  }

  // Shimmer for categories grid
  Widget _buildCategoriesShimmer() {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.8,
      ),
      itemCount: 6,
      itemBuilder: (context, index) {
        return Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                ),
                Container(
                  width: 60,
                  height: 14,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(7),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _navigateToAllServices(BuildContext context) {
    Navigator.of(context).push(
      SlideUpPageRoute(
        page: const AllServicesScreen(),
      ),
    );
  }

  void _navigateToAllProviders(BuildContext context) {
    Navigator.of(context).push(
      SlideUpPageRoute(
        page: const AllProvidersScreen(),
      ),
    );
  }

  Widget _buildSectionHeader(String title,
      {required VoidCallback onViewAll, IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                if (icon != null)
                  Icon(icon, size: 20, color: Color(0xFF003B73)),
                if (icon != null) SizedBox(width: 8),
                Flexible(
                  child: Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          Hero(
            tag: 'view-all-button-${title.toLowerCase().replaceAll(' ', '-')}',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onViewAll,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'View All',
                        style: GoogleFonts.poppins(
                          color: const Color(0xFF003B73),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        UniconsLine.angle_right,
                        size: 14,
                        color: Color(0xFF003B73),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Build section header for nearest providers with refresh button
  Widget _buildNearestProvidersSectionHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Icon(UniconsLine.map_marker,
                    size: 20, color: Color(0xFF003B73)),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Nearest Service Providers',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          // View All button
          Hero(
            tag: 'view-all-button-nearest-providers',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _navigateToAllProviders(context),
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'View All',
                        style: GoogleFonts.poppins(
                          color: const Color(0xFF003B73),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        UniconsLine.angle_right,
                        size: 14,
                        color: Color(0xFF003B73),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Categories data
  List<Map<String, dynamic>> _categories = [];
  bool _categoriesLoading = true;
  StreamSubscription<QuerySnapshot>? _categoriesSubscription;

  // Services data
  List<Map<String, dynamic>> _popularServices = [];
  bool _servicesLoading = true;
  StreamSubscription<QuerySnapshot>? _servicesSubscription;

  // Load categories from Firestore
  Future<void> _loadCategories() async {
    try {
      setState(() => _categoriesLoading = true);

      // Set up real-time listener for categories
      _setupCategoriesListener();
    } catch (e) {
      debugPrint('Error loading categories: $e');

      // Use fallback categories on error
      if (_categories.isEmpty) {
        setState(() {
          _categories = [
            {
              'name': 'Maintenance',
              'icon': '',
              'color': '#10b981',
              'active': true
            },
            {
              'name': 'Cleaning',
              'icon': '',
              'color': '#3b82f6',
              'active': true
            },
            {
              'name': 'Home Improvement',
              'icon': '',
              'color': '#f59e0b',
              'active': true
            },
            {
              'name': 'Handyman Services',
              'icon': '',
              'color': '#8b5cf6',
              'active': true
            },
            {
              'name': 'Painting Services',
              'icon': '',
              'color': '#ef4444',
              'active': true
            },
            {
              'name': 'Other Services',
              'icon': '',
              'color': '#6b7280',
              'active': true
            },
          ];
          _categoriesLoading = false;
        });
      }
    }
  }

  // Set up real-time listener for categories
  void _setupCategoriesListener() {
    try {
      // Cancel existing subscription if any
      _categoriesSubscription?.cancel();

      // Listen for changes in categories collection
      _categoriesSubscription = FirebaseFirestore.instance
          .collection('categories')
          .where('active', isEqualTo: true)
          .snapshots()
          .listen((snapshot) {
        if (mounted) {
          _handleCategoriesSnapshot(snapshot);
        }
      }, onError: (error) {
        debugPrint('Error in categories listener: $error');
        // Fallback to one-time fetch on error
        _fetchCategoriesOnce();
      });
    } catch (error) {
      debugPrint('Error setting up categories listener: $error');
      // Fallback to one-time fetch
      _fetchCategoriesOnce();
    }
  }

  // Handle categories snapshot changes
  void _handleCategoriesSnapshot(QuerySnapshot snapshot) async {
    if (snapshot.docs.isNotEmpty) {
      final categories = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return {
          'id': doc.id,
          'name': data['name'] ?? 'Unknown',
          'icon': data['icon'] ?? '',
          'color': data['color'] ?? '#3b82f6',
          'active': data['active'] ?? true,
          'description': data['description'] ?? '',
        };
      }).toList();

      // Filter active categories manually if needed
      final activeCategories =
          categories.where((cat) => cat['active'] != false).toList();

      if (mounted) {
        setState(() {
          _categories = activeCategories;
          _categoriesLoading = false;
        });
      }

      // Cache the categories
      await _cacheService.cacheCategories(activeCategories);
      debugPrint('Cached ${activeCategories.length} categories');
    } else {
      debugPrint('No categories found in Firestore, using fallback');
      // Use fallback categories if none found
      setState(() {
        _categories = [
          {
            'name': 'Maintenance',
            'icon': '',
            'color': '#10b981',
            'active': true
          },
          {'name': 'Cleaning', 'icon': '', 'color': '#3b82f6', 'active': true},
          {
            'name': 'Home Improvement',
            'icon': '',
            'color': '#f59e0b',
            'active': true
          },
          {
            'name': 'Handyman Services',
            'icon': '',
            'color': '#8b5cf6',
            'active': true
          },
          {
            'name': 'Painting Services',
            'icon': '',
            'color': '#ef4444',
            'active': true
          },
          {
            'name': 'Other Services',
            'icon': '',
            'color': '#6b7280',
            'active': true
          },
        ];
        _categoriesLoading = false;
      });
    }
  }

  // Fallback method for one-time fetch if listener fails
  Future<void> _fetchCategoriesOnce() async {
    try {
      QuerySnapshot snapshot;
      try {
        snapshot = await FirebaseFirestore.instance
            .collection('categories')
            .where('active', isEqualTo: true)
            .get();
      } catch (e) {
        // If that fails, try without the where clause
        debugPrint('Error with active filter, trying without: $e');
        snapshot =
            await FirebaseFirestore.instance.collection('categories').get();
      }

      if (snapshot.docs.isNotEmpty) {
        _handleCategoriesSnapshot(snapshot);
      }
    } catch (e) {
      debugPrint('Error in fallback categories fetch: $e');
    }
  }

  // Load services from Firestore
  Future<void> _loadPopularServices() async {
    try {
      setState(() => _servicesLoading = true);

      // Try to load from cache first for immediate display
      final cachedServices = await _cacheService.getCachedServices();
      if (cachedServices != null && cachedServices.isNotEmpty) {
        setState(() {
          _popularServices = cachedServices;
          _servicesLoading = false;
        });
      }

      // Set up real-time listener for services
      _setupServicesListener();
    } catch (e) {
      debugPrint('Error loading services: $e');

      // Use fallback services on error if no cached services
      if (_popularServices.isEmpty) {
        setState(() {
          _popularServices = [
            {
              'name': 'Plumber',
              'iconPath': 'assets/icons/plumbing.png',
              'isNetworkImage': false,
              'category': 'Maintenance',
              'iconBgColor': '#10b981'
            },
            {
              'name': 'Electric',
              'iconPath': 'assets/icons/electrical.png',
              'isNetworkImage': false,
              'category': 'Maintenance',
              'iconBgColor': '#3b82f6'
            },
            {
              'name': 'Cleaning',
              'iconPath': 'assets/icons/cleaning.png',
              'isNetworkImage': false,
              'category': 'Cleaning',
              'iconBgColor': '#f59e0b'
            },
            {
              'name': 'Painting',
              'iconPath': 'assets/icons/painting.png',
              'isNetworkImage': false,
              'category': 'Home Improvement',
              'iconBgColor': '#ef4444'
            },
            {
              'name': 'Carpentry',
              'iconPath': 'assets/icons/carpentry.png',
              'isNetworkImage': false,
              'category': 'Handyman Services',
              'iconBgColor': '#8b5cf6'
            },
          ];
          _servicesLoading = false;
        });
      }
    }
  }

  // Set up real-time listener for services
  void _setupServicesListener() {
    try {
      // Cancel existing subscription if any
      _servicesSubscription?.cancel();

      // Listen for changes in services collection
      _servicesSubscription = FirebaseFirestore.instance
          .collection('services')
          .where('active', isEqualTo: true)
          .limit(10)
          .snapshots()
          .listen((snapshot) {
        if (mounted) {
          _handleServicesSnapshot(snapshot);
        }
      }, onError: (error) {
        debugPrint('Error in services listener: $error');
        // Fallback to one-time fetch on error
        _fetchServicesOnce();
      });
    } catch (error) {
      debugPrint('Error setting up services listener: $error');
      // Fallback to one-time fetch
      _fetchServicesOnce();
    }
  }

  // Handle services snapshot changes
  void _handleServicesSnapshot(QuerySnapshot snapshot) {
    if (snapshot.docs.isNotEmpty) {
      final services = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;

        // Check if icon URL is valid - services use their own icons, not category icons
        String iconPath;
        final iconUrl = data['icon'] ?? '';
        final bool isNetworkImage = iconUrl.isNotEmpty &&
            (iconUrl.startsWith('http://') || iconUrl.startsWith('https://'));

        if (isNetworkImage) {
          iconPath = iconUrl;
        } else if (iconUrl.isNotEmpty) {
          // For local assets
          iconPath = 'assets/icons/${iconUrl.split('/').last}';
          // Use default if not in known assets
          if (![
            'plumbing.png',
            'electrical.png',
            'cleaning.png',
            'painting.png',
            'carpentry.png',
            'ac.png',
            'sliding.png',
            'flooring.png',
            'gutter.png',
            'laundry.png'
          ].contains(iconPath.split('/').last)) {
            iconPath = 'assets/icons/service_default.png';
          }
        } else {
          iconPath = 'assets/icons/service_default.png';
        }

        return {
          'id': doc.id,
          'name': data['name'] ?? 'Unknown Service',
          'iconPath': iconPath,
          'isNetworkImage': isNetworkImage,
          'category': data['category'] ?? 'Other services',
          'iconBgColor': data['iconBgColor'] ?? '#3b82f6',
        };
      }).toList();

      // Cache services
      // ignore: body_might_complete_normally_catch_error
      _cacheService.cacheServices(services).catchError((e) {
        debugPrint('Error caching services: $e');
      });

      if (mounted) {
        setState(() {
          _popularServices = services;
          _servicesLoading = false;
        });
      }
    } else if (_popularServices.isEmpty) {
      // Use fallback if no services found and no cached services
      setState(() {
        _popularServices = [
          {
            'name': 'Plumber',
            'iconPath': 'assets/icons/plumbing.png',
            'isNetworkImage': false,
            'category': 'Maintenance',
            'iconBgColor': '#10b981'
          },
          {
            'name': 'Electric',
            'iconPath': 'assets/icons/electrical.png',
            'isNetworkImage': false,
            'category': 'Maintenance',
            'iconBgColor': '#3b82f6'
          },
          {
            'name': 'Cleaning',
            'iconPath': 'assets/icons/cleaning.png',
            'isNetworkImage': false,
            'category': 'Cleaning',
            'iconBgColor': '#f59e0b'
          },
          {
            'name': 'Painting',
            'iconPath': 'assets/icons/painting.png',
            'isNetworkImage': false,
            'category': 'Home Improvement',
            'iconBgColor': '#ef4444'
          },
          {
            'name': 'Carpentry',
            'iconPath': 'assets/icons/carpentry.png',
            'isNetworkImage': false,
            'category': 'Handyman Services',
            'iconBgColor': '#8b5cf6'
          },
        ];
        _servicesLoading = false;
      });
    }
  }

  // Fallback method for one-time fetch if listener fails
  Future<void> _fetchServicesOnce() async {
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('services')
          .where('active', isEqualTo: true)
          .limit(10)
          .get();

      if (snapshot.docs.isNotEmpty) {
        _handleServicesSnapshot(snapshot);
      }
    } catch (e) {
      debugPrint('Error in fallback services fetch: $e');
    }
  }

  Widget _buildServicesList() {
    if (_servicesLoading) {
      return _buildServicesShimmer();
    }

    return AnimationLimiter(
      child: SizedBox(
        height: 120,
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          itemCount: _popularServices.length,
          itemBuilder: (context, index) {
            final service = _popularServices[index];
            return AnimationConfiguration.staggeredList(
              position: index,
              duration: const Duration(milliseconds: 375),
              child: SlideAnimation(
                horizontalOffset: 50.0,
                child: FadeInAnimation(
                  child: _buildServiceCard(
                    service['name'],
                    service['iconPath'],
                    isNetworkImage: service['isNetworkImage'] ?? false,
                    id: service['id'],
                    iconBgColor: service['iconBgColor'],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildServiceCard(String title, String iconPath,
      {bool isNetworkImage = false, String? id, String? iconBgColor}) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ServiceDetailsScreen(
              serviceName: title,
              iconPath: iconPath,
              isNetworkImage: isNetworkImage,
              serviceId: id,
            ),
          ),
        );
      },
      child: Container(
        width: 100,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(13),
              blurRadius: 8,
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
                color: iconBgColor != null
                    ? _parseColor(iconBgColor)
                    : const Color(0xFF3b82f6),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: isNetworkImage
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        iconPath,
                        width: 32,
                        height: 32,
                        fit: BoxFit.cover,
                        cacheHeight: 64,
                        cacheWidth: 64,
                        errorBuilder: (context, error, stackTrace) {
                          return Image.asset(
                            'assets/icons/service_default.png',
                            width: 32,
                            height: 32,
                          );
                        },
                      ),
                    )
                  : Image.asset(
                      iconPath,
                      width: 32,
                      height: 32,
                      errorBuilder: (context, error, stackTrace) {
                        return Image.asset(
                          'assets/icons/service_default.png',
                          width: 32,
                          height: 32,
                        );
                      },
                    ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProvidersList() {
    return AnimationLimiter(
      child: SizedBox(
        height: 300,
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          itemCount: _providers.length,
          itemBuilder: (context, index) {
            final provider = _providers[index];
            return AnimationConfiguration.staggeredList(
              position: index,
              duration: const Duration(milliseconds: 375),
              child: SlideAnimation(
                horizontalOffset: 50.0,
                child: FadeInAnimation(
                  child: Container(
                    width: 180,
                    margin: const EdgeInsets.only(right: 16),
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
                                    const Color(0xFF003B73)
                                        .withValues(alpha: 0.1),
                                    const Color(0xFF3b82f6)
                                        .withValues(alpha: 0.1),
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
                                        color:
                                            Colors.black.withValues(alpha: 0.1),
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
                                                  color:
                                                      const Color(0xFF003B73),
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
                                            provider['location']?['address'] ??
                                                provider['personalInfo']
                                                    ?['address'] ??
                                                'Location not available',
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
                                    onPressed: () async {
                                      // Store context in a local variable
                                      final currentContext = context;
                                      try {
                                        // Fetch the complete provider data from Firestore
                                        final providerDoc =
                                            await FirebaseFirestore.instance
                                                .collection('skilled_worker')
                                                .doc(provider['id'])
                                                .get();

                                        if (providerDoc.exists &&
                                            currentContext.mounted) {
                                          final completeProviderData =
                                              providerDoc.data()!;

                                          // Create a properly structured provider object
                                          final providerDetails = {
                                            'uid': provider['id'],
                                            'name': provider['name'],
                                            'serviceType':
                                                provider['serviceType'],
                                            'profileImage':
                                                provider['profileImage'],
                                            'rating': provider['rating'],
                                            'serviceInfo': completeProviderData[
                                                    'serviceInfo'] ??
                                                {},
                                            'skills': List<String>.from(
                                                completeProviderData[
                                                        'skills'] ??
                                                    []),
                                            'experience': completeProviderData[
                                                        'serviceInfo']
                                                    ?['experience'] ??
                                                '0-1 years',
                                            'priceRate': completeProviderData[
                                                'priceRate'],
                                            'location': completeProviderData[
                                                    'location'] ??
                                                {},
                                            'personalInfo':
                                                completeProviderData[
                                                        'personalInfo'] ??
                                                    {},
                                            'businessInfo':
                                                completeProviderData[
                                                        'businessInfo'] ??
                                                    {},
                                            'orders': completeProviderData[
                                                    'orders'] ??
                                                0,
                                            'gallery': completeProviderData[
                                                    'gallery'] ??
                                                [],
                                            'isVerified': completeProviderData[
                                                    'status'] ==
                                                'verified',
                                          };

                                          Navigator.push(
                                            currentContext,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  ProviderDetailsScreen(
                                                provider: providerDetails,
                                              ),
                                            ),
                                          );
                                        }
                                      } catch (e) {
                                        Fluttertoast.showToast(
                                          msg: 'Error loading provider details',
                                          toastLength: Toast.LENGTH_SHORT,
                                          gravity: ToastGravity.BOTTOM,
                                          backgroundColor: Colors.red,
                                          textColor: Colors.white,
                                        );
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF003B73),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 10),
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
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildNearestProvidersList() {
    if (_nearestLoading) {
      return _buildProvidersShimmer();
    }

    if (_nearestProviders.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(
          'No nearby providers found',
          style: GoogleFonts.poppins(
            color: Colors.grey[600],
            fontSize: 13,
          ),
        ),
      );
    }

    return AnimationLimiter(
      child: SizedBox(
        height: 300,
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          itemCount: _nearestProviders.length,
          itemBuilder: (context, index) {
            final provider = _nearestProviders[index];
            final distanceKm = (provider['distanceKm'] as double);
            return AnimationConfiguration.staggeredList(
              position: index,
              duration: const Duration(milliseconds: 375),
              child: SlideAnimation(
                horizontalOffset: 50.0,
                child: FadeInAnimation(
                  child: Container(
                    width: 180,
                    margin: const EdgeInsets.only(right: 16),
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
                                    const Color(0xFF003B73)
                                        .withValues(alpha: 0.1),
                                    const Color(0xFF3b82f6)
                                        .withValues(alpha: 0.1),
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
                                        color:
                                            Colors.black.withValues(alpha: 0.1),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: provider['profileImage']
                                          .toString()
                                          .isNotEmpty
                                      ? ClipOval(
                                          child: Image.network(
                                            provider['profileImage'],
                                            fit: BoxFit.cover,
                                            errorBuilder:
                                                (context, error, stackTrace) {
                                              return Center(
                                                child: Icon(
                                                  UniconsLine.user,
                                                  color:
                                                      const Color(0xFF003B73),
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
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.near_me,
                                          color: Color(0xFF003B73),
                                          size: 14,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${distanceKm.toStringAsFixed(1)} km away',
                                          style: GoogleFonts.poppins(
                                            fontSize: 11,
                                            color: Colors.grey[700],
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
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
                                            provider['location']?['address'] ??
                                                provider['personalInfo']
                                                    ?['address'] ??
                                                'Location not available',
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
                                          (provider['rating'] as double)
                                              .toStringAsFixed(1),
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
                                    onPressed: () async {
                                      final currentContext = context;
                                      try {
                                        final providerDoc =
                                            await FirebaseFirestore.instance
                                                .collection('skilled_worker')
                                                .doc(provider['id'])
                                                .get();

                                        if (providerDoc.exists &&
                                            currentContext.mounted) {
                                          final completeProviderData =
                                              providerDoc.data()!;
                                          final providerDetails = {
                                            'uid': provider['id'],
                                            'name': provider['name'],
                                            'serviceType':
                                                provider['serviceType'],
                                            'profileImage':
                                                provider['profileImage'],
                                            'rating': provider['rating'],
                                            'serviceInfo': completeProviderData[
                                                    'serviceInfo'] ??
                                                {},
                                            'skills': List<String>.from(
                                                completeProviderData[
                                                        'skills'] ??
                                                    []),
                                            'experience': completeProviderData[
                                                        'serviceInfo']
                                                    ?['experience'] ??
                                                '0-1 years',
                                            'priceRate': completeProviderData[
                                                'priceRate'],
                                            'location': completeProviderData[
                                                    'location'] ??
                                                {},
                                            'personalInfo':
                                                completeProviderData[
                                                        'personalInfo'] ??
                                                    {},
                                            'businessInfo':
                                                completeProviderData[
                                                        'businessInfo'] ??
                                                    {},
                                            'orders': completeProviderData[
                                                    'orders'] ??
                                                0,
                                            'gallery': completeProviderData[
                                                    'gallery'] ??
                                                [],
                                            'isVerified': completeProviderData[
                                                    'status'] ==
                                                'verified',
                                          };

                                          Navigator.push(
                                            currentContext,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  ProviderDetailsScreen(
                                                provider: providerDetails,
                                              ),
                                            ),
                                          );
                                        }
                                      } catch (e) {
                                        Fluttertoast.showToast(
                                          msg: 'Error loading provider details',
                                          toastLength: Toast.LENGTH_SHORT,
                                          gravity: ToastGravity.BOTTOM,
                                          backgroundColor: Colors.red,
                                          textColor: Colors.white,
                                        );
                                      }
                                    },
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF003B73),
                                      foregroundColor: Colors.white,
                                      elevation: 0,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 10),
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
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // Enhanced banner carousel
  Widget _buildBannerCarousel() {
    return Container(
      height: 200,
      margin: const EdgeInsets.symmetric(vertical: 16),
      child: Stack(
        children: [
          // Carousel
          CarouselSlider.builder(
            itemCount: _bannerImages.length,
            options: CarouselOptions(
              height: 200,
              viewportFraction: 0.92,
              enlargeCenterPage: true,
              autoPlay: true,
              autoPlayInterval: const Duration(seconds: 5),
              autoPlayAnimationDuration: const Duration(milliseconds: 800),
              autoPlayCurve: Curves.fastOutSlowIn,
              enableInfiniteScroll: true,
              onPageChanged: (index, reason) {
                setState(() {});
              },
            ),
            itemBuilder: (context, index, realIndex) {
              final banner = _bannerImages[index];
              return GestureDetector(
                onTap: () => _handleBannerTap(banner),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.2),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      // Banner image - use network image if URL starts with http, otherwise use asset
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: banner['image'].toString().startsWith('http')
                            ? Image.network(
                                banner['image'],
                                height: 200,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  debugPrint(
                                      'Error loading banner image: $error');
                                  return Image.asset(
                                    'assets/banners/banner1.png',
                                    height: 200,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  );
                                },
                              )
                            : Image.asset(
                                banner['image'],
                                height: 200,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                      ),

                      // Gradient overlay for better text visibility
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.1),
                                Colors.black.withValues(alpha: 0.5),
                              ],
                              stops: const [0.6, 0.8, 1.0],
                            ),
                          ),
                        ),
                      ),

                      // Banner content
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                banner['title'],
                                style: GoogleFonts.poppins(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  shadows: [
                                    Shadow(
                                      blurRadius: 3.0,
                                      color:
                                          Colors.black.withValues(alpha: 0.3),
                                      offset: const Offset(1, 1),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                banner['description'],
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  color: Colors.white,
                                  shadows: [
                                    Shadow(
                                      blurRadius: 3.0,
                                      color:
                                          Colors.black.withValues(alpha: 0.3),
                                      offset: const Offset(1, 1),
                                    ),
                                  ],
                                ),
                              ),
                              // Show a subtle indicator if the banner has a link
                              if (banner['link']?.isNotEmpty == true)
                                Container(
                                  margin: const EdgeInsets.only(top: 8),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.3),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        UniconsLine.arrow_right,
                                        color: Colors.white,
                                        size: 14,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Tap to view',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          color: Colors.white,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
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
        ],
      ),
    );
  }

  // Updated banner shimmer to match new carousel design
  Widget _buildBannerShimmer() {
    return Container(
      height: 200,
      margin: const EdgeInsets.symmetric(vertical: 16),
      child: Stack(
        children: [
          Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
          // Shimmer text placeholder for title
          Positioned(
            bottom: 40,
            left: 32,
            child: Shimmer.fromColors(
              baseColor: Colors.grey[300]!,
              highlightColor: Colors.grey[100]!,
              child: Container(
                width: 120,
                height: 22,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
          // Shimmer text placeholder for description
          Positioned(
            bottom: 16,
            left: 32,
            child: Shimmer.fromColors(
              baseColor: Colors.grey[300]!,
              highlightColor: Colors.grey[100]!,
              child: Container(
                width: 200,
                height: 14,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Shimmer for services list
  Widget _buildServicesShimmer() {
    return SizedBox(
      height: 120,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: 5,
        itemBuilder: (context, index) {
          return Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Container(
              width: 100,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(13),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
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
            ),
          );
        },
      ),
    );
  }

  // Shimmer for providers section
  Widget _buildProvidersShimmer() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(13),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Shimmer.fromColors(
        baseColor: Colors.grey[300]!,
        highlightColor: Colors.grey[100]!,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 150,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              height: 16,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
