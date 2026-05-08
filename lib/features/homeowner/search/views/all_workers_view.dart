import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:serbisu/features/homeowner/favorites/widget/favorite_button.dart';
import 'package:shimmer/shimmer.dart';
import 'package:unicons/unicons.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:serbisu/core/utils/distance_utils.dart';
import 'package:serbisu/features/homeowner/search/views/search_filter_view.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:get/get.dart';
import 'package:serbisu/core/utils/match_score_utils.dart';
import 'worker_details_view.dart';

class AllWorkersScreen extends StatefulWidget {
  const AllWorkersScreen({super.key});

  @override
  State<AllWorkersScreen> createState() => _AllWorkersScreenState();
}

class _AllWorkersScreenState extends State<AllWorkersScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  bool _isLoading = true;
  List<Map<String, dynamic>> _workers = [];

  /// Result of applying the 4 filters (Nearby, Availability, Ratings, Experience).
  List<Map<String, dynamic>> _workersFilteredByFilters = [];
  List<Map<String, dynamic>> _filteredWorkers = [];
  String _errorMessage = '';
  String _currentFilter = 'All';
  List<String> _filterOptions = ['All']; // Will be populated dynamically
  /// Last applied filter state; passed back when reopening the filter screen.
  SearchFilterState? _lastFilterState;

  final TextEditingController _searchController = TextEditingController();

  /// Get homeowner's current location from GPS or stored profile data
  Future<Map<String, double>?> _getHomeownerLocation() async {
    try {
      final currentPos = await _getCurrentPosition();
      if (currentPos != null) {
        return {
          'lat': currentPos.latitude,
          'lng': currentPos.longitude,
        };
      }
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
    _loadAllWorkers();

    _searchController.addListener(_filterWorkers);
  }

  /// Workers that match current search text and service type chip. Used as input
  /// to the filter dropdown so applied filters (e.g. Nearest) only narrow this list.
  List<Map<String, dynamic>> _getWorkersForFilterInput() {
    final source = _workersFilteredByFilters.isNotEmpty
        ? _workersFilteredByFilters
        : _workers;
    if (_currentFilter == 'All' && _searchController.text.isEmpty) {
      return List.from(source);
    }
    return source.where((worker) {
      final matchesFilter =
          _currentFilter == 'All' || worker['serviceType'] == _currentFilter;
      final matchesSearch = _searchController.text.isEmpty ||
          (worker['name'] ?? '')
              .toString()
              .toLowerCase()
              .contains(_searchController.text.toLowerCase()) ||
          (worker['serviceType'] ?? '')
              .toString()
              .toLowerCase()
              .contains(_searchController.text.toLowerCase());
      return matchesFilter && matchesSearch;
    }).toList();
  }

  void _filterWorkers() {
    if (mounted) {
      setState(() {
        final source = _workersFilteredByFilters.isNotEmpty
            ? _workersFilteredByFilters
            : _workers;
        if (_currentFilter == 'All' && _searchController.text.isEmpty) {
          _filteredWorkers = List.from(source);
        } else {
          _filteredWorkers = source.where((worker) {
            bool matchesFilter = _currentFilter == 'All' ||
                worker['serviceType'] == _currentFilter;

            bool matchesSearch = _searchController.text.isEmpty ||
                worker['name']
                    .toLowerCase()
                    .contains(_searchController.text.toLowerCase()) ||
                worker['serviceType']
                    .toLowerCase()
                    .contains(_searchController.text.toLowerCase());

            return matchesFilter && matchesSearch;
          }).toList();
        }
      });
    }
  }

  Future<void> _loadAllWorkers() async {
    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      // Get homeowner's current location for distance calculation
      final homeownerLocation = await _getHomeownerLocation();

      // Fetch only verified workers, ordered by name for alphabetical sorting
      final snapshot = await FirebaseFirestore.instance
          .collection('skilled_workers')
          .where('status', isEqualTo: 'verified')
          .orderBy('personalInfo.fullName')
          .get();

      if (mounted) {
        final List<Map<String, dynamic>> workers = [];

        for (final doc in snapshot.docs) {
          final data = doc.data();

          // Include all workers; availability filter is applied in filter screen
          // Calculate distance if homeowner location is available
          double? distanceKm;
          if (homeownerLocation != null) {
            final workerCoords = DistanceUtils.extractWorkerCoordinates(data);
            if (workerCoords != null) {
              distanceKm = DistanceUtils.distanceInKm(
                  homeownerLocation['lat']!,
                  homeownerLocation['lng']!,
                  workerCoords['lat']!,
                  workerCoords['lng']!);
            }
          }

          workers.add({
            'id': doc.id,
            'name': data['personalInfo']?['fullName'] ?? 'Unknown',
            'serviceType': data['serviceInfo']?['serviceType'] ?? 'Unknown',
            'profileImage': data['profileImage'] ?? '',
            'rating': data['rating'] ?? 4.0,
            'experience': data['serviceInfo']?['experience'] ?? 'Beginner',
            'businessName': data['businessInfo']?['businessName'] ?? '',
            'isVerified': true,
            'isAvailable': data['isAvailable'] ?? true,
            'address': data['personalInfo']?['address'] ??
                data['location']?['address'] ??
                '',
            'distanceKm': distanceKm,
            'price': _extractPrice(data),
            'priceType': data['priceRate']?['rateType'] ?? 'Per Hour',
            'workStatus': data['workStatus'] ?? 'Available',
          });
        }

        // Extract unique service types from workers
        final Set<String> serviceTypes = {'All'};
        for (final worker in workers) {
          final serviceType = worker['serviceType'] as String;
          if (serviceType.isNotEmpty && serviceType != 'Unknown') {
            serviceTypes.add(serviceType);
          }
        }

        // Also load service types from services collection as fallback
        await _loadServiceTypesFromServices(serviceTypes);

        // Compute match score and sort
        for (final w in workers) {
          MatchScoreUtils.computeMatchScore(w);
        }

        // Sort by match score (highest first)
        workers.sort((a, b) {
          final aScore = (a['matchScore'] as num?)?.toDouble() ?? 0.0;
          final bScore = (b['matchScore'] as num?)?.toDouble() ?? 0.0;
          return bScore.compareTo(aScore);
        });

        setState(() {
          _workers = workers;
          _workersFilteredByFilters = List.from(_workers);
          _filteredWorkers = List.from(_workers);
          // Ensure "All" is always first, then sort the rest
          final sortedServiceTypes = serviceTypes.toList()..sort();
          _filterOptions = ['All'] +
              sortedServiceTypes.where((type) => type != 'All').toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error loading workers: $e');
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load workers. Please try again.';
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
      // Continue without failing - we already have service types from workers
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
        backgroundColor: const Color(0xFF003B73),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Skilled Workers',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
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
                      : _filteredWorkers.isEmpty
                          ? _buildEmptyState()
                          : _buildWorkersList(),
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
          hintText: 'Search Skilled Workers',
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
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8.0),
            child: ActionChip(
              avatar: const Icon(Icons.tune_rounded,
                  size: 18, color: Color(0xFF003B73)),
              label: Text(
                'Filter',
                style: GoogleFonts.poppins(
                    fontSize: 12, fontWeight: FontWeight.w500),
              ),
              onPressed: () {
                // Pass only workers that match current search and chip so filters
                // (e.g. Nearest) still respect "Deep Cleaning" etc.
                final workersToFilter = _getWorkersForFilterInput();
                if (workersToFilter.isEmpty) return;
                showSearchFilterDropdown(
                  context,
                  workers: workersToFilter,
                  initialFilterState: _lastFilterState,
                  onApplyFilters: (filtered, state) {
                    if (mounted) {
                      setState(() {
                        _lastFilterState = state;
                        _workersFilteredByFilters = filtered;
                        _filterWorkers();
                      });
                    }
                  },
                );
              },
              backgroundColor: const Color(0xFF003B73).withOpacity(0.1),
              side: BorderSide(
                  color: const Color(0xFF003B73).withOpacity(0.3)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
          ),
          ...List.generate(_filterOptions.length, (index) {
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
                      _filterWorkers();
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
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            );
          }),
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
            onPressed: _loadAllWorkers,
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
            'No Skilled Workers Found',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _currentFilter == 'All' && _searchController.text.isEmpty
                ? 'Skilled Workers will be available soon'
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

  Widget _buildWorkersList() {
    return RefreshIndicator(
      onRefresh: _loadAllWorkers,
      child: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.63,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        itemCount: _filteredWorkers.length,
        itemBuilder: (context, index) {
          final worker = _filteredWorkers[index];
          return Container(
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
            child: InkWell(
              onTap: () => _viewWorkerDetails(worker),
              borderRadius: BorderRadius.circular(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    children: [
                      Container(
                        height: 90,
                        decoration: BoxDecoration(
                          color: const Color(0xFF003B73).withOpacity(0.1),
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
                                  color: Colors.black.withOpacity(0.1),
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
                                        child: Container(color: Colors.white),
                                      ),
                                      errorWidget: (context, url, error) =>
                                          Center(
                                        child: Icon(
                                          UniconsLine.user,
                                          color: const Color(0xFF003B73),
                                          size: 28,
                                        ),
                                      ),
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
                        bottom: 8,
                        right: 8,
                        child: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: (worker['workStatus'] == 'Busy')
                                ? Colors.red
                                : Colors.green,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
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
                              // Distance (km) - always show; use "— km" when unknown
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
                                      worker['address'],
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
                                      borderRadius: BorderRadius.circular(4),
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
                                          worker['rating'].toStringAsFixed(1),
                                          style: GoogleFonts.poppins(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFF1A1A1A),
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
                                      borderRadius: BorderRadius.circular(4),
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
                                          .withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(4),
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
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () => _viewWorkerDetails(worker),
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

  Future<void> _viewWorkerDetails(Map<String, dynamic> worker) async {
    try {
      // Fetch the complete worker data
      final workerDoc = await FirebaseFirestore.instance
          .collection('skilled_workers')
          .doc(worker['id'])
          .get();

      if (workerDoc.exists && mounted) {
        final completeWorkerData = workerDoc.data()!;

        Get.to(
          () => WorkerDetailsScreen(
            worker: {
              'uid': worker['id'],
              'name': worker['name'],
              'serviceType': worker['serviceType'],
              'profileImage': worker['profileImage'],
              'rating': worker['rating'],
              'serviceInfo': completeWorkerData['serviceInfo'] ?? {},
              'skills': List<String>.from(completeWorkerData['skills'] ?? []),
              'experience': worker['experience'],
              'priceRate': completeWorkerData['priceRate'],
              'location': completeWorkerData['location'] ?? {},
              'businessInfo': completeWorkerData['businessInfo'] ?? {},
              'personalInfo': completeWorkerData['personalInfo'] ?? {},
              'orders': completeWorkerData['orders'] ?? 0,
              'gallery': completeWorkerData['gallery'] ?? [],
            },
          ),
        );
      }
    } catch (e) {
      debugPrint('Error loading worker details: $e');
      Fluttertoast.showToast(
        msg: 'Error loading worker details',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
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
