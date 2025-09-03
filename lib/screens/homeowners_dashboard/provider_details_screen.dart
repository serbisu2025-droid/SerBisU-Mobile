import 'package:flutter/material.dart';

import 'package:google_fonts/google_fonts.dart';
import 'package:unicons/unicons.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shimmer/shimmer.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'booking_date_time_screen.dart';
import 'favorite_button.dart';

class ProviderDetailsScreen extends StatefulWidget {
  final Map<String, dynamic> provider;

  const ProviderDetailsScreen({
    super.key,
    required this.provider,
  });

  @override
  State<ProviderDetailsScreen> createState() => _ProviderDetailsScreenState();
}

class _ProviderDetailsScreenState extends State<ProviderDetailsScreen> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _reviews = [];
  Map<String, dynamic> _providerData = {};
  bool _refreshingProvider = false;

  @override
  void initState() {
    super.initState();
    // Initialize provider data with the data passed in
    _providerData = Map<String, dynamic>.from(widget.provider);
    _loadReviews();
    // Refresh provider data to get the latest service type and skills
    _refreshProviderData();
  }
  
  // Refresh provider data to get the latest information
  Future<void> _refreshProviderData() async {
    if (_refreshingProvider) return;
    
    setState(() => _refreshingProvider = true);
    
    try {
      final providerId = widget.provider['uid'];
      if (providerId != null) {
        final doc = await FirebaseFirestore.instance
            .collection('service_providers')
            .doc(providerId)
            .get();
            
        if (doc.exists && mounted) {
          final freshData = doc.data()!;
          // Update the provider data with the latest information
          setState(() {
            _providerData = Map<String, dynamic>.from(widget.provider);
            // Update specific fields that might have changed
            _providerData['serviceType'] = freshData['serviceType'] ?? freshData['serviceInfo']?['serviceType'] ?? _providerData['serviceType'];
            _providerData['skills'] = freshData['skills'] ?? _providerData['skills'];
            _providerData['services'] = freshData['services'] ?? _providerData['services'];
            
            // Update nested serviceInfo if it exists
            if (freshData['serviceInfo'] != null) {
              _providerData['serviceInfo'] = freshData['serviceInfo'];
            }
          });
          debugPrint('Provider data refreshed with latest service type: ${_providerData['serviceType']}');
        }
      }
    } catch (e) {
      debugPrint('Error refreshing provider data: $e');
    } finally {
      if (mounted) {
        setState(() => _refreshingProvider = false);
      }
    }
  }

  Future<void> _loadReviews() async {
    setState(() => _isLoading = true);
    try {
      // Query Firestore for all bookings with this provider that have ratings
      final querySnapshot = await FirebaseFirestore.instance
          .collection('bookings')
          .where('providerId', isEqualTo: widget.provider['uid'])
          .where('rating', isGreaterThan: 0)
          .orderBy('rating', descending: true)
          .limit(10)
          .get();
      
      debugPrint('Found ${querySnapshot.docs.length} reviews for this provider');
      
      // Create a cache to avoid repeating fetches for the same homeowner
      Map<String, Map<String, dynamic>> homeownerCache = {};
      
      final reviews = await Future.wait(querySnapshot.docs.map((doc) async {
        final data = doc.data();
        debugPrint('Booking data: $data');
        
        // First try to get homeowner name directly from the booking if it exists
        String homeownerName = data['customerName'] ?? data['homeownerName'] ?? '';
        
        // Check multiple possible image fields in the booking data
        String homeownerImage = '';
        // Try all possible image field names
        final possibleImageFields = [
          'customerImage', 'homeownerImage', 'customerProfileImage', 
          'homeownerProfileImage', 'customerAvatar', 'homeownerAvatar',
          'customerPhotoURL', 'homeownerPhotoURL', 'customerPhoto', 'homeownerPhoto',
          'profileImageUrl', 'profileImageURL', 'profileImage', 'photoURL'
        ];
        
        for (final field in possibleImageFields) {
          if (data.containsKey(field) && 
              data[field] != null && 
              data[field].toString().trim().isNotEmpty) {
            homeownerImage = data[field];
            debugPrint('Found image in booking data field $field: $homeownerImage');
            break;
          }
        }
        
        // Try different ID fields that might exist
        final homeownerId = data['homeownerId'] ?? data['customerId'] ?? data['userId'];
        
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
                  final personalInfo = homeownerData['personalInfo'] as Map<String, dynamic>?;
                  
                  if (personalInfo != null) {
                    if (personalInfo.containsKey('fullName') && personalInfo['fullName'] != null) {
                      homeownerName = personalInfo['fullName'];
                      debugPrint('Found name in personalInfo: $homeownerName');
                    } else if (personalInfo.containsKey('firstName')) {
                      // Try to build from first/last name
                      homeownerName = personalInfo['firstName'];
                      if (personalInfo.containsKey('lastName')) {
                        homeownerName += ' ${personalInfo['lastName']}';
                      }
                      debugPrint('Built name from personalInfo parts: $homeownerName');
                    }
                  }
                }
                
                // If we still don't have a name, try direct fields
                if (homeownerName.isEmpty) {
                  if (homeownerData.containsKey('fullName') && homeownerData['fullName'] != null) {
                    homeownerName = homeownerData['fullName'];
                    debugPrint('Using fullName directly: $homeownerName');
                  } else if (homeownerData.containsKey('name') && homeownerData['name'] != null) {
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
                  debugPrint('Found homeowner profileImageUrl: $homeownerImage');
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
                debugPrint('Homeowner document not found, trying users collection');
                
                // Try users collection as fallback
                final userDoc = await FirebaseFirestore.instance
                    .collection('users')
                    .doc(homeownerId)
                    .get();
                    
                if (userDoc.exists) {
                  final userData = userDoc.data() ?? {};
                  
                  // Try to get name
                  if (userData.containsKey('fullName') && userData['fullName'] != null) {
                    homeownerName = userData['fullName'];
                    debugPrint('Using user fullName: $homeownerName');
                  } else if (userData.containsKey('name') && userData['name'] != null) {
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
          debugPrint('Invalid homeowner image URL: $homeownerImage - clearing it');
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
          debugPrint('Review - Name: ${review['homeownerName']}, Rating: ${review['rating']}');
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
    final rating = _providerData['rating'] ?? widget.provider['rating'] ?? 0.0;
    final orders = _providerData['orders'] ?? widget.provider['orders'] ?? 0;
    final experience = (_providerData['experience'] ?? widget.provider['experience'] ?? '')
        .toString()
        .replaceAll(' years', '')
        .replaceAll('-1', '');
    
    // Default to '0' if experience is empty
    final displayExperience = experience.isEmpty ? '0' : experience;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: CustomScrollView(
        slivers: [
          // Enhanced App Bar with parallax effect and modern design
          SliverAppBar(
            expandedHeight: 320,
            floating: false,
            pinned: true,
            backgroundColor: Colors.white,
            elevation: 0,
            leading: Container(
              margin: const EdgeInsets.all(8),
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
              child: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF003B73), size: 20),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            actions: [
              Container(
                margin: const EdgeInsets.all(8),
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
                child: FavoriteButton(
                  providerId: widget.provider['uid'],
                  providerData: widget.provider,
                ),
              ),
              const SizedBox(width: 8),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  // Background gradient with animated shimmer effect
                  ShaderMask(
                    shaderCallback: (rect) {
                      return LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0xFF003B73).withValues(alpha: 0.2),
                          const Color(0xFF0074B7).withValues(alpha: 0.1),
                          Colors.white,
                        ],
                        stops: const [0.0, 0.5, 1.0],
                      ).createShader(rect);
                    },
                    blendMode: BlendMode.srcOver,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Colors.white,
                            const Color(0xFFBFD7ED).withValues(alpha: 0.5),
                            Colors.white,
                          ],
                        ),
                      ),
                    ),
                  ),
                  
                  // Decorative background elements
                  Positioned(
                    top: -20,
                    right: -20,
                    child: Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF003B73).withValues(alpha: 0.05),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 40,
                    left: -30,
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFF0074B7).withValues(alpha: 0.05),
                      ),
                    ),
                  ),
                  
                  // Provider image and info with enhanced styling
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Profile image with shadow and border
                      Container(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.15),
                              blurRadius: 20,
                              spreadRadius: 2,
                              offset: const Offset(0, 5),
                            ),
                          ],
                        ),
                        child: CircleAvatar(
                          radius: 65,
                          backgroundColor: Colors.white,
                          child: CircleAvatar(
                            radius: 62,
                            backgroundColor: Colors.grey[200],
                            backgroundImage: widget.provider['profileImage'].isNotEmpty
                                ? NetworkImage(widget.provider['profileImage'])
                                : null,
                            child: widget.provider['profileImage'].isEmpty
                                ? Icon(
                                    UniconsLine.user,
                                    size: 50,
                                    color: const Color(0xFF003B73),
                                  )
                                : null,
                          ),
                        ),
                      ),
                      
                      // Verification badge on profile image
                      if (widget.provider['isVerified'] == true)
                        Transform.translate(
                          offset: const Offset(30, -20),
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF34A853),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.1),
                                  blurRadius: 4,
                                  spreadRadius: 1,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.verified_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      
                      const SizedBox(height: 16),
                      
                      // Provider name with shadow for better readability
                      Text(
                        widget.provider['name'],
                        style: GoogleFonts.poppins(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1A1A1A),
                          shadows: [
                            Shadow(
                              color: Colors.white.withValues(alpha: 0.8),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        textAlign: TextAlign.center,
                      ),
                      
                      const SizedBox(height: 8),
                      
                      // Service type and badges in a row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                                                      Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF003B73).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFF003B73).withValues(alpha: 0.2),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    _providerData['serviceType'] ?? widget.provider['serviceType'],
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: const Color(0xFF003B73),
                                    ),
                                  ),
                                  if (_refreshingProvider) ...[
                                    const SizedBox(width: 6),
                                    SizedBox(
                                      width: 12,
                                      height: 12,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation<Color>(const Color(0xFF003B73)),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          
                          if (widget.provider['serviceInfo']?['providerType'] == 'Freelancer') ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0074B7).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFF0074B7).withValues(alpha: 0.2),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.person,
                                    size: 14,
                                    color: const Color(0xFF0074B7),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Freelancer',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: const Color(0xFF0074B7),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          
                          // Verification badge with enhanced design
                          if (widget.provider['isVerified'] == true) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE6F4EA),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xFF34A853),
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF34A853).withValues(alpha: 0.1),
                                    blurRadius: 4,
                                    spreadRadius: 0,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.verified_rounded,
                                    size: 14,
                                    color: Color(0xFF34A853),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Verified',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: const Color(0xFF34A853),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: Column(
              children: [
                // Stats section with enhanced design and animation
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 15,
                        spreadRadius: 0,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildEnhancedStatCard(
                        icon: UniconsLine.star,
                        value: rating.toStringAsFixed(1),
                        label: 'Rating',
                        iconColor: const Color(0xFFFFD700),
                        iconBackground: const Color(0xFFFFF8E1),
                      ),
                      _buildStatDivider(),
                      _buildEnhancedStatCard(
                        icon: UniconsLine.check_circle,
                        value: orders.toString(),
                        label: 'Orders',
                        iconColor: const Color(0xFF4CAF50),
                        iconBackground: const Color(0xFFE8F5E9),
                      ),
                      _buildStatDivider(),
                      _buildEnhancedStatCard(
                        icon: UniconsLine.clock,
                        value: displayExperience,
                        label: 'Years',
                        iconColor: const Color(0xFF2196F3),
                        iconBackground: const Color(0xFFE3F2FD),
                      ),
                    ],
                  ),
                ),

                // Price rate card with enhanced modern design
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  padding: const EdgeInsets.all(0),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 15,
                        spreadRadius: 0,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      // Decorative accent
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                const Color(0xFF003B73),
                                const Color(0xFF0074B7),
                              ],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(20),
                              topRight: Radius.circular(20),
                            ),
                          ),
                        ),
                      ),
                      
                      // Content
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Icon with enhanced design
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFF003B73).withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFF003B73).withValues(alpha: 0.1),
                                  width: 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: const Color(0xFF003B73).withValues(alpha: 0.05),
                                    blurRadius: 8,
                                    spreadRadius: 0,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: Icon(
                                UniconsLine.money_bill,
                                color: const Color(0xFF003B73),
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 20),
                            
                            // Rate information with enhanced typography
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Service Rate',
                                    style: GoogleFonts.poppins(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey[700],
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'P',
                                        style: GoogleFonts.poppins(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w500,
                                          color: const Color(0xFF003B73),
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      Text(
                                        widget.provider['priceRate']?['baseRate']?.toString() ?? '0.00',
                                        style: GoogleFonts.poppins(
                                          fontSize: 32,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFF1A1A1A),
                                          height: 1,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF003B73).withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      widget.provider['priceRate']?['rateType'] ?? 'Per Hour',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: const Color(0xFF003B73),
                                      ),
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
                ),

                // Skills section with enhanced modern design
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  padding: const EdgeInsets.all(0),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 15,
                        spreadRadius: 0,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Stack(
                    children: [
                      // Decorative accent
                      Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: Container(
                          height: 6,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                const Color(0xFF0074B7),
                                const Color(0xFF60A3D9),
                              ],
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                            ),
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(20),
                              topRight: Radius.circular(20),
                            ),
                          ),
                        ),
                      ),
                      
                      // Content
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header with icon
                            Row(
                              children: [
                                // Icon with enhanced design
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0074B7).withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: const Color(0xFF0074B7).withValues(alpha: 0.1),
                                      width: 1,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF0074B7).withValues(alpha: 0.05),
                                        blurRadius: 8,
                                        spreadRadius: 0,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    UniconsLine.star,
                                    color: const Color(0xFF0074B7),
                                    size: 28,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                
                                // Section title with enhanced typography
                                Text(
                                  'Skills & Expertise',
                                  style: GoogleFonts.poppins(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1A1A1A),
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                            
                            const SizedBox(height: 20),
                            
                            // Skills content with refresh indicator when updating
                            if (_refreshingProvider)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 20),
                                child: Center(
                                  child: Column(
                                    children: [
                                      CircularProgressIndicator(
                                        valueColor: AlwaysStoppedAnimation<Color>(const Color(0xFF0074B7)),
                                        strokeWidth: 3,
                                      ),
                                      const SizedBox(height: 12),
                                      Text(
                                        'Refreshing skills...',
                                        style: GoogleFonts.poppins(
                                          fontSize: 14,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else if (_providerData['skills'] != null && (_providerData['skills'] as List).isNotEmpty)
                              Wrap(
                                spacing: 10,
                                runSpacing: 12,
                                children: (_providerData['skills'] as List)
                                    .map((skill) => _buildEnhancedSkillChip(skill.toString()))
                                    .toList(),
                              )
                            else
                              Container(
                                padding: const EdgeInsets.symmetric(vertical: 24),
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: Colors.grey[50],
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: Colors.grey[200]!,
                                    width: 1,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.grey[100],
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        UniconsLine.star,
                                        size: 32,
                                        color: Colors.grey[400],
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'No skills listed yet',
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'This provider hasn\'t added any skills',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        color: Colors.grey[500],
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
                ),

                // Gallery section with enhanced design
                Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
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
                              color: const Color(0xFF003B73).withValues(alpha: 0.1),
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
                        ],
                      ),
                      const SizedBox(height: 16),
                      _buildEnhancedGallerySection(),
                    ],
                  ),
                ),

                // Reviews section with enhanced design
                Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF003B73).withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  UniconsLine.comment_alt,
                                  color: const Color(0xFF003B73),
                                  size: 24,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Text(
                                'Reviews',
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1A1A1A),
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.amber.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.star,
                                  color: Colors.amber,
                                  size: 18,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  rating.toStringAsFixed(1),
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.amber[800],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      _isLoading ? _buildReviewsShimmer() :
                      _reviews.isEmpty ? _buildNoReviewsMessage() : _buildReviewsList(),
                    ],
                  ),
                ),

                const SizedBox(height: 100),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 15,
              spreadRadius: 1,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: ElevatedButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => BookingDateTimeScreen(
                  provider: widget.provider,
                ),
              ),
            );
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF003B73),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            elevation: 0,
            shadowColor: const Color(0xFF003B73).withValues(alpha: 0.3),
          ),
          child: Text(
            'Book Now',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEnhancedStatCard({
    required IconData icon,
    required String value,
    required String label,
    required Color iconColor,
    Color? iconBackground,
  }) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: iconBackground ?? iconColor.withValues(alpha: 0.1),
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: iconColor.withValues(alpha: 0.1),
                blurRadius: 8,
                spreadRadius: 0,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(icon, color: iconColor, size: 24),
        ),
        const SizedBox(height: 10),
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: const Color(0xFF1A1A1A),
          ),
        ),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }
  
  Widget _buildStatDivider() {
    return Container(
      height: 50,
      width: 1,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.grey[200]!.withValues(alpha: 0),
            Colors.grey[300]!,
            Colors.grey[200]!.withValues(alpha: 0),
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
    );
  }

  Widget _buildEnhancedSkillChip(String skill) {
    // Generate a consistent color based on the skill string
    final int hash = skill.hashCode;
    
    // List of complementary colors for skills
    final List<Color> colors = [
      const Color(0xFF0074B7), // Blue
      const Color(0xFF60A3D9), // Light Blue
      const Color(0xFF003B73), // Dark Blue
      const Color(0xFF17a2b8), // Teal
      const Color(0xFF20c997), // Mint
      const Color(0xFF28a745), // Green
    ];
    
    final Color baseColor = colors[hash.abs() % colors.length];
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: baseColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: baseColor.withValues(alpha: 0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: baseColor.withValues(alpha: 0.05),
            blurRadius: 8,
            spreadRadius: 0,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        skill,
        style: GoogleFonts.poppins(
          fontSize: 14,
          color: baseColor,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildEnhancedGallerySection() {
    final List<dynamic> gallery = widget.provider['gallery'] ?? [];
    
    if (gallery.isEmpty) {
      return Center(
        child: Column(
          children: [
            Icon(
              UniconsLine.image,
              size: 48,
              color: Colors.grey[300],
            ),
            const SizedBox(height: 12),
            Text(
              'No work samples yet',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      );
    }
    
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1,
      ),
      itemCount: gallery.length,
      itemBuilder: (context, index) {
        final item = gallery[index];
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
                  color: Colors.black.withValues(alpha: 0.1),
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
                  Image.network(
                    item['imageUrl'],
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Center(
                        child: CircularProgressIndicator(
                          value: loadingProgress.expectedTotalBytes != null
                              ? loadingProgress.cumulativeBytesLoaded /
                                  loadingProgress.expectedTotalBytes!
                              : null,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFF003B73)),
                        ),
                      );
                    },
                  ),
                  if (item['caption'] != null && item['caption'].isNotEmpty)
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
                              Colors.black.withValues(alpha: 0.8),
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
                ],
              ),
            ),
          ),
        );
      },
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
    debugPrint('Building review card with homeowner name: ${review['homeownerName']}');
    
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
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF003B73).withValues(alpha: 0.1),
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
              'This service provider hasn\'t received any ratings or reviews yet.',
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
        children: List.generate(2, (index) => 
          Container(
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
                  children: List.generate(5, (index) => 
                    Container(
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
    final imageExtensions = ['.jpg', '.jpeg', '.png', '.gif', '.webp', '.bmp', '.svg'];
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
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size / 2),
        child: _isValidImageUrl(imageUrl)
            ? Image.network(
                imageUrl!,
                fit: BoxFit.cover,
                width: size,
                height: size,
                errorBuilder: (context, error, stackTrace) {
                  debugPrint('Failed to load profile image: $error');
                  return _buildAvatarFallback(size);
                },
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Center(
                    child: SizedBox(
                      width: size / 2,
                      height: size / 2,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        value: loadingProgress.expectedTotalBytes != null
                            ? loadingProgress.cumulativeBytesLoaded /
                                loadingProgress.expectedTotalBytes!
                            : null,
                        valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.grey[400]!),
                      ),
                    ),
                  );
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
            child: Image.network(
              imageUrl,
              fit: BoxFit.contain,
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