import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:unicons/unicons.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:shimmer/shimmer.dart';
import 'package:flutter/services.dart';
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
import 'provider_details_screen.dart';
import 'service_details_screen.dart';
import 'search_results_screen.dart';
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
    return Scaffold(
      backgroundColor: Colors.white,
      extendBody: true, // This ensures the body extends behind the bottom navigation bar
      body: PageView.builder(
        controller: _pageController,
        itemCount: _screens.length,
        onPageChanged: (index) {
          setState(() {
            _selectedIndex = index;
          });
        },
        physics: const CustomPageViewScrollPhysics(),
        itemBuilder: (context, index) {
          return AnimatedBuilder(
            animation: _pageController,
            builder: (context, child) {
              double value = 1.0;
              if (_pageController.position.haveDimensions) {
                value = _pageController.page! - index;
                value = (1 - (value.abs() * 0.5)).clamp(0.0, 1.0);
              }
              return Transform.scale(
                scale: Curves.easeOut.transform(value),
                child: Transform(
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.001)
                    ..rotateY(value - 1),
                  alignment:
                      value >= 0 ? Alignment.centerRight : Alignment.centerLeft,
                  child: Opacity(
                    opacity: value,
                    child: child,
                  ),
                ),
              );
            },
            child: _screens[index],
          );
        },
      ),
      bottomNavigationBar: AnimatedBottomNav(
        selectedIndex: _selectedIndex,
        onItemSelected: (index) {
          setState(() {
            _selectedIndex = index;
            _pageController.animateToPage(
              index,
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeOutCubic,
            );
          });
        },
      ),
    );
  }
}

// Add this custom scroll physics for smoother swipes
class CustomPageViewScrollPhysics extends ScrollPhysics {
  const CustomPageViewScrollPhysics({super.parent});

  @override
  CustomPageViewScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return CustomPageViewScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  SpringDescription get spring => const SpringDescription(
        mass: 80,
        stiffness: 100,
        damping: 1,
      );
}

// Add a custom scroll physics class that adapts to content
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
  
  // Add TextEditingController for search bar
  final TextEditingController _searchController = TextEditingController();

  // Add a state variable to track if search has text
  bool _hasSearchText = false;

  // Add variables for search suggestions
  bool _showSuggestions = false;
  List<String> _searchSuggestions = [];
  final List<String> _allServices = [
    // Services
    'Plumber', 'Electric', 'Cleaning', 'Painting', 'Carpentry',
    'Home Flooring', 'Gutter', 'Laundry', 'Drilling', 'Lawn',
    'Weed control', 'Furniture', 'Door', 'Shelving', 'Air Condition',
    'Sliding repair', 'Interior', 'Exterior', 'Wall', 'Dish wash',
    'Loading', 'Cutting',
    // Skills
    'Sink Installation', 'Toilet Repair', 'Pipe Fitting', 'Drain Cleaning',
    'Water Heater', 'Shower Installation', 'Faucet Repair', 'Leak Detection',
    'Wiring', 'Circuit Installation', 'Light Fixtures', 'Outlet Repair',
    'Panel Upgrade', 'Ceiling Fan', 'Safety Inspection', 'Surge Protection',
    'AC Installation', 'AC Repair', 'AC Maintenance', 'Duct Cleaning',
    'Filter Replacement', 'Refrigerant Charging', 'Thermostat Installation',
    'Wall Painting', 'Ceiling Painting', 'Cabinet Making', 'Door Installation',
    'Furniture Repair', 'Flooring', 'Trim Work', 'Deck Building'
  ];

  // Add user data variables
  String _userName = '';
  String _userAddress = '';
  String _profileImageUrl = '';
  
  // Initialize cache service
  final CacheService _cacheService = CacheService();

  @override
  void initState() {
    super.initState();
    // Add listener to search controller to update _hasSearchText and filter suggestions
    _searchController.addListener(() {
      final query = _searchController.text.toLowerCase();
      setState(() {
        _hasSearchText = query.isNotEmpty;
        _showSuggestions = query.isNotEmpty;
        if (query.isNotEmpty) {
          _searchSuggestions = _allServices
              .where((service) => service.toLowerCase().contains(query))
              .toList();
        } else {
          _searchSuggestions = [];
        }
      });
    });
    
    // Load data with caching
    _loadDataWithCache();
  }

  Future<void> _loadDataWithCache() async {
    try {
      // Show shimmer loading initially
      setState(() {
        _isLoading = true;
      });
      
      // Try to load cached data first (in parallel)
      await Future.wait([
        _loadCachedUserData(),
        _loadCachedBanners(),
        _loadCachedProviders(),
      ]);
      
      // If we have all cached data, we can stop showing shimmer
      if (_providers.isNotEmpty && _bannerImages.isNotEmpty && _userName.isNotEmpty) {
        setState(() {
          _isLoading = false;
        });
      }
      
      // Then load fresh data from Firestore (in parallel)
      await Future.wait([
        _loadUserData(),
        _loadBannerImages(),
        _loadProviders(),
      ]);
      
      // Update UI with fresh data
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading data with cache: $e');
      
      // Fallback to direct loading if caching fails
      _loadData();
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

  Future<void> _loadBannerImages() async {
    try {
      // Fetch banners from Firestore
      final snapshot = await FirebaseFirestore.instance
          .collection('banners')
          .where('active', isEqualTo: true)  // Only get active banners
          .get();

      if (snapshot.docs.isNotEmpty && mounted) {
        // Convert to list of banner objects with position
        final List<Map<String, dynamic>> loadedBanners = snapshot.docs
            .map((doc) => {
                  'id': doc.id,
                  'image': doc.data()['image'] ?? 'assets/banners/banner1.png',
                  'title': doc.data()['title'] ?? 'Home Services',
                  'description': doc.data()['description'] ?? 'Get professional home services at your doorstep',
                  'link': doc.data()['link'] ?? '',
                  'position': doc.data()['position'] ?? 999, // Default to high number if no position
                })
            .toList();
        
        // Sort banners by position
        loadedBanners.sort((a, b) => (a['position'] as num).compareTo(b['position'] as num));
        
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
      // Fetch only top rated providers for the dashboard
      final snapshot = await FirebaseFirestore.instance
          .collection('service_providers')
          .orderBy('rating', descending: true)  // Order by rating
          .limit(10)  // Only get top 10 providers
          .get();

      if (mounted) {
        final loadedProviders = snapshot.docs
            .map((doc) => {
                  'id': doc.id,
                  'name': doc.data()['personalInfo']?['fullName'] ?? 'Unknown',
                  'serviceType': doc.data()['serviceInfo']?['serviceType'] ?? 'Unknown',
                  'profileImage': doc.data()['profileImage'] ?? '',
                  'rating': doc.data()['rating'] ?? 4.8,
                  'isVerified': doc.data()['status'] == 'verified',
                  'location': doc.data()['location'] ?? {},
                  'personalInfo': doc.data()['personalInfo'] ?? {},
                })
            .toList();
            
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
            final fullName = '${data['firstName'] ?? ''} ${data['lastName'] ?? ''}';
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
      // Reload user data when returning from edit profile
      _loadUserData();
    });
  }

  @override
  void dispose() {
    _bannerController.dispose();
    _searchController.dispose(); // Dispose the controller
    super.dispose();
  }

  // New method to handle search query
  void _handleSearch(String query) {
    if (query.trim().isNotEmpty) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => SearchResultsScreen(
            searchQuery: query,
            providers: _providers,
          ),
        ),
      );
    }
  }

  // Method to select a suggestion
  void _selectSuggestion(String suggestion) {
    _searchController.text = suggestion;
    setState(() {
      _showSuggestions = false;
    });
    _handleSearch(suggestion);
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
        // For any other link format, just show a message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Banner link: $link'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error handling banner tap: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not navigate to this content'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }
  
  // Helper method to navigate to provider details
  Future<void> _navigateToProviderDetails(String providerId) async {
    try {
      final providerDoc = await FirebaseFirestore.instance
          .collection('service_providers')
          .doc(providerId)
          .get();
      
      if (providerDoc.exists && mounted) {
        final completeProviderData = providerDoc.data()!;
        
        // Create a properly structured provider object
        final providerDetails = {
          'uid': providerId,
          'name': completeProviderData['personalInfo']?['fullName'] ?? 'Unknown',
          'serviceType': completeProviderData['serviceInfo']?['serviceType'] ?? 'Unknown',
          'profileImage': completeProviderData['profileImage'] ?? '',
          'rating': completeProviderData['rating'] ?? 4.8,
          'serviceInfo': completeProviderData['serviceInfo'] ?? {},
          'skills': List<String>.from(completeProviderData['skills'] ?? []),
          'experience': completeProviderData['serviceInfo']?['experience'] ?? '0-1 years',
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error loading provider details'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        leadingWidth: 56,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: GestureDetector(
            onTap: _navigateToEditAddress,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFF003B73).withAlpha(20),
                  width: 2,
                ),
                color: _profileImageUrl.isEmpty ? const Color(0xFF003B73).withAlpha(20) : null,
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
                            errorBuilder: (context, error, stackTrace) {
                              return Icon(
                                UniconsLine.user,
                                color: const Color(0xFF003B73),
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
                        color: const Color(0xFF003B73),
                        size: 20,
                      ),
                    ),
            ),
          ),
        ),
        title: GestureDetector(
          onTap: _navigateToEditAddress,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
          children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _userName.isNotEmpty ? _userName : 'Hi there',
                      style: GoogleFonts.poppins(
                        color: Colors.black,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Icon(
                    UniconsLine.map_marker, 
                    size: 14,
                    color: Colors.grey[600],
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      _userAddress,
                      style: GoogleFonts.poppins(
                        color: Colors.grey[600],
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
        actions: [
            IconButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const ChatScreen()),
                );
              },
            icon: const Icon(
              UniconsLine.comment_dots,
                color: Color(0xFF003B73),
                size: 24,
              ),
            ),
          ],
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            physics: const ContentAwareScrollPhysics(
              parent: BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Search Bar - updated to be functional
                Container(
                  padding: const EdgeInsets.all(16),
                  color: Colors.white,
                  child: Column(
                    children: [
                      TextField(
                        controller: _searchController,
                        decoration: InputDecoration(
                          hintText: 'Search services or providers...',
                          hintStyle: GoogleFonts.poppins(color: Colors.grey),
                          prefixIcon: Icon(UniconsLine.search, color: Colors.grey),
                          suffixIcon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Show clear button only when there's text
                              if (_hasSearchText)
                                IconButton(
                                  icon: Icon(Icons.clear, color: Colors.grey),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {
                                      _showSuggestions = false;
                                    });
                                  },
                                ),
                              IconButton(
                                icon: Icon(Icons.search, color: const Color(0xFF003B73)),
                                onPressed: () => _handleSearch(_searchController.text),
                              ),
                            ],
                          ),
                          filled: true,
                          fillColor: Colors.grey[100],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                        ),
                        onSubmitted: _handleSearch,
                        textInputAction: TextInputAction.search,
                      ),
                      // Show suggestions if available
                      if (_showSuggestions && _searchSuggestions.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 10,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _searchSuggestions.length > 5 ? 5 : _searchSuggestions.length,
                            itemBuilder: (context, index) {
                              final suggestion = _searchSuggestions[index];
                              return ListTile(
                                dense: true,
                                visualDensity: VisualDensity.compact,
                                leading: Icon(Icons.search, color: Colors.grey[400], size: 18),
                                title: Text(
                                  suggestion,
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    color: Colors.black87,
                                  ),
                                ),
                                onTap: () => _selectSuggestion(suggestion),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),

                // Banner with shimmer
                _isLoading ? _buildBannerShimmer() : _buildBannerCarousel(),

                // Popular Services
                _buildSectionHeader('Popular Services', 
                  icon: UniconsLine.star,
                  onViewAll: () {
                    _navigateToAllServices(context);
                }),
                
                // Services list with shimmer
                _isLoading ? _buildServicesShimmer() : _buildServicesList(),

                // Top Rated Service Providers
                _buildSectionHeader('Top Rated Service Providers', 
                  icon: UniconsLine.users_alt,
                  onViewAll: () {
                    _navigateToAllProviders(context);
                }),
                
                // Providers list with shimmer
                _isLoading ? _buildProvidersShimmer() : _buildProvidersList(),
                
                // Add extra bottom padding to allow scrolling further down
                // Calculate padding based on screen size and content
                Builder(
                  builder: (context) {
                    // Get screen height
                    final screenHeight = MediaQuery.of(context).size.height;
                    // Calculate bottom padding - minimum 100 pixels or 15% of screen height
                    final bottomPadding = screenHeight * 0.15 > 100 ? screenHeight * 0.15 : 100.0;
                    return SizedBox(height: bottomPadding);
                  },
                ),
              ],
            ),
          ),
          
          // When suggestions are shown, add a full-screen overlay to dismiss suggestions when tapped outside
          if (_showSuggestions && _searchSuggestions.isNotEmpty)
            Positioned.fill(
              top: _searchSuggestions.length > 5 ? 210 : (_searchSuggestions.length * 42 + 125),
              child: GestureDetector(
                onTap: () {
                  setState(() {
                    _showSuggestions = false;
                  });
                  FocusScope.of(context).unfocus(); // Hide keyboard
                },
                child: Container(
                  color: Colors.transparent,
                ),
              ),
            ),
        ],
      ),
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

  Widget _buildSectionHeader(String title, {required VoidCallback onViewAll, IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                if (icon != null) Icon(icon, size: 20, color: Color(0xFF003B73)),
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
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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

  Widget _buildServicesList() {
    return AnimationLimiter(
      child: SizedBox(
        height: 120,
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          children: AnimationConfiguration.toStaggeredList(
            duration: const Duration(milliseconds: 375),
            childAnimationBuilder: (widget) => SlideAnimation(
              horizontalOffset: 50.0,
              child: FadeInAnimation(
                child: widget,
              ),
            ),
            children: [
              _buildServiceCard('Plumber', 'assets/icons/plumbing.png'),
              _buildServiceCard('Electric', 'assets/icons/electrical.png'),
              _buildServiceCard('Cleaning', 'assets/icons/cleaning.png'),
              _buildServiceCard('Painting', 'assets/icons/painting.png'),
              _buildServiceCard('Carpentry', 'assets/icons/carpentry.png'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildServiceCard(String title, String iconPath) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ServiceDetailsScreen(
              serviceName: title,
              iconPath: iconPath,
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
                color: Colors.blue.withAlpha(25),
                shape: BoxShape.circle,
              ),
              child: Image.asset(
                iconPath,
                width: 32,
                height: 32,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProvidersList() {
    return AnimationLimiter(
      child: SizedBox(
        height: 280,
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
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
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
                                color: Colors.grey[100],
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(16),
                                ),
                              ),
                              child: Center(
                                child: Container(
                                  width: 64,
                                  height: 64,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF003B73).withValues(alpha: 0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: provider['profileImage'].isNotEmpty
                                      ? ClipOval(
                                          child: Image.network(
                                            provider['profileImage'],
                                            fit: BoxFit.cover,
                                            errorBuilder: (context, error, stackTrace) {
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
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                          child: Column(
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
                              const SizedBox(height: 2),
                              Text(
                                provider['serviceType'],
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  color: Colors.grey[600],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 6),
                              // Address display
                              Row(
                                children: [
                                  Icon(
                                    UniconsLine.map_marker,
                                    size: 14,
                                    color: Colors.grey[600],
                                  ),
                                  const SizedBox(width: 2),
                                  Expanded(
                                    child: Text(
                                      provider['location']?['address'] ?? provider['personalInfo']?['address'] ?? 'Address not specified',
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
                                    size: 16,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    provider['rating'].toStringAsFixed(1),
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                width: double.infinity,
                                child: TextButton(
                                  onPressed: () async {
                                    // Store context in a local variable
                                    final currentContext = context;
                                    try {
                                      // Fetch the complete provider data from Firestore
                                      final providerDoc = await FirebaseFirestore.instance
                                          .collection('service_providers')
                                          .doc(provider['id'])
                                          .get();

                                      if (providerDoc.exists && currentContext.mounted) {
                                        final completeProviderData = providerDoc.data()!;

                                        // Create a properly structured provider object
                                        final providerDetails = {
                                          'uid': provider['id'],
                                          'name': provider['name'],
                                          'serviceType': provider['serviceType'],
                                          'profileImage': provider['profileImage'],
                                          'rating': provider['rating'],
                                          'serviceInfo': completeProviderData['serviceInfo'] ?? {},
                                          'skills': List<String>.from(completeProviderData['skills'] ?? []),
                                          'experience': completeProviderData['serviceInfo']?['experience'] ?? '0-1 years',
                                          'priceRate': completeProviderData['priceRate'],
                                          'location': completeProviderData['location'] ?? {},
                                          'personalInfo': completeProviderData['personalInfo'] ?? {},
                                          'businessInfo': completeProviderData['businessInfo'] ?? {},
                                          'orders': completeProviderData['orders'] ?? 0,
                                          'gallery': completeProviderData['gallery'] ?? [],
                                          'isVerified': completeProviderData['status'] == 'verified',
                                        };

                                        Navigator.push(
                                          currentContext,
                                          MaterialPageRoute(
                                            builder: (context) => ProviderDetailsScreen(
                                              provider: providerDetails,
                                            ),
                                          ),
                                        );
                                      }
                                    } catch (e) {
                                      if (currentContext.mounted) {
                                        ScaffoldMessenger.of(currentContext).showSnackBar(
                                          const SnackBar(
                                            content: Text('Error loading provider details'),
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                      }
                                    }
                                  },
                                  style: TextButton.styleFrom(
                                    backgroundColor: const Color(0xFF003B73),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    padding: const EdgeInsets.symmetric(vertical: 6),
                                    minimumSize: const Size(0, 32),
                                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: Text(
                                    'Details',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ],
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
                setState(() {
                });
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
                                  debugPrint('Error loading banner image: $error');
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
                                      color: Colors.black.withValues(alpha: 0.3),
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
                                      color: Colors.black.withValues(alpha: 0.3),
                                      offset: const Offset(1, 1),
                                    ),
                                  ],
                                ),
                              ),
                              // Show a subtle indicator if the banner has a link
                              if (banner['link']?.isNotEmpty == true)
                                Container(
                                  margin: const EdgeInsets.only(top: 8),
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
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
