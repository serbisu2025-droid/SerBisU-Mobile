import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:serbisu/features/common/chat/ai_chat/ai_chat_view.dart';
import 'package:serbisu/features/homeowner/booking/views/schedule_view.dart';
import 'package:serbisu/features/homeowner/favorites/widget/favorite_button.dart';
import 'package:serbisu/features/homeowner/messages/views/messages_view.dart';
import 'package:serbisu/features/homeowner/notifications/views/notifications_view.dart';
import 'package:serbisu/core/widgets/location_picker_screen.dart';
import 'package:serbisu/features/homeowner/search/views/all_services_view.dart';
import 'package:serbisu/features/homeowner/search/views/search_view.dart';
import 'package:unicons/unicons.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shimmer/shimmer.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:convert';
import 'dart:async';
import 'package:serbisu/core/utils/page_transitions.dart';
import 'package:serbisu/core/widgets/animated_bottom_nav.dart';
import 'package:serbisu/features/homeowner/profile/views/profile_view.dart';
import 'package:serbisu/features/homeowner/search/views/all_workers_view.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:serbisu/features/homeowner/search/views/worker_details_view.dart';
import 'package:get/get.dart';
import 'package:serbisu/app/routes/app_routes.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:serbisu/core/services/cache_service.dart';
import 'package:serbisu/core/utils/distance_utils.dart';
import 'package:cached_network_image/cached_network_image.dart';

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
      color: const Color(0xFF003B73),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        extendBody: true,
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
  State<HomeContent> createState() => Worker();
}

class Worker extends State<HomeContent> {
  final PageController _bannerController = PageController();
  List<Map<String, dynamic>> _bannerImages = [
    {
      'image': 'assets/banners/banner1.png',
      'title': 'Home Services',
      'description': 'Get professional home services at your doorstep',
    },
    {
      'image': 'assets/banners/banner1.png',
      'title': 'Special Offers',
      'description': 'Exclusive discounts on popular services',
    },
    {
      'image': 'assets/banners/banner1.png',
      'title': 'Top Professionals',
      'description': 'Connect with verified service experts',
    },
  ];
  bool _isLoading = true;
  List<Map<String, dynamic>> _workers = [];

  // Add variables for search functionality
  List<String> _allServices = [];
  Map<String, List<ServiceItem>> _allServicesMap = {};

  // Add user data variables
  String _userName = '';
  String _userAddress = '';
  String _profileImageUrl = '';

  // Initialize cache service
  final CacheService _cacheService = CacheService();
  // Nearest workers state
  List<Map<String, dynamic>> _nearestWorkers = [];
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

