import 'package:flutter/material.dart';

import 'package:google_fonts/google_fonts.dart';
import 'package:serbisu/features/homeowner/booking/views/booking_date_time_view.dart';
import 'package:serbisu/features/homeowner/favorites/widget/favorite_button.dart';
import 'package:unicons/unicons.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shimmer/shimmer.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:cached_network_image/cached_network_image.dart';
import 'dart:async';

class WorkerDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> worker;

  const WorkerDetailsScreen({
    super.key,
    required this.worker,
  });

  @override
  State<WorkerDetailsScreen> createState() => _WorkerDetailsScreenState();
}

class _WorkerDetailsScreenState extends State<WorkerDetailsScreen> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _reviews = [];
  Map<String, dynamic> _workerData = {};
  bool _refreshingWorker = false;
  StreamSubscription<DocumentSnapshot>? _workerSubscription;
  List<Map<String, dynamic>> _workerServices = [];

  @override
  void initState() {
    super.initState();
    // Initialize worker data with the data passed in
    _workerData = Map<String, dynamic>.from(widget.worker);
    _loadReviews();
    // Refresh worker data once to get the latest service type and skills
    _refreshWorkerData();
    // Listen for real-time status updates
    _listenToWorkerStatus();
    // Try loading services from initial data as well
    _loadWorkerServicesFromCurrentData();
  }

  void _listenToWorkerStatus() {
    final workerId = widget.worker['uid'];
    if (workerId == null) return;

    _workerSubscription = FirebaseFirestore.instance
        .collection('skilled_workers')
        .doc(workerId)
        .snapshots()
        .listen((doc) {
      if (doc.exists && mounted) {
        final data = doc.data() as Map<String, dynamic>;
        setState(() {
          _workerData['workStatus'] = data['workStatus'] ?? 'Available';
          _workerData['isAvailable'] = data['isAvailable'] ?? true;
        });
      }
    });
  }

  @override
  void dispose() {
    _workerSubscription?.cancel();
    super.dispose();
  }

  // Refresh worker data to get the latest information
  Future<void> _refreshWorkerData() async {
    if (_refreshingWorker) return;

    setState(() => _refreshingWorker = true);

    try {
      final workerId = widget.worker['uid'];
      if (workerId != null) {
        final doc = await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(workerId)
            .get();
        // Block viewing unverified workers directly via deep links
        final status = (doc.data()?['status'] ?? '').toString().toLowerCase();
        if (status != 'verified') {
          if (mounted) Navigator.pop(context);
          return;
        }

        if (doc.exists && mounted) {
          final freshData = doc.data()!;
          // Update the worker data with the latest information
          setState(() {
            _workerData = Map<String, dynamic>.from(widget.worker);
            // Update specific fields that might have changed
            _workerData['serviceType'] = freshData['serviceType'] ??
                freshData['serviceInfo']?['serviceType'] ??
                _workerData['serviceType'];
            _workerData['skills'] =
                freshData['skills'] ?? _workerData['skills'];
            _workerData['services'] =
                freshData['services'] ?? _workerData['services'];
            // Ensure servicePricing is updated so price range reflects latest
            _workerData['servicePricing'] =
                freshData['servicePricing'] ?? _workerData['servicePricing'];
            // Update gallery data
            _workerData['gallery'] =
                freshData['gallery'] ?? _workerData['gallery'];

            // Update nested serviceInfo if it exists
            if (freshData['serviceInfo'] != null) {
              _workerData['serviceInfo'] = freshData['serviceInfo'];
            }
            // Also refresh priceRate as fallback
            if (freshData['priceRate'] != null) {
              _workerData['priceRate'] = freshData['priceRate'];
            }
            // Update workStatus
            _workerData['workStatus'] = freshData['workStatus'] ?? 'Available';
          });
          debugPrint(
              'Worker data refreshed with latest service type: ${_workerData['serviceType']}');
          debugPrint(
              'Gallery data refreshed: ${_workerData['gallery']?.length ?? 0} items');
          // Reload services based on refreshed data
          await _loadWorkerServicesFromCurrentData();
        }
      }
    } catch (e) {
      debugPrint('Error refreshing worker data: $e');
    } finally {
      if (mounted) {
        setState(() => _refreshingWorker = false);
      }
    }
  }

  // Load gallery data from subcollection as fallback
  Future<void> _loadGalleryFromSubcollection() async {
    try {
      final workerId = widget.worker['uid'];
      if (workerId != null) {
        final snapshot = await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(workerId)
            .collection('gallery')
            .orderBy('timestamp', descending: true)
            .get();

        final List<Map<String, dynamic>> galleryItems = snapshot.docs
            .map((doc) => {
                  'imageUrl': doc.data()['imageUrl'] as String,
                  'caption': doc.data()['caption'] as String? ?? '',
                  'timestamp': doc.data()['timestamp'] as Timestamp?,
                })
            .toList();

        if (mounted && galleryItems.isNotEmpty) {
          setState(() {
            _workerData['gallery'] = galleryItems;
          });
          debugPrint(
              'Gallery loaded from subcollection: ${galleryItems.length} items');
        }
      }
    } catch (e) {
      debugPrint('Error loading gallery from subcollection: $e');
    }
  }

  // Load worker services from current worker data (ids or names)
  Future<void> _loadWorkerServicesFromCurrentData() async {
    try {
      final dynamic servicesField = _workerData['services'];
      final String? primaryType = _workerData['serviceType'] ??
          _workerData['serviceInfo']?['serviceType'];

      // If worker explicitly lists service IDs
      if (servicesField is List && servicesField.isNotEmpty) {
        final List<dynamic> idsOrNames = servicesField;

        // Separate IDs vs names heuristically
        final List<String> ids = [];
        final List<String> names = [];
        for (final item in idsOrNames) {
          final String value = item.toString();
          // Firestore IDs often look like base-28-ish strings; use simple heuristic
          if (value.length >= 16 && !value.contains(' ')) {
            ids.add(value);
          } else {
            names.add(value);
          }
        }

        final List<Map<String, dynamic>> results = [];

        // Fetch by IDs
        for (final id in ids) {
          try {
            final doc = await FirebaseFirestore.instance
                .collection('services')
                .doc(id)
                .get();
            if (doc.exists) {
              final data = doc.data() ?? {};
              results.add({
                'id': doc.id,
                'name': data['name'] ?? '',
                'description': data['description'] ?? '',
                'icon': data['icon'] ?? '',
                'iconBgColor': data['iconBgColor'] ?? '#3b82f6',
                'category': data['category'] ?? '',
              });
            }
          } catch (_) {}
        }

        // Fetch by names
        for (final name in names) {
          try {
            final q = await FirebaseFirestore.instance
                .collection('services')
                .where('name', isEqualTo: name)
                .limit(1)
                .get();
            if (q.docs.isNotEmpty) {
              final doc = q.docs.first;
              final data = doc.data();
              results.add({
                'id': doc.id,
                'name': data['name'] ?? '',
                'description': data['description'] ?? '',
                'icon': data['icon'] ?? '',
                'iconBgColor': data['iconBgColor'] ?? '#3b82f6',
                'category': data['category'] ?? '',
              });
            }
          } catch (_) {}
        }

        if (mounted) {
          setState(() {
            _workerServices = results;
          });
        }
        return;
      }

      // Fallback: use the primary service type to fetch service entry if it exists
      if (primaryType != null && primaryType.toString().trim().isNotEmpty) {
        try {
          final q = await FirebaseFirestore.instance
              .collection('services')
              .where('name', isEqualTo: primaryType)
              .limit(1)
              .get();
          if (q.docs.isNotEmpty) {
            final doc = q.docs.first;
            final data = doc.data();
            if (mounted) {
              setState(() {
                _workerServices = [
                  {
                    'id': doc.id,
                    'name': data['name'] ?? '',
                    'description': data['description'] ?? '',
                    'icon': data['icon'] ?? '',
                    'iconBgColor': data['iconBgColor'] ?? '#3b82f6',
                    'category': data['category'] ?? '',
                  }
                ];
              });
            }
          } else {
            if (mounted) setState(() => _workerServices = []);
          }
        } catch (_) {
          if (mounted) setState(() => _workerServices = []);
        }
      } else {
        if (mounted) setState(() => _workerServices = []);
      }
    } catch (_) {
      if (mounted) setState(() => _workerServices = []);
    }
  }

  Future<void> _loadReviews() async {
    setState(() => _isLoading = true);
    try {
      // Query Firestore for all bookings with this worker that have ratings
      final querySnapshot = await FirebaseFirestore.instance
          .collection('bookings')
          .where('workerId', isEqualTo: widget.worker['uid'])
          .where('rating', isGreaterThan: 0)
          .orderBy('rating', descending: true)
          .limit(10)
          .get();

      debugPrint('Found ${querySnapshot.docs.length} reviews for this worker');

      // Create a cache to avoid repeating fetches for the same homeowner
      Map<String, Map<String, dynamic>> homeownerCache = {};

      final reviews = await Future.wait(querySnapshot.docs.map((doc) async {
        final data = doc.data();
        debugPrint('Booking data: $data');

        // First try to get homeowner name directly from the booking if it exists
        String homeownerName =
            data['customerName'] ?? data['homeownerName'] ?? '';

        // Check multiple possible image fields in the booking data
        String homeownerImage = '';
        // Try all possible image field names
        final possibleImageFields = [
          'customerImage',
          'homeownerImage',
          'customerProfileImage',
          'homeownerProfileImage',
          'customerAvatar',
          'homeownerAvatar',
          'customerPhotoURL',
          'homeownerPhotoURL',
          'customerPhoto',
          'homeownerPhoto',
          'profileImageUrl',
          'profileImageURL',
          'profileImage',
          'photoURL'
        ];

        for (final field in possibleImageFields) {
          if (data.containsKey(field) &&
              data[field] != null &&
              data[field].toString().trim().isNotEmpty) {
            homeownerImage = data[field];
            debugPrint(
                'Found image in booking data field $field: $homeownerImage');
            break;
          }
        }

        // Try different ID fields that might exist
        final homeownerId =
            data['homeownerId'] ?? data['customerId'] ?? data['userId'];

        debugPrint('Initial homeowner name: $homeownerName, ID: $homeownerId');

        // Try to get homeowner info if we have an ID
        if (homeownerId != null) {
          // Check cache first
          if (homeownerCache.containsKey(homeownerId)) {
            final cachedData = homeownerCache[homeownerId]!;
            homeownerName = cachedData['name'] ?? homeownerName;
            homeownerImage = cachedData['image'] ?? homeownerImage;
            debugPrint('Using cached homeowner data: $homeownerName');
          } else {
            // Not in cache, need to fetch
            try {
              // First check homeowners collection (primary source)
              final homeownerDoc = await FirebaseFirestore.instance
                  .collection('homeowners')
                  .doc(homeownerId)
                  .get();

              if (homeownerDoc.exists) {
                final homeownerData = homeownerDoc.data() ?? {};

                // First try to get name from personalInfo
                if (homeownerData.containsKey('personalInfo')) {
                  final personalInfo =
                      homeownerData['personalInfo'] as Map<String, dynamic>?;

                  if (personalInfo != null) {
                    if (personalInfo.containsKey('fullName') &&
                        personalInfo['fullName'] != null) {
                      homeownerName = personalInfo['fullName'];
                      debugPrint('Found name in personalInfo: $homeownerName');
                    } else if (personalInfo.containsKey('firstName')) {
                      // Try to build from first/last name
                      homeownerName = personalInfo['firstName'];
                      if (personalInfo.containsKey('lastName')) {
                        homeownerName += ' ${personalInfo['lastName']}';
                      }
                      debugPrint(
                          'Built name from personalInfo parts: $homeownerName');
                    }
                  }
                }

                // If we still don't have a name, try direct fields
                if (homeownerName.isEmpty) {
                  if (homeownerData.containsKey('fullName') &&
                      homeownerData['fullName'] != null) {
                    homeownerName = homeownerData['fullName'];
                    debugPrint('Using fullName directly: $homeownerName');
                  } else if (homeownerData.containsKey('name') &&
                      homeownerData['name'] != null) {
                    homeownerName = homeownerData['name'];
                    debugPrint('Using name field: $homeownerName');
                  } else if (homeownerData.containsKey('firstName')) {
                    // Try to build from first/last name
                    homeownerName = homeownerData['firstName'];
                    if (homeownerData.containsKey('lastName')) {
                      homeownerName += ' ${homeownerData['lastName']}';
                    }
                    debugPrint('Built name from direct parts: $homeownerName');
                  }
                }

                // Get profile image
                if (homeownerData.containsKey('profileImageUrl') &&
                    homeownerData['profileImageUrl'] != null &&
                    homeownerData['profileImageUrl'].toString().isNotEmpty) {
                  homeownerImage = homeownerData['profileImageUrl'];
                  debugPrint(
                      'Found homeowner profileImageUrl: $homeownerImage');
                } else if (homeownerData.containsKey('profileImage') &&
                    homeownerData['profileImage'] != null &&
                    homeownerData['profileImage'].toString().isNotEmpty) {
                  homeownerImage = homeownerData['profileImage'];
                  debugPrint('Found homeowner profile image: $homeownerImage');
                } else if (homeownerData.containsKey('avatar') &&
                    homeownerData['avatar'] != null) {
                  homeownerImage = homeownerData['avatar'];
                  debugPrint('Found homeowner avatar: $homeownerImage');
                } else if (homeownerData.containsKey('photoURL') &&
                    homeownerData['photoURL'] != null) {
                  homeownerImage = homeownerData['photoURL'];
                  debugPrint('Found homeowner photoURL: $homeownerImage');
                }

                // Add to cache
                homeownerCache[homeownerId] = {
                  'name': homeownerName,
                  'image': homeownerImage,
                };
              } else {
                debugPrint(
                    'Homeowner document not found, trying users collection');

                // Try users collection as fallback
                final userDoc = await FirebaseFirestore.instance
                    .collection('users')
                    .doc(homeownerId)
                    .get();

                if (userDoc.exists) {
                  final userData = userDoc.data() ?? {};

                  // Try to get name
                  if (userData.containsKey('fullName') &&
                      userData['fullName'] != null) {
                    homeownerName = userData['fullName'];
                    debugPrint('Using user fullName: $homeownerName');
                  } else if (userData.containsKey('name') &&
                      userData['name'] != null) {
                    homeownerName = userData['name'];
                    debugPrint('Using user name: $homeownerName');
                  } else if (userData.containsKey('firstName')) {
                    // Try to build from first/last name
                    homeownerName = userData['firstName'];
                    if (userData.containsKey('lastName')) {
                      homeownerName += ' ${userData['lastName']}';
                    }
                    debugPrint('Built name from user parts: $homeownerName');
                  }

                  // Get profile image
                  if (userData.containsKey('profileImageUrl') &&
                      userData['profileImageUrl'] != null &&
                      userData['profileImageUrl'].toString().isNotEmpty) {
                    homeownerImage = userData['profileImageUrl'];
                    debugPrint('Found user profileImageUrl: $homeownerImage');
                  } else if (userData.containsKey('profileImage') &&
                      userData['profileImage'] != null &&
                      userData['profileImage'].toString().isNotEmpty) {
                    homeownerImage = userData['profileImage'];
                    debugPrint('Found user profile image: $homeownerImage');
                  } else if (userData.containsKey('avatar') &&
                      userData['avatar'] != null) {
                    homeownerImage = userData['avatar'];
                    debugPrint('Found user avatar: $homeownerImage');
                  } else if (userData.containsKey('photoURL') &&
                      userData['photoURL'] != null) {
                    homeownerImage = userData['photoURL'];
                    debugPrint('Found user photoURL: $homeownerImage');
                  }

                  // Add to cache
                  homeownerCache[homeownerId] = {
                    'name': homeownerName,
                    'image': homeownerImage,
                  };
                } else {
                  debugPrint('User document also not found');

                  // Add placeholder to cache to avoid repeated lookups
                  homeownerCache[homeownerId] = {
                    'name': '',
                    'image': '',
                  };
                }
              }
            } catch (e) {
              debugPrint('Error fetching homeowner data: $e');
            }
          }
        }

        // If we still don't have a homeowner name, use a default
        if (homeownerName.trim().isEmpty) {
          homeownerName = 'Homeowner';
        }

        // Validate the image URL
        if (!_isValidImageUrl(homeownerImage)) {
          debugPrint(
              'Invalid homeowner image URL: $homeownerImage - clearing it');
          homeownerImage = '';
        }

        return {
          'id': doc.id,
          'rating': data['rating'] ?? 0.0,
          'comment': data['ratingComment'] ?? '',
          'homeownerName': homeownerName,
          'homeownerImage': homeownerImage,
          'jobType': data['jobType'] ?? 'Service',
          'timestamp': data['ratedAt'] ?? data['updatedAt'] ?? Timestamp.now(),
        };
      }).toList());

      if (mounted) {
        setState(() {
          _reviews = reviews;
          _isLoading = false;
        });

        // Debug print the loaded reviews
        for (var review in _reviews) {
          debugPrint(
              'Review - Name: ${review['homeownerName']}, Rating: ${review['rating']}');
        }
      }
    } catch (e) {
      debugPrint('Error loading reviews: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final rating = _workerData['rating'] ?? widget.worker['rating'] ?? 0.0;
    final orders = _workerData['orders'] ?? widget.worker['orders'] ?? 0;
    (_workerData['experience'] ?? widget.worker['experience'] ?? '')
        .toString()
        .replaceAll(' years', '')
        .replaceAll('-1', '');

    // Default to '0' if experience is empty

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Column(
        children: [
          // Header with worker info
          Container(
            padding: const EdgeInsets.fromLTRB(20, 40, 20, 16),
            decoration: BoxDecoration(
              color: const Color(0xFF003B73), // Set solid background color
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(30),
                bottomRight: Radius.circular(30),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 15,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                // Top row with back button and favorite
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back_ios_new_rounded,
                            color: Color(0xFF003B73), size: 20),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    FavoriteButton(
                      workerId: widget.worker['uid'],
                      workerData: widget.worker,
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Worker profile section
                Row(
                  children: [
                    // Profile image
                    Stack(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: CircleAvatar(
                            radius: 40,
                            backgroundColor: Colors.grey[200],
                            backgroundImage: (widget.worker['profileImage']
                                            as String?) !=
                                        null &&
                                    (widget.worker['profileImage'] as String)
                                        .isNotEmpty
                                ? NetworkImage(
                                    widget.worker['profileImage'] as String)
                                : null,
                            child: !((widget.worker['profileImage']
                                            as String?) !=
                                        null &&
                                    (widget.worker['profileImage'] as String)
                                        .isNotEmpty)
                                ? Icon(
                                    UniconsLine.user,
                                    size: 30,
                                    color: const Color(0xFF003B73),
                                  )
                                : null,
                          ),
                        ),

                        // Simple verification badge
                        if (widget.worker['isVerified'] == true)
                          Positioned(
                            bottom: 2,
                            right: 2,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: const Color(0xFF34A853),
                                shape: BoxShape.circle,
                                border:
                                    Border.all(color: Colors.white, width: 2),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.1),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 12,
                              ),
                            ),
                          ),

                        // Status indicator dot on profile image
                        Positioned(
                          top: 2,
                          right: 2,
                          child: Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: (_workerData['workStatus'] == 'Busy')
                                  ? Colors.red
                                  : Colors.green,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.1),
                                  blurRadius: 4,
                                  offset: const Offset(0, 1),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(width: 16),

                    // Worker info
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.worker['name'],
                            style: GoogleFonts.poppins(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.worker['serviceInfo']?['workerType'] ??
                                widget.worker['workerType'] ??
                                'Skilled Worker',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: Colors.white.withOpacity(0.9),
                            ),
                          ),
                          Row(
                            children: [
                              Icon(
                                Icons.star_rounded,
                                color: Colors.amber[600],
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                rating.toStringAsFixed(1),
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '($orders reviews)',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: Colors.white.withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(
                                Icons.workspace_premium_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '${_workerData['experience'] ?? widget.worker['experience'] ?? 'Beginner'} Level',
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  color: Colors.white.withOpacity(0.9),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          // Work Status Badge
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: (_workerData['workStatus'] == 'Busy')
                                  ? Colors.red.withOpacity(0.2)
                                  : Colors.green.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: (_workerData['workStatus'] == 'Busy')
                                    ? Colors.red[300]!
                                    : Colors.green[300]!,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: (_workerData['workStatus'] == 'Busy')
                                        ? Colors.red
                                        : Colors.green,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _workerData['workStatus'] ?? 'Available',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Content sections
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  // Service section
                  _buildServiceSection(),

                  const SizedBox(height: 16),

                  // Address section
                  _buildAddressSection(),

                  const SizedBox(height: 20),

                  // Additional info sections
                  _buildAdditionalInfoSections(),

                  const SizedBox(
                      height: 100), // Extra space for sticky price card
                ],
              ),
            ),
          ),
        ],
      ),
      // Sticky price and book section at the bottom
      bottomNavigationBar: _buildStickyPriceCard(),
    );
  }

  // Sticky price card that follows when scrolling
  Widget _buildStickyPriceCard() {
    Map<String, dynamic> extractServicePricingMap() {
      final dynamic sp =
          _workerData['servicePricing'] ?? widget.worker['servicePricing'];
      if (sp is Map<String, dynamic>) return sp;
      return {};
    }

    List<double> collectPrices() {
      final sp = extractServicePricingMap();
      final List<double> prices = [];
      sp.forEach((key, value) {
        if (value is Map) {
          final dynamic br = value['baseRate'];
          if (br is num) prices.add(br.toDouble());
          if (br is String) {
            final parsed = double.tryParse(br);
            if (parsed != null) prices.add(parsed);
          }
        }
      });
      return prices;
    }

    String fmt(double v) {
      if (v == v.roundToDouble()) {
        return v.toStringAsFixed(0);
      }
      String s = v.toStringAsFixed(2);
      if (s.endsWith('0')) s = s.substring(0, s.length - 1);
      if (s.endsWith('0')) s = s.substring(0, s.length - 1);
      if (s.endsWith('.')) s = s.substring(0, s.length - 1);
      return s;
    }

    String formatRangeOrSingle() {
      final prices = collectPrices();
      if (prices.isNotEmpty) {
        prices.sort();
        final double minP = prices.first;
        final double maxP = prices.last;
        if ((minP - maxP).abs() < 0.0001) {
          return fmt(minP);
        }
        // For very long ranges, show a more compact format
        final String minStr = fmt(minP);
        final String maxStr = fmt(maxP);
        if (minStr.length + maxStr.length > 12) {
          return '${fmt(minP)}-${fmt(maxP)}';
        }
        return '${fmt(minP)} - ${fmt(maxP)}';
      }
      // Fallback to priceRate
      final dynamic pr = _workerData['priceRate'] ?? widget.worker['priceRate'];
      if (pr is Map<String, dynamic>) {
        final dynamic br = pr['baseRate'];
        if (br is num) return fmt(br.toDouble());
        if (br is String) {
          final parsed = double.tryParse(br);
          if (parsed != null) return fmt(parsed);
        }
      }
      return '0';
    }

    final displayAmount = formatRangeOrSingle();

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              flex: 2,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total Price',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'P',
                        style: GoogleFonts.poppins(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF003B73),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Flexible(
                        child: Text(
                          displayAmount,
                          style: GoogleFonts.poppins(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF1A1A1A),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Builder(builder: (context) {
              final bool isBusy = _workerData['workStatus'] == 'Busy';
              return ElevatedButton(
                onPressed: isBusy
                    ? null
                    : () {
                        final Map<String, dynamic> mergedWorker = {
                          ...Map<String, dynamic>.from(widget.worker),
                          ..._workerData,
                        };
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => BookingDateTimeScreen(
                              worker: mergedWorker,
                            ),
                          ),
                        );
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: isBusy ? Colors.grey[400] : const Color(0xFF003B73),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                  disabledBackgroundColor: Colors.grey[300],
                ),
                child: Text(
                  isBusy ? 'Worker Busy' : 'Book Now',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: isBusy ? Colors.grey[600] : Colors.white,
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // Service section matching the design style
  Widget _buildServiceSection() {
    // Get all services from the worker data
    List<String> allServices = [];

    // Helper function to extract services from different data sources
    void extractServices(dynamic data) {
      if (data == null) return;

      // Check for services array
      if (data['services'] != null && data['services'] is List) {
        final servicesList = data['services'] as List;
        for (var service in servicesList) {
          if (service is String && service.isNotEmpty) {
            allServices.add(service);
          }
        }
      }

      // Check for serviceType as fallback
      if (data['serviceType'] != null && data['serviceType'] is String) {
        final serviceType = data['serviceType'] as String;
        if (serviceType.isNotEmpty && !allServices.contains(serviceType)) {
          allServices.add(serviceType);
        }
      }
    }

    // Extract from _workerData
    extractServices(_workerData);

    // Extract from widget.worker
    extractServices(widget.worker);

    // Remove duplicates and create display text
    allServices = allServices.toSet().toList();
    final String serviceDisplayText =
        allServices.isEmpty ? 'No services available' : allServices.join(', ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Services Offered',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[200]!),
            ),
            child: Text(
              serviceDisplayText,
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF1A1A1A),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Address section
  Widget _buildAddressSection() {
    // Get address from multiple possible sources with proper type checking
    String address = 'No address provided';

    // Helper function to safely extract string from dynamic value
    String? safeStringExtract(dynamic value) {
      if (value == null) return null;
      if (value is String) return value;
      if (value is Map<String, dynamic>) {
        // Try common address field names
        for (String field in [
          'address',
          'fullAddress',
          'location',
          'street',
          'city'
        ]) {
          if (value[field] != null && value[field] is String) {
            return value[field] as String;
          }
        }
      }
      return value.toString();
    }

    // Check _workerData personalInfo.address (based on Firebase console structure)
    if (_workerData['personalInfo'] != null) {
      final personalInfo = _workerData['personalInfo'] as Map<String, dynamic>?;
      if (personalInfo?['address'] != null) {
        final extracted = safeStringExtract(personalInfo!['address']);
        if (extracted != null && extracted.isNotEmpty) {
          address = extracted;
        }
      }
    }

    // Check widget.worker personalInfo.address
    if (address == 'No address provided' &&
        widget.worker['personalInfo'] != null) {
      final personalInfo =
          widget.worker['personalInfo'] as Map<String, dynamic>?;
      if (personalInfo?['address'] != null) {
        final extracted = safeStringExtract(personalInfo!['address']);
        if (extracted != null && extracted.isNotEmpty) {
          address = extracted;
        }
      }
    }

    // Check _workerData direct address fields
    if (address == 'No address provided' && _workerData['address'] != null) {
      final extracted = safeStringExtract(_workerData['address']);
      if (extracted != null && extracted.isNotEmpty) {
        address = extracted;
      }
    }

    // Check widget.worker direct address fields
    if (address == 'No address provided' && widget.worker['address'] != null) {
      final extracted = safeStringExtract(widget.worker['address']);
      if (extracted != null && extracted.isNotEmpty) {
        address = extracted;
      }
    }

    // Check _workerData serviceInfo
    if (address == 'No address provided' &&
        _workerData['serviceInfo'] != null) {
      final serviceInfo = _workerData['serviceInfo'] as Map<String, dynamic>?;
      if (serviceInfo?['address'] != null) {
        final extracted = safeStringExtract(serviceInfo!['address']);
        if (extracted != null && extracted.isNotEmpty) {
          address = extracted;
        }
      }
    }

    // Check widget.worker serviceInfo
    if (address == 'No address provided' &&
        widget.worker['serviceInfo'] != null) {
      final serviceInfo = widget.worker['serviceInfo'] as Map<String, dynamic>?;
      if (serviceInfo?['address'] != null) {
        final extracted = safeStringExtract(serviceInfo!['address']);
        if (extracted != null && extracted.isNotEmpty) {
          address = extracted;
        }
      }
    }

    // Check widget.worker location
    if (address == 'No address provided' && widget.worker['location'] != null) {
      final extracted = safeStringExtract(widget.worker['location']);
      if (extracted != null && extracted.isNotEmpty) {
        address = extracted;
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Address',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[200]!),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF003B73).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.location_on,
                      color: Color(0xFF003B73), size: 16),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    address,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: const Color(0xFF1A1A1A),
                    ),
                  ),
                ),
                Icon(Icons.chevron_right, color: Colors.grey[400], size: 20),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Additional info sections (Skills, Gallery, Reviews)
  Widget _buildAdditionalInfoSections() {
    return Column(
      children: [
        // Skills section
        _buildSkillsSection(),

        const SizedBox(height: 16),

        // Gallery section
        _buildGallerySection(),

        const SizedBox(height: 16),

        // Reviews section
        _buildReviewsSection(),
      ],
    );
  }

  // Skills section
  Widget _buildSkillsSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Skills & Expertise',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1A1A1A),
            ),
          ),
          const SizedBox(height: 12),
          if (_workerData['skills'] != null &&
              (_workerData['skills'] as List).isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: (_workerData['skills'] as List)
                  .map((skill) => _buildSkillChip(skill.toString()))
                  .toList(),
            )
          else
            Text(
              'No skills listed yet',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
        ],
      ),
    );
  }

  // Gallery section
  Widget _buildGallerySection() {
    // Get gallery data from multiple possible sources
    List<dynamic> gallery = [];

    // Try to get gallery from _workerData first (most recent)
    if (_workerData['gallery'] != null) {
      final dynamic galleryData = _workerData['gallery'];
      if (galleryData is List) {
        gallery = galleryData;
      }
    }

    // Fallback to widget.worker if _workerData doesn't have gallery
    if (gallery.isEmpty && widget.worker['gallery'] != null) {
      final dynamic galleryData = widget.worker['gallery'];
      if (galleryData is List) {
        gallery = galleryData;
      }
    }

    // If still no gallery data, try loading from subcollection
    if (gallery.isEmpty) {
      _loadGalleryFromSubcollection();
    }

    // Normalize gallery items to ensure consistent structure
    final List<Map<String, dynamic>> normalizedGallery = [];
    for (final item in gallery) {
      if (item is Map<String, dynamic>) {
        // Handle different possible structures
        final Map<String, dynamic> normalizedItem = {
          'imageUrl': item['imageUrl'] ?? item['url'] ?? '',
          'caption':
              item['caption'] ?? item['description'] ?? item['title'] ?? '',
          'timestamp':
              item['timestamp'] ?? item['uploadedAt'] ?? item['createdAt'],
        };

        // Only add if we have a valid imageUrl
        if (normalizedItem['imageUrl'] != null &&
            normalizedItem['imageUrl'].toString().isNotEmpty) {
          normalizedGallery.add(normalizedItem);
        }
      } else if (item is String) {
        // Handle case where gallery is just a list of URLs
        normalizedGallery.add({
          'imageUrl': item,
          'caption': '',
          'timestamp': null,
        });
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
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
                child: Icon(
                  UniconsLine.image,
                  color: const Color(0xFF003B73),
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              Text(
                'Work Gallery',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1A1A1A),
                ),
              ),
              const Spacer(),
              if (normalizedGallery.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF003B73).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${normalizedGallery.length} photos',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF003B73),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          if (normalizedGallery.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 40),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[200]!),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      UniconsLine.image,
                      size: 32,
                      color: Colors.grey[400],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No work samples yet',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'This worker hasn\'t uploaded any work photos',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Colors.grey[500],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1,
              ),
              itemCount: normalizedGallery.length,
              itemBuilder: (context, index) {
                final item = normalizedGallery[index];
                return GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => _FullScreenImageView(
                          imageUrl: item['imageUrl'],
                          caption: item['caption'] ?? '',
                        ),
                      ),
                    );
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CachedNetworkImage(
                            imageUrl: item['imageUrl'],
                            fit: BoxFit.cover,
                            placeholder: (context, url) => Shimmer.fromColors(
                              baseColor: Colors.grey[300]!,
                              highlightColor: Colors.grey[100]!,
                              child: Container(color: Colors.white),
                            ),
                            errorWidget: (context, url, error) {
                              return Container(
                                color: Colors.grey[200],
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.broken_image,
                                        color: Colors.grey[400], size: 32),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Failed to load',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        color: Colors.grey[500],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          if (item['caption'] != null &&
                              item['caption'].isNotEmpty)
                            Positioned(
                              bottom: 0,
                              left: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: [
                                      Colors.black.withOpacity(0.7),
                                      Colors.transparent,
                                    ],
                                  ),
                                ),
                                child: Text(
                                  item['caption'],
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.poppins(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                          // Tap indicator
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.5),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.zoom_in,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  // Reviews section
  Widget _buildReviewsSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Reviews',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF1A1A1A),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.star, color: Colors.amber[600], size: 14),
                    const SizedBox(width: 4),
                    Text(
                      (_workerData['rating'] ?? widget.worker['rating'] ?? 0.0)
                          .toStringAsFixed(1),
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.amber[800],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _isLoading
              ? _buildReviewsShimmer()
              : _reviews.isEmpty
                  ? _buildNoReviewsMessage()
                  : _buildReviewsList(),
        ],
      ),
    );
  }

  // Skill chip widget
  Widget _buildSkillChip(String skill) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF003B73).withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFF003B73).withOpacity(0.2),
          width: 1,
        ),
      ),
      child: Text(
        skill,
        style: GoogleFonts.poppins(
          fontSize: 12,
          color: const Color(0xFF003B73),
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  // Build the reviews list
  Widget _buildReviewsList() {
    return Column(
      children: _reviews.map((review) => _buildReviewCard(review)).toList(),
    );
  }

  // Build a single review card
  Widget _buildReviewCard(Map<String, dynamic> review) {
    final Timestamp timestamp = review['timestamp'] as Timestamp;
    final String timeAgo = timeago.format(timestamp.toDate());

    // Debug print to verify data
    debugPrint(
        'Building review card with homeowner name: ${review['homeownerName']}');

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              // Homeowner avatar
              _buildHomeownerAvatar(review['homeownerImage'], 40),
              const SizedBox(width: 12),

              // Homeowner name and timestamp
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review['homeownerName'],
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      timeAgo,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),

              // Service type badge - smaller with overflow protection
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 80),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF003B73).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    review['jobType'],
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: const Color(0xFF003B73),
                    ),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 1,
                  ),
                ),
              ),
            ],
          ),

          // Rating stars
          const SizedBox(height: 12),
          Row(
            children: [
              // Stars row
              Wrap(
                children: [
                  for (int i = 1; i <= 5; i++)
                    Icon(
                      i <= (review['rating'] as num).round()
                          ? Icons.star
                          : Icons.star_border,
                      color: Colors.amber,
                      size: 16,
                    ),
                ],
              ),
              const SizedBox(width: 8),
              // Rating text
              Expanded(
                child: Text(
                  _getRatingText(review['rating'] as double),
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: _getRatingColor(review['rating'] as double),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          // Review comment
          if (review['comment'] != null && review['comment'].isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[200]!),
              ),
              child: Text(
                review['comment'],
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.grey[800],
                  height: 1.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // No reviews message
  Widget _buildNoReviewsMessage() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Center(
        child: Column(
          children: [
            Icon(
              UniconsLine.star,
              size: 40,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'No Reviews Yet',
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'This Skilled Worker hasn\'t received any ratings or reviews yet.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[600],
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Loading shimmer for reviews
  Widget _buildReviewsShimmer() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: Column(
        children: List.generate(
          2,
          (index) => Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // Avatar placeholder
                    Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Name placeholder
                        Container(
                          width: 120,
                          height: 14,
                          color: Colors.white,
                        ),
                        const SizedBox(height: 4),
                        // Date placeholder
                        Container(
                          width: 80,
                          height: 10,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Stars placeholder
                Row(
                  children: List.generate(
                    5,
                    (index) => Container(
                      width: 16,
                      height: 16,
                      margin: const EdgeInsets.only(right: 2),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                // Comment placeholder
                Container(
                  width: double.infinity,
                  height: 60,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Color based on rating
  Color _getRatingColor(double rating) {
    if (rating >= 4.5) return Colors.green;
    if (rating >= 3.5) return Colors.lightGreen;
    if (rating >= 2.5) return Colors.amber;
    if (rating >= 1.5) return Colors.orange;
    return Colors.red;
  }

  // Rating text helper
  String _getRatingText(double rating) {
    if (rating >= 5) return 'Excellent!';
    if (rating >= 4) return 'Very Good';
    if (rating >= 3) return 'Good';
    if (rating >= 2) return 'Fair';
    return 'Poor';
  }

  // Debug method to print raw booking data

  // Validate an image URL to ensure it's valid and points to an actual image
  bool _isValidImageUrl(String? url) {
    if (url == null || url.trim().isEmpty) {
      return false;
    }

    // Basic URL validation
    final urlPattern = RegExp(
      r'^(http|https):\/\/([\w-]+\.)+[\w-]+(\/[\w- .\/?%&=]*)?$',
      caseSensitive: false,
    );

    if (!urlPattern.hasMatch(url)) {
      debugPrint('Invalid URL format: $url');
      return false;
    }

    // Check for common image extensions
    final imageExtensions = [
      '.jpg',
      '.jpeg',
      '.png',
      '.gif',
      '.webp',
      '.bmp',
      '.svg'
    ];
    final hasImageExtension = imageExtensions.any((ext) =>
        url.toLowerCase().endsWith(ext) || url.toLowerCase().contains('$ext?'));

    // Also allow URLs that might be cloud storage links without extensions
    final isCloudStorageLink = url.contains('firebasestorage.googleapis.com') ||
        url.contains('storage.googleapis.com') ||
        url.contains('cloudinary.com') ||
        url.contains('amazonaws.com');

    if (!hasImageExtension && !isCloudStorageLink) {
      debugPrint('URL does not appear to be an image: $url');
      return false;
    }

    return true;
  }

  // Build a homeowner avatar with proper error handling and fallback
  Widget _buildHomeownerAvatar(String? imageUrl, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.grey[200]!, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size / 2),
        child: _isValidImageUrl(imageUrl)
            ? CachedNetworkImage(
                imageUrl: imageUrl!,
                fit: BoxFit.cover,
                width: size,
                height: size,
                placeholder: (context, url) => Shimmer.fromColors(
                  baseColor: Colors.grey[300]!,
                  highlightColor: Colors.grey[100]!,
                  child: Container(color: Colors.white),
                ),
                errorWidget: (context, url, error) {
                  debugPrint('Failed to load profile image: $error');
                  return _buildAvatarFallback(size);
                },
              )
            : _buildAvatarFallback(size),
      ),
    );
  }

  // Build a fallback avatar when no image is available
  Widget _buildAvatarFallback(double size) {
    return Container(
      width: size,
      height: size,
      color: Colors.grey[300],
      child: Icon(
        Icons.person,
        size: size * 0.5,
        color: const Color(0xFF003B73),
      ),
    );
  }
}

// Fullscreen image view class
class _FullScreenImageView extends StatelessWidget {
  final String imageUrl;
  final String caption;

  const _FullScreenImageView({
    required this.imageUrl,
    required this.caption,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: InteractiveViewer(
            minScale: 0.5,
            maxScale: 3.0,
            child: CachedNetworkImage(
              imageUrl: imageUrl,
              fit: BoxFit.contain,
              placeholder: (context, url) => const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
              errorWidget: (context, url, error) => const Icon(
                Icons.broken_image,
                color: Colors.white,
                size: 64,
              ),
            ),
          ),
        ),
      ),
      bottomSheet: caption.isNotEmpty
          ? Container(
              color: Colors.black54,
              padding: const EdgeInsets.all(16),
              child: Text(
                caption,
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 14,
                ),
              ),
            )
          : null,
    );
  }
}