    // Load nearest workers
    _loadNearestWorkers();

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
        _loadCachedWorkers(),
        _loadCachedCategories(),
        _loadCachedServices(),
        _loadCachedNearestWorkers(),
      ]);

      // If we have cached data, stop showing shimmer immediately
      if (_workers.isNotEmpty ||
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
        _loadWorkers(),
        _loadCategories(),
        _loadPopularServices(),
        _loadNearestWorkers(),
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
      await Future.wait([_loadBannerImages(), _loadWorkers(), _loadUserData()]);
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
        desiredAccuracy: LocationAccuracy.high,
      );
      return position;
    } catch (e) {
      debugPrint('Error getting current position: $e');
      return null;
    }
  }

  Future<void> _loadNearestWorkers() async {
    try {
      setState(() {
        _nearestLoading = true;
      });

      // Get homeowner's current location
      final homeownerLocation = await _getHomeownerLocation();

      if (homeownerLocation == null) {
        debugPrint('No homeowner location available for nearest workers');
        setState(() {
          _nearestWorkers = [];
          _nearestLoading = false;
        });
        return;
      }

      debugPrint(
        'Homeowner location: ${homeownerLocation['lat']}, ${homeownerLocation['lng']}',
      );

      // Fetch verified and available Skilled Workers
      final snapshot = await FirebaseFirestore.instance
          .collection('skilled_workers')
          .where('status', isEqualTo: 'verified')
          .limit(200) // Increased limit for better coverage
          .get();

      final List<Map<String, dynamic>> workersWithDistance = [];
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

        // Extract worker coordinates using shared logic (rejects 0,0 and invalid)
        final workerCoords = DistanceUtils.extractWorkerCoordinates(data);

        if (workerCoords == null) {
          debugPrint('No valid coordinates for worker ${doc.id}');
          continue;
        }

        withValidCoords++;

        // Calculate distance (single shared function)
        final distanceKm = DistanceUtils.distanceInKm(
          homeownerLocation['lat']!,
          homeownerLocation['lng']!,
          workerCoords['lat']!,
          workerCoords['lng']!,
        );

        // Only include workers within reasonable distance (e.g., 50km)
        if (distanceKm <= 50.0) {
          workersWithDistance.add({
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
            'coordinates': workerCoords,
            'experience': data['serviceInfo']?['experience'] ?? 'Beginner',
            'price': _extractPrice(data),
            'priceType': data['priceRate']?['rateType'] ?? 'Per Hour',
            'workStatus': data['workStatus'] ?? 'Available',
          });
        }
      }

      debugPrint(
        'Processed $processed workers, with valid coords: $withValidCoords, within 50km: ${workersWithDistance.length}',
      );

      // Sort by distance (nearest first)
      workersWithDistance.sort(
        (a, b) =>
            (a['distanceKm'] as double).compareTo(b['distanceKm'] as double),
      );

      // Take top 10 nearest workers
      final nearestWorkers = workersWithDistance.take(10).toList();

      setState(() {
        _nearestWorkers = nearestWorkers;
        _nearestLoading = false;
      });

      // Cache the nearest workers
      await _cacheService.cacheNearestWorkers(nearestWorkers);
      debugPrint('Cached ${nearestWorkers.length} nearest workers');
    } catch (e) {
      debugPrint('Error loading nearest workers: $e');
      setState(() {
        _nearestWorkers = [];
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
        return {'lat': currentPos.latitude, 'lng': currentPos.longitude};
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
          return DistanceUtils.extractHomeownerCoordinates(data);
        }
      }

      return null;
    } catch (e) {
      debugPrint('Error getting homeowner location: $e');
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

  // Load cached workers
  Future<void> _loadCachedWorkers() async {
    try {
      final workers = await _cacheService.getCachedWorkers();
      if (workers != null && workers.isNotEmpty && mounted) {
        setState(() {
          _workers = workers;
        });
        debugPrint('Loaded ${workers.length} workers from cache');
      }
    } catch (e) {
      debugPrint('Error loading cached workers: $e');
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

  // Load cached nearest workers
  Future<void> _loadCachedNearestWorkers() async {
    try {
      final workers = await _cacheService.getCachedNearestWorkers();
      if (workers != null && workers.isNotEmpty && mounted) {
        setState(() {
          _nearestWorkers = workers;
          _nearestLoading = false;
        });
        debugPrint('Loaded ${workers.length} nearest workers from cache');
      }
    } catch (e) {
      debugPrint('Error loading cached nearest workers: $e');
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
            .map(
              (doc) => {
                'id': doc.id,
                'image': doc.data()['image'] ?? 'assets/banners/banner1.png',
                'title': doc.data()['title'] ?? 'Home Services',
                'description': doc.data()['description'] ??
                    'Get professional home services at your doorstep',
                'link': doc.data()['link'] ?? '',
                'position': doc.data()['position'] ??
                    999, // Default to high number if no position
              },
            )
            .toList();

        // Sort banners by position
        loadedBanners.sort(
          (a, b) => (a['position'] as num).compareTo(b['position'] as num),
        );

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

  Future<void> _loadWorkers() async {
    try {
      // Get homeowner's current location for distance calculation
      final homeownerLocation = await _getHomeownerLocation();

      // Fetch only top rated verified workers for the dashboard
      final snapshot = await FirebaseFirestore.instance
          .collection('skilled_workers')
          .where('status', isEqualTo: 'verified')
          .orderBy('rating', descending: true)
          .limit(20)
          .get();

      if (mounted) {
        final List<Map<String, dynamic>> loadedWorkers = [];

        for (final doc in snapshot.docs) {
          final data = doc.data();

          // Filter by availability - if isAvailable is not set, consider it available
          final isAvailable = data['isAvailable'] ?? true;
          if (!isAvailable) continue;

          // Calculate distance if homeowner location is available
          double? distanceKm;
          if (homeownerLocation != null) {
            final workerCoords = DistanceUtils.extractWorkerCoordinates(data);
            if (workerCoords != null) {
              distanceKm = DistanceUtils.distanceInKm(
                homeownerLocation['lat']!,
                homeownerLocation['lng']!,
                workerCoords['lat']!,
                workerCoords['lng']!,
              );
            }
          }

          loadedWorkers.add({
            'id': doc.id,
            'name': data['personalInfo']?['fullName'] ?? 'Unknown',
            'serviceType': data['serviceInfo']?['serviceType'] ?? 'Unknown',
            'profileImage': data['profileImage'] ?? '',
            'rating': data['rating'] ?? 4.8,
            'isVerified': data['status'] == 'verified',
            'location': data['location'] ?? {},
            'personalInfo': data['personalInfo'] ?? {},
            'distanceKm': distanceKm,
            'experience': data['serviceInfo']?['experience'] ?? 'Beginner',
            'price': _extractPrice(data),
            'priceType': data['priceRate']?['rateType'] ?? 'Per Hour',
            'workStatus': data['workStatus'] ?? 'Available',
          });
        }

        setState(() {
          _workers = loadedWorkers;
        });

        // Cache the workers
        await _cacheService.cacheWorkers(loadedWorkers);
        debugPrint('Cached ${loadedWorkers.length} workers');
      }
    } catch (e) {
      debugPrint('Error loading workers: $e');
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

  // Open map picker to change location; on confirm update Firestore and refresh.
  void _navigateToEditAddress() {
    final initialAddress =
        _userAddress.isEmpty || _userAddress == 'Set your address'
            ? null
            : _userAddress;
    Get.to(() => LocationPickerScreen(initialAddress: initialAddress))?.then((result) async {
      if (result == null || !mounted) return;
      final address = result['address'] as String?;
      final lat = result['lat'] as double?;
      final lng = result['lng'] as double?;
      if (address == null || lat == null || lng == null) return;
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      try {
        await FirebaseFirestore.instance
            .collection('homeowners')
            .doc(user.uid)
            .update({'location': address, 'coordinates': GeoPoint(lat, lng)});
        if (!mounted) return;
        await _cacheService.clearUserDataCache();
        _loadUserData();
        Fluttertoast.showToast(msg: 'Location updated');
      } catch (e) {
        if (mounted) {
          Fluttertoast.showToast(msg: 'Failed to update location');
        }
        debugPrint('Error updating homeowner location: $e');
      }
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
        _loadWorkers(),
        _loadCategories(),
        _loadPopularServices(),
        _loadAllServicesForSearch(),
        _loadNearestWorkers(),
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

  // Update the search services list from the services map and include Skilled Worker skills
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
              .map(
                (word) => word.replaceAll(RegExp(r'[^\w\s]'), '').trim(),
              ) // Remove punctuation
              .where((word) => word.isNotEmpty);
          searchTerms.addAll(descriptionWords);
        }

        // Add skills to the search list if available
        if (service.skills != null && service.skills!.isNotEmpty) {
          searchTerms.addAll(service.skills!);
        }
      }
    });

    // Also fetch skills from Skilled Workers to ensure comprehensive search
    _fetchServiceWorkerSkills().then((workerSkills) {
      searchTerms.addAll(workerSkills);

      // Update state with the new search terms
      if (mounted) {
        setState(() {
          _allServicesMap = servicesMap;
          _allServices = searchTerms.toList()..sort();
        });
      }
    }).catchError((e) {
      // If fetching worker skills fails, still update with what we have
      if (mounted) {
        setState(() {
          _allServicesMap = servicesMap;
          _allServices = searchTerms.toList()..sort();
        });
      }
    });
  }

  // Fetch skills from Skilled Workers to include in search
  Future<Set<String>> _fetchServiceWorkerSkills() async {
    final Set<String> skills = <String>{};

    try {
      // Try to load from cache first
      final prefs = await SharedPreferences.getInstance();
      final cachedSkills = prefs.getStringList('worker_skills');

      if (cachedSkills != null && cachedSkills.isNotEmpty) {
        skills.addAll(cachedSkills);
      }

      // Then fetch from Firestore
      final snapshot = await FirebaseFirestore.instance
          .collection('skilled_workers')
          .where('status', isEqualTo: 'verified')
          .get();

      for (var doc in snapshot.docs) {
        final data = doc.data();

        // Check availability - if isAvailable is not set, consider it available
        final isAvailable = data['isAvailable'] ?? true;
        if (!isAvailable) {
          continue; // Skip unavailable workers
        }

        final workerSkills = data['skills'] as List<dynamic>?;
        final serviceType = data['serviceInfo']?['serviceType'] as String?;

        if (workerSkills != null && workerSkills.isNotEmpty) {
          for (var skill in workerSkills) {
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
      await prefs.setStringList('worker_skills', skills.toList());

      return skills;
    } catch (e) {
      debugPrint('Error fetching Skilled Worker skills: $e');
      return skills; // Return whatever we have
    }
  }

  // Method removed as it's no longer needed

  // Cache services map for search functionality
  Future<void> _cacheServicesMap(
    Map<String, List<ServiceItem>> servicesMap,
  ) async {
    try {
      // Convert services to a format that can be stored in SharedPreferences
      final Map<String, List<Map<String, dynamic>>> serializableServices = {};

      servicesMap.forEach((category, items) {
        serializableServices[category] = items
            .map(
              (item) => {
                'name': item.name,
                'iconPath': item.iconPath,
                'isNetworkImage': item.isNetworkImage,
                'id': item.id ?? '',
                'description': item.description ?? '',
                'skills': item.skills ?? [],
                'iconBgColor': item.iconBgColor,
              },
            )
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
        Get.toNamed(
          AppRoutes.serviceDetails,
          arguments: {
            'serviceName': serviceName,
            'iconPath': 'assets/icons/${serviceName.toLowerCase()}.png',
            'isNetworkImage': false,
          },
        );
      } else if (link.startsWith('worker/')) {
        // Navigate to worker details
        final workerId = link.substring('worker/'.length);
        _navigateToWorkerDetails(workerId);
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

  // Helper method to navigate to worker details
  Future<void> _navigateToWorkerDetails(String workerId) async {
    try {
      final workerDoc = await FirebaseFirestore.instance
          .collection('skilled_workers')
          .doc(workerId)
          .get();

      if (workerDoc.exists && mounted) {
        final completeWorkerData = workerDoc.data()!;

        // Create a properly structured worker object
        final workerDetails = {
          'uid': workerId,
          'name': completeWorkerData['personalInfo']?['fullName'] ?? 'Unknown',
          'serviceType':
              completeWorkerData['serviceInfo']?['serviceType'] ?? 'Unknown',
          'profileImage': completeWorkerData['profileImage'] ?? '',
          'rating': completeWorkerData['rating'] ?? 4.8,
          'serviceInfo': completeWorkerData['serviceInfo'] ?? {},
          'skills': List<String>.from(completeWorkerData['skills'] ?? []),
          'experience':
              completeWorkerData['serviceInfo']?['experience'] ?? 'Beginner',
          'priceRate': completeWorkerData['priceRate'],
          'location': completeWorkerData['location'] ?? {},
          'personalInfo': completeWorkerData['personalInfo'] ?? {},
          'businessInfo': completeWorkerData['businessInfo'] ?? {},
          'orders': completeWorkerData['orders'] ?? 0,
          'gallery': completeWorkerData['gallery'] ?? [],
          'isVerified': completeWorkerData['status'] == 'verified',
          'workStatus': completeWorkerData['workStatus'] ?? 'Available',
        };

        Get.to(() => WorkerDetailsScreen(worker: workerDetails));
      }
    } catch (e) {
      debugPrint('Error navigating to worker details: $e');
      Fluttertoast.showToast(
        msg: 'Error loading worker details',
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
      color: const Color(0xFF003B73),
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
                  backgroundColor: const Color(0xFF003B73),
                  flexibleSpace: FlexibleSpaceBar(
                    background: _buildTopSection(),
                    title:
                        _buildSearchBarForTitle(), // Use original search bar as title
                    titlePadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    expandedTitleScale: 1.0,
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
                            _buildSectionHeader(
                              'Popular Services',
                              icon: UniconsLine.star,
                              onViewAll: () {
                                _navigateToAllServices(context);
                              },
                            ),

                            // Services list with shimmer
                            _isLoading
                                ? _buildServicesShimmer()
                                : _buildServicesList(),

                            // Top Rated Skilled Workers
                            _buildSectionHeader(
                              'Top Rated Skilled Workers',
                              icon: UniconsLine.users_alt,
                              onViewAll: () {
                                _navigateToAllWorkers(context);
                              },
                            ),

                            //  list with shimmer
                            _isLoading
                                ? _buildWorkersShimmer()
                                : _buildWorkersList(),

                            // Nearest Skilled Workers
                            _buildNearestWorkersSectionHeader(),
                            _nearestLoading
                                ? _buildWorkersShimmer()
                                : _buildNearestWorkersList(),

                            // Bottom spacing
                            SizedBox(
                              height: MediaQuery.of(context).size.height * 0.15,
                            ),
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
          Get.to(() => SearchScreen(
                allServices: _allServices,
                allServicesMap: _allServicesMap,
                workers: _workers,
              ));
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
          Container(height: 24, color: Colors.transparent),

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
                              color: const Color(
                                0xFF003B73,
                              ).withOpacity(0.2),
                              width: 2,
                            ),
                            color: _profileImageUrl.isEmpty
                                ? const Color(0xFF003B73).withOpacity(0.1)
                                : null,
                          ),
                          child: _profileImageUrl.isNotEmpty
                              ? Center(
                                  child: ClipOval(
                                    child: SizedBox(
                                      width: 36,
                                      height: 36,
                                      child: CachedNetworkImage(
                                        imageUrl: _profileImageUrl,
                                        fit: BoxFit.cover,
                                        placeholder: (context, url) =>
                                            Shimmer.fromColors(
                                          baseColor: Colors.grey[300]!,
                                          highlightColor: Colors.grey[100]!,
                                          child: Container(color: Colors.white),
                                        ),
                                        errorWidget: (context, url, error) {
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
                                    color: Colors.white.withOpacity(0.9),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      _userAddress,
                                      style: GoogleFonts.poppins(
                                        color: Colors.white.withValues(
                                          alpha: 0.9,
                                        ),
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
                    Get.to(() => const ChatScreen());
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
            style: GoogleFonts.poppins(color: Colors.grey[600], fontSize: 14),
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
        splashColor: Colors.white.withOpacity(0.3),
        highlightColor: Colors.white.withOpacity(0.1),
        child: Container(
          decoration: BoxDecoration(
            color: _parseColor(color),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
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
                      color: Colors.black.withOpacity(0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: iconUrl.isNotEmpty
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: CachedNetworkImage(
                          imageUrl: iconUrl,
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Shimmer.fromColors(
                            baseColor: Colors.white.withAlpha(50),
                            highlightColor: Colors.white.withAlpha(20),
                            child: Container(
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.rectangle,
                              ),
                            ),
                          ),
                          errorWidget: (context, url, error) {
                            return Icon(
                              UniconsLine.wrench,
                              color: Colors.white,
                              size: 32,
                            );
                          },
                        ),
                      )
                    : Icon(UniconsLine.wrench, color: Colors.white, size: 32),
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
      ),
    );
  }

  // Helper method to parse hex color string to Color
  Color _parseColor(String colorString) {
    try {
      // Remove # if present
      String hexColor =
          colorString.startsWith('#') ? colorString : '#$colorString';
      // Parse hex color
      return Color(
        int.parse(hexColor.replaceAll('#', ''), radix: 16) + 0xFF000000,
      );
    } catch (e) {
      // Return default blue color if parsing fails
      return const Color(0xFF3B82F6);
    }
  }

  // Navigate to category services
  void _navigateToCategoryServices(String category) {
    Get.to(
      () => AllServicesScreen(selectedCategory: category),
      transition: Transition.downToUp,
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
    Get.to(() => const AllServicesScreen());
  }

  void _navigateToAllWorkers(BuildContext context) {
    Get.to(() => const AllWorkersScreen());
  }

  Widget _buildSectionHeader(
    String title, {
    required VoidCallback onViewAll,
    IconData? icon,
  }) {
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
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

  /// Build section header for nearest workers with refresh button
  Widget _buildNearestWorkersSectionHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Icon(
                  UniconsLine.map_marker,
                  size: 20,
                  color: Color(0xFF003B73),
                ),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Nearest Skilled Workers',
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
            tag: 'view-all-button-nearest-workers',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _navigateToAllWorkers(context),
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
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
              'active': true,
            },
            {
              'name': 'Cleaning',
              'icon': '',
              'color': '#3b82f6',
              'active': true,
            },
            {
              'name': 'Home Improvement',
              'icon': '',
              'color': '#f59e0b',
              'active': true,
            },
            {
              'name': 'Handyman Services',
              'icon': '',
              'color': '#8b5cf6',
              'active': true,
            },
            {
              'name': 'Painting Services',
              'icon': '',
              'color': '#ef4444',
              'active': true,
            },
            {
              'name': 'Other Services',
              'icon': '',
              'color': '#6b7280',
              'active': true,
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
          .listen(
        (snapshot) {
          if (mounted) {
            _handleCategoriesSnapshot(snapshot);
          }
        },
        onError: (error) {
          debugPrint('Error in categories listener: $error');
          // Fallback to one-time fetch on error
          _fetchCategoriesOnce();
        },
      );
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
            'active': true,
          },
          {'name': 'Cleaning', 'icon': '', 'color': '#3b82f6', 'active': true},
          {
            'name': 'Home Improvement',
            'icon': '',
            'color': '#f59e0b',
            'active': true,
          },
          {
            'name': 'Handyman Services',
            'icon': '',
            'color': '#8b5cf6',
            'active': true,
          },
          {
            'name': 'Painting Services',
            'icon': '',
            'color': '#ef4444',
            'active': true,
          },
          {
            'name': 'Other Services',
            'icon': '',
            'color': '#6b7280',
            'active': true,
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
              'iconBgColor': '#10b981',
            },
            {
              'name': 'Electric',
              'iconPath': 'assets/icons/electrical.png',
              'isNetworkImage': false,
              'category': 'Maintenance',
              'iconBgColor': '#3b82f6',
            },
            {
              'name': 'Cleaning',
              'iconPath': 'assets/icons/cleaning.png',
              'isNetworkImage': false,
              'category': 'Cleaning',
              'iconBgColor': '#f59e0b',
            },
            {
              'name': 'Painting',
              'iconPath': 'assets/icons/painting.png',
              'isNetworkImage': false,
              'category': 'Home Improvement',
              'iconBgColor': '#ef4444',
            },
            {
              'name': 'Carpentry',
              'iconPath': 'assets/icons/carpentry.png',
              'isNetworkImage': false,
              'category': 'Handyman Services',
              'iconBgColor': '#8b5cf6',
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
          .listen(
        (snapshot) {
          if (mounted) {
            _handleServicesSnapshot(snapshot);
          }
        },
        onError: (error) {
          debugPrint('Error in services listener: $error');
          // Fallback to one-time fetch on error
          _fetchServicesOnce();
        },
      );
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
            'laundry.png',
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
            'iconBgColor': '#10b981',
          },
          {
            'name': 'Electric',
            'iconPath': 'assets/icons/electrical.png',
            'isNetworkImage': false,
            'category': 'Maintenance',
            'iconBgColor': '#3b82f6',
          },
          {
            'name': 'Cleaning',
            'iconPath': 'assets/icons/cleaning.png',
            'isNetworkImage': false,
            'category': 'Cleaning',
            'iconBgColor': '#f59e0b',
          },
          {
            'name': 'Painting',
            'iconPath': 'assets/icons/painting.png',
            'isNetworkImage': false,
            'category': 'Home Improvement',
            'iconBgColor': '#ef4444',
          },
          {
            'name': 'Carpentry',
            'iconPath': 'assets/icons/carpentry.png',
            'isNetworkImage': false,
            'category': 'Handyman Services',
            'iconBgColor': '#8b5cf6',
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

  Widget _buildServiceCard(
    String title,
    String iconPath, {
    bool isNetworkImage = false,
    String? id,
    String? iconBgColor,
  }) {
    return GestureDetector(
      onTap: () {
        Get.toNamed(
          AppRoutes.serviceDetails,
          arguments: {
            'serviceName': title,
            'iconPath': iconPath,
            'isNetworkImage': isNetworkImage,
            'serviceId': id,
          },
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
                    color: Colors.black.withOpacity(0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                    spreadRadius: 1,
                  ),
                ],
              ),
              child: isNetworkImage
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CachedNetworkImage(
                        imageUrl: iconPath,
                        width: 32,
                        height: 32,
                        fit: BoxFit.cover,
                        placeholder: (context, url) => Shimmer.fromColors(
                          baseColor: Colors.grey[300]!,
                          highlightColor: Colors.grey[100]!,
                          child: Container(color: Colors.white),
                        ),
                        errorWidget: (context, url, error) {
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

  Widget _buildWorkersList() {
    return AnimationLimiter(
      child: SizedBox(
        height: 350,
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          itemCount: _workers.length,
          itemBuilder: (context, index) {
            final worker = _workers[index];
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
                          color: Colors.black.withOpacity(0.1),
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
                                color: const Color(0xFF003B73)
                                    .withOpacity(0.1),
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
                                        color: Colors.black.withValues(
                                          alpha: 0.1,
                                        ),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: worker['profileImage'].isNotEmpty
                                      ? ClipOval(
                                          child: CachedNetworkImage(
                                            imageUrl: worker['profileImage'],
                                            fit: BoxFit.cover,
                                            placeholder: (context, url) =>
                                                Shimmer.fromColors(
                                              baseColor: Colors.grey[300]!,
                                              highlightColor: Colors.grey[100]!,
                                              child: Container(
                                                color: Colors.white,
                                              ),
                                            ),
                                            errorWidget: (context, url, error) {
                                              return Center(
                                                child: Icon(
                                                  UniconsLine.user,
                                                  color: const Color(
                                                    0xFF003B73,
                                                  ),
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
                            // Status indicator
                            Positioned(
                              bottom: 12,
                              right: 60,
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
                            // Favorite button
                            Positioned(
                              top: 8,
                              right: 8,
                              child: FavoriteButton(
                                workerId: worker['id'],
                                workerData: worker,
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
                                      worker['name'],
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
                                    if (worker['distanceKm'] != null)
                                      Row(
                                        children: [
                                          const Icon(
                                            Icons.near_me,
                                            color: Color(0xFF003B73),
                                            size: 14,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${(worker['distanceKm'] as double).toStringAsFixed(1)} km away',
                                            style: GoogleFonts.poppins(
                                              fontSize: 11,
                                              color: Colors.grey[700],
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    if (worker['distanceKm'] != null)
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
                                            worker['location']?['address'] ??
                                                worker['personalInfo']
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
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF003B73)
                                                  .withOpacity(0.1),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons.star,
                                                  color: Color(0xFFFFD700),
                                                  size: 14,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  worker['rating']
                                                      .toStringAsFixed(1),
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        const Color(0xFF1A1A1A),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF003B73)
                                                  .withOpacity(0.1),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons
                                                      .workspace_premium_rounded,
                                                  size: 14,
                                                  color: Color(0xFF003B73),
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  worker['experience']
                                                          ?.toString() ??
                                                      'Beginner',
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        const Color(0xFF1A1A1A),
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
                                                  .withOpacity(0.1),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              '₱${worker['price'] ?? '0'} ${worker['priceType'] ?? 'Per Hour'}',
                                              style: GoogleFonts.poppins(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: const Color(0xFF1A1A1A),
                                              ),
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
                                        // Fetch the complete worker data from Firestore
                                        final workerDoc =
                                            await FirebaseFirestore.instance
                                                .collection('skilled_workers')
                                                .doc(worker['id'])
                                                .get();

                                        if (workerDoc.exists &&
                                            currentContext.mounted) {
                                          final completeWorkerData =
                                              workerDoc.data()!;

                                          // Create a properly structured worker object
                                          final workerDetails = {
                                            'uid': worker['id'],
                                            'name': worker['name'],
                                            'serviceType':
                                                worker['serviceType'],
                                            'profileImage':
                                                worker['profileImage'],
                                            'rating': worker['rating'],
                                            'serviceInfo': completeWorkerData[
                                                    'serviceInfo'] ??
                                                {},
                                            'skills': List<String>.from(
                                              completeWorkerData['skills'] ??
                                                  [],
                                            ),
                                            'experience': completeWorkerData[
                                                        'serviceInfo']
                                                    ?['experience'] ??
                                                'Beginner',
                                            'priceRate':
                                                completeWorkerData['priceRate'],
                                            'location': completeWorkerData[
                                                    'location'] ??
                                                {},
                                            'personalInfo': completeWorkerData[
                                                    'personalInfo'] ??
                                                {},
                                            'businessInfo': completeWorkerData[
                                                    'businessInfo'] ??
                                                {},
                                            'orders':
                                                completeWorkerData['orders'] ??
                                                    0,
                                            'gallery':
                                                completeWorkerData['gallery'] ??
                                                    [],
                                            'isVerified':
                                                completeWorkerData['status'] ==
                                                    'verified',
                                          };

                                          Get.to(() => WorkerDetailsScreen(
                                                worker: workerDetails,
                                              ));
                                        }
                                      } catch (e) {
                                        Fluttertoast.showToast(
                                          msg: 'Error loading worker details',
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
                                        vertical: 10,
                                      ),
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

  Widget _buildNearestWorkersList() {
    if (_nearestLoading) {
      return _buildWorkersShimmer();
    }

    if (_nearestWorkers.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(
          'No nearby workers found',
          style: GoogleFonts.poppins(color: Colors.grey[600], fontSize: 13),
        ),
      );
    }

    return AnimationLimiter(
      child: SizedBox(
        height: 350,
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          itemCount: _nearestWorkers.length,
          itemBuilder: (context, index) {
            final worker = _nearestWorkers[index];
            final distanceKm = (worker['distanceKm'] as double);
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
                          color: Colors.black.withOpacity(0.1),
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
                                color: const Color(0xFF003B73)
                                    .withOpacity(0.1),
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
                                        color: Colors.black.withValues(
                                          alpha: 0.1,
                                        ),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: worker['profileImage']
                                          .toString()
                                          .isNotEmpty
                                      ? ClipOval(
                                          child: CachedNetworkImage(
                                            imageUrl: worker['profileImage'],
                                            fit: BoxFit.cover,
                                            placeholder: (context, url) =>
                                                Shimmer.fromColors(
                                              baseColor: Colors.grey[300]!,
                                              highlightColor: Colors.grey[100]!,
                                              child: Container(
                                                color: Colors.white,
                                              ),
                                            ),
                                            errorWidget: (context, url, error) {
                                              return Center(
                                                child: Icon(
                                                  UniconsLine.user,
                                                  color: const Color(
                                                    0xFF003B73,
                                                  ),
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
                            // Status indicator
                            Positioned(
                              bottom: 12,
                              right: 60,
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
                            // Favorite button
                            Positioned(
                              top: 8,
                              right: 8,
                              child: FavoriteButton(
                                workerId: worker['id'],
                                workerData: worker,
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
                                      worker['name'],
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
                                            worker['location']?['address'] ??
                                                worker['personalInfo']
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
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF003B73)
                                                  .withOpacity(0.1),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons.star,
                                                  color: Color(0xFFFFD700),
                                                  size: 14,
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  (worker['rating'] as double)
                                                      .toStringAsFixed(1),
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        const Color(0xFF1A1A1A),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF003B73)
                                                  .withOpacity(0.1),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons
                                                      .workspace_premium_rounded,
                                                  size: 14,
                                                  color: Color(0xFF003B73),
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  worker['experience']
                                                          ?.toString() ??
                                                      'Beginner',
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        const Color(0xFF1A1A1A),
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
                                                  .withOpacity(0.1),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              '₱${worker['price'] ?? '0'} ${worker['priceType'] ?? 'Per Hour'}',
                                              style: GoogleFonts.poppins(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: const Color(0xFF1A1A1A),
                                              ),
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
                                        final workerDoc =
                                            await FirebaseFirestore.instance
                                                .collection('skilled_workers')
                                                .doc(worker['id'])
                                                .get();

                                        if (workerDoc.exists &&
                                            currentContext.mounted) {
                                          final completeWorkerData =
                                              workerDoc.data()!;
                                          final workerDetails = {
                                            'uid': worker['id'],
                                            'name': worker['name'],
                                            'serviceType':
                                                worker['serviceType'],
                                            'profileImage':
                                                worker['profileImage'],
                                            'rating': worker['rating'],
                                            'serviceInfo': completeWorkerData[
                                                    'serviceInfo'] ??
                                                {},
                                            'skills': List<String>.from(
                                              completeWorkerData['skills'] ??
                                                  [],
                                            ),
                                            'experience': completeWorkerData[
                                                        'serviceInfo']
                                                    ?['experience'] ??
                                                'Beginner',
                                            'priceRate':
                                                completeWorkerData['priceRate'],
                                            'location': completeWorkerData[
                                                    'location'] ??
                                                {},
                                            'personalInfo': completeWorkerData[
                                                    'personalInfo'] ??
                                                {},
                                            'businessInfo': completeWorkerData[
                                                    'businessInfo'] ??
                                                {},
                                            'orders':
                                                completeWorkerData['orders'] ??
                                                    0,
                                            'gallery':
                                                completeWorkerData['gallery'] ??
                                                    [],
                                            'isVerified':
                                                completeWorkerData['status'] ==
                                                    'verified',
                                          };

                                          Get.to(() => WorkerDetailsScreen(
                                                worker: workerDetails,
                                              ));
                                        }
                                      } catch (e) {
                                        Fluttertoast.showToast(
                                          msg: 'Error loading worker details',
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
                                        vertical: 10,
                                      ),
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
                        color: Colors.black.withOpacity(0.2),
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
                            ? CachedNetworkImage(
                                imageUrl: banner['image'],
                                height: 200,
                                width: double.infinity,
                                fit: BoxFit.cover,
                                placeholder: (context, url) =>
                                    Shimmer.fromColors(
                                  baseColor: Colors.grey[300]!,
                                  highlightColor: Colors.grey[100]!,
                                  child: Container(color: Colors.white),
                                ),
                                errorWidget: (context, url, error) {
                                  debugPrint(
                                    'Error loading banner image: $error',
                                  );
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
                                Colors.black.withOpacity(0.1),
                                Colors.black.withOpacity(0.5),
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
                                      color: Colors.black.withValues(
                                        alpha: 0.3,
                                      ),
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
                                      color: Colors.black.withValues(
                                        alpha: 0.3,
                                      ),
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
                                    horizontal: 12,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.3),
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

  // Shimmer for workers section
  Widget _buildWorkersShimmer() {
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

  String _extractPrice(Map<String, dynamic> data) {
    // Check servicePricing first
    final sp = data['servicePricing'];
    if (sp is Map && sp.isNotEmpty) {
      final List<double> prices = [];
      sp.forEach((key, value) {
        if (value is Map) {
          final br = value['baseRate'];
          if (br is num) prices.add(br.toDouble());
          else if (br is String) {
            final p = double.tryParse(br);
            if (p != null) prices.add(p);
          }
        }
      });
      if (prices.isNotEmpty) {
        prices.sort();
        if ((prices.first - prices.last).abs() < 0.1) {
          return prices.first.toStringAsFixed(0);
        } else {
          return "${prices.first.toStringAsFixed(0)}-${prices.last.toStringAsFixed(0)}";
        }
      }
    }
    // Fallback to root priceRate
    final pr = data['priceRate'];
    if (pr is Map) {
      final br = pr['baseRate'];
      if (br is num) return br.toStringAsFixed(0);
      else if (br is String) return br;
    }
    return '0';
  }
}
