import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:shimmer/shimmer.dart';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:get_x/get.dart';

class ReviewsScreen extends StatefulWidget {
  const ReviewsScreen({super.key});

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> with SingleTickerProviderStateMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  bool _isLoading = true;
  List<Map<String, dynamic>> _reviews = [];
  Map<String, dynamic> _ratingStats = {
    'average': 0.0,
    'total': 0,
    'distribution': [0, 0, 0, 0, 0], // 5 to 1 star counts
  };
  
  late TabController _tabController;
  
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadReviews();
  }
  
  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
  
  Future<void> _loadReviews() async {
    setState(() => _isLoading = true);
    
    try {
      final user = _auth.currentUser;
      if (user == null) return;
      
      // Get provider data to have access to current rating stats
      final providerDoc = await _firestore
          .collection('service_providers')
          .doc(user.uid)
          .get();
      
      if (providerDoc.exists) {
        final providerData = providerDoc.data() ?? {};
        
        // Calculate rating distribution
        final ratingDistribution = [0, 0, 0, 0, 0]; // 5 to 1 stars
        
        // Get average rating
        double averageRating = 0.0;
        if (providerData.containsKey('rating')) {
          final rating = providerData['rating'];
          if (rating is double) {
            averageRating = rating;
          } else if (rating is int) {
            averageRating = rating.toDouble();
          } else if (rating is String) {
            averageRating = double.tryParse(rating) ?? 0.0;
          }
        }
        
        // Get total ratings
        int totalRatings = 0;
        if (providerData.containsKey('totalRatings')) {
          final total = providerData['totalRatings'];
          if (total is int) {
            totalRatings = total;
          } else if (total is String) {
            totalRatings = int.tryParse(total) ?? 0;
          } else if (total is double) {
            totalRatings = total.toInt();
          }
        }
        
        // Log data for debugging
        debugPrint('Provider data loaded:');
        debugPrint('Average rating: $averageRating');
        debugPrint('Total ratings: $totalRatings');
        
        // Query all bookings with ratings for this provider
        final querySnapshot = await _firestore
            .collection('bookings')
            .where('providerId', isEqualTo: user.uid)
            .where('rating', isGreaterThan: 0)
            .orderBy('rating', descending: true)
            .orderBy('ratedAt', descending: true)
            .get();
        
        debugPrint('Found ${querySnapshot.docs.length} reviews');
        
        // If we have actual reviews, calculate the distribution
        if (querySnapshot.docs.isNotEmpty) {
          for (final doc in querySnapshot.docs) {
            final data = doc.data();
            final ratingValue = data['rating'] as num;
            final index = (ratingValue.round() - 1).clamp(0, 4);
            ratingDistribution[4 - index] += 1; // Convert to index (5 stars = index 0)
            
            // Log each review rating for debugging
            debugPrint('Review rating: ${ratingValue.toString()}');
          }
        }
        
        // Create a cache to avoid repeated homeowner lookups
        Map<String, Map<String, dynamic>> homeownerCache = {};
        
        // Process each review
        final reviews = await Future.wait(querySnapshot.docs.map((doc) async {
          final data = doc.data();
          
          // Log raw data for debugging
          debugPrint('Review data: ${data.toString()}');
          
          // Get customer/homeowner name
          String customerName = data['customerName'] ?? data['homeownerName'] ?? 'Homeowner';
          String customerImage = '';
          
          // Try to find customer image in the booking data
          final possibleImageFields = [
            'customerImage', 'homeownerImage', 'customerProfileImage', 
            'homeownerProfileImage', 'profileImage', 'photoURL'
          ];
          
          for (final field in possibleImageFields) {
            if (data.containsKey(field) && 
                data[field] != null && 
                data[field].toString().isNotEmpty) {
              customerImage = data[field];
              break;
            }
          }
          
          // Try to get homeowner details if we have an ID and don't have a name yet
          final homeownerId = data['homeownerId'] ?? data['customerId'] ?? data['userId'];
          
          if (homeownerId != null) {
            // Check cache first to avoid duplicate lookups
            if (homeownerCache.containsKey(homeownerId)) {
              final cachedData = homeownerCache[homeownerId]!;
              
              if (customerName == 'Homeowner' && cachedData.containsKey('name')) {
                customerName = cachedData['name'];
              }
              
              if (customerImage.isEmpty && cachedData.containsKey('image')) {
                customerImage = cachedData['image'];
              }
            } else {
              // Not in cache, need to fetch
              try {
                final homeownerDoc = await _firestore
                    .collection('homeowners')
                    .doc(homeownerId)
                    .get();
                
                if (homeownerDoc.exists) {
                  final homeownerData = homeownerDoc.data() ?? {};
                  
                  // Try to get name from personal info
                  if (homeownerData.containsKey('personalInfo')) {
                    final personalInfo = homeownerData['personalInfo'] as Map<String, dynamic>?;
                    
                    if (personalInfo != null && personalInfo.containsKey('fullName')) {
                      customerName = personalInfo['fullName'];
                    }
                  }
                  
                  // Get profile image if available
                  if (homeownerData.containsKey('profileImage')) {
                    customerImage = homeownerData['profileImage'];
                  } else if (homeownerData.containsKey('profileImageUrl')) {
                    customerImage = homeownerData['profileImageUrl'];
                  }
                  
                  // Add to cache
                  homeownerCache[homeownerId] = {
                    'name': customerName,
                    'image': customerImage,
                  };
                }
              } catch (e) {
                debugPrint('Error fetching homeowner data: $e');
              }
            }
          }
          
          // Get timestamp with fallbacks
          final timestamp = data['ratedAt'] ?? 
                          data['updatedAt'] ?? 
                          data['completedAt'] ?? 
                          data['createdAt'] ?? 
                          Timestamp.now();
          
          // Format the review data
          final reviewData = {
            'id': doc.id,
            'customerName': customerName,
            'customerImage': customerImage,
            'rating': data['rating'] ?? 0,
            'comment': data['ratingComment'] ?? '',
            'jobType': data['jobType'] ?? data['serviceType'] ?? 'Service',
            'date': timestamp,
            'bookingId': doc.id,
          };
          
          // Log processed review data
          debugPrint('Processed review: ${reviewData.toString()}');
          
          return reviewData;
        }));
        
        // For distribution - if we don't have actual reviews but have totalRatings,
        // create placeholder distribution based on average rating
        if (querySnapshot.docs.isEmpty && totalRatings > 0) {
          // Estimate distribution based on average rating
          final mainCategory = (averageRating.round() - 1).clamp(0, 4);
          final secondaryCategory = mainCategory > 0 ? mainCategory - 1 : mainCategory + 1;
          
          // Assign 60% to main category, 30% to secondary, 10% spread across others
          ratingDistribution[4 - mainCategory] = (totalRatings * 0.6).round();
          ratingDistribution[4 - secondaryCategory.clamp(0, 4)] = (totalRatings * 0.3).round();
          
          // Distribute remaining
          int assigned = ratingDistribution.fold(0, (previousSum, ratingCount) => previousSum + ratingCount);
          int remaining = totalRatings - assigned;
          if (remaining > 0) {
            for (int i = 0; i < 5 && remaining > 0; i++) {
              if (i != (4 - mainCategory) && i != (4 - secondaryCategory.clamp(0, 4))) {
                ratingDistribution[i] += 1;
                remaining--;
              }
            }
          }
        }
        
        // Log final data
        debugPrint('Final rating distribution: $ratingDistribution');
        debugPrint('Number of reviews loaded: ${reviews.length}');
        
        setState(() {
          _reviews = reviews;
          _ratingStats = {
            'average': averageRating,
            'total': totalRatings,
            'distribution': ratingDistribution,
          };
          _isLoading = false;
        });
      } else {
        debugPrint('Provider document not found');
        setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint('Error loading reviews: $e');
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
        title: Text(
          'Reviews & Ratings',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.back(),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color.fromARGB(255, 255, 255, 255),
          unselectedLabelColor: const Color.fromARGB(255, 255, 255, 255),
          indicatorColor: const Color(0xFF003B73),
          indicatorWeight: 3,
          labelStyle: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          tabs: const [
            Tab(text: 'Overview'),
            Tab(text: 'All Reviews'),
          ],
        ),
      ),
      body: _isLoading
          ? _buildLoadingState()
          : TabBarView(
              controller: _tabController,
              children: [
                _buildOverviewTab(),
                _buildAllReviewsTab(),
              ],
            ),
    );
  }
  
  Widget _buildLoadingState() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[300]!,
      highlightColor: Colors.grey[100]!,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Rating summary shimmer
            Container(
              height: 160,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            const SizedBox(height: 24),
            // Rating distribution shimmer
            Container(
              height: 200,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            const SizedBox(height: 24),
            // Review items shimmer
            ...List.generate(3, (index) => 
              Container(
                height: 120,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildOverviewTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Rating summary card
          _buildRatingSummaryCard(),
          const SizedBox(height: 24),
          
          // Rating distribution card
          _buildRatingDistributionCard(),
          const SizedBox(height: 24),
          
          // Recent reviews
          if (_reviews.isNotEmpty) ...[
            Text(
              'Recent Reviews',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 16),
            ...List.generate(
              _reviews.length > 3 ? 3 : _reviews.length, 
              (index) => _buildReviewCard(_reviews[index]),
            ),
            if (_reviews.length > 3)
              Center(
                child: TextButton(
                  onPressed: () {
                    _tabController.animateTo(1); // Switch to All Reviews tab
                  },
                  child: Text(
                    'View All Reviews',
                    style: GoogleFonts.poppins(
                      color: const Color(0xFF003B73),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
          ] else ...[
            _buildNoReviewsMessage(),
          ],
        ],
      ),
    );
  }
  
  Widget _buildAllReviewsTab() {
    return _reviews.isEmpty
        ? _buildNoReviewsMessage()
        : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _reviews.length,
            itemBuilder: (context, index) => _buildReviewCard(_reviews[index]),
          );
  }
  
  Widget _buildRatingSummaryCard() {
    return Container(
      padding: const EdgeInsets.all(20),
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
        children: [
          // Replaced Row with more flexible layout
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 24,
            runSpacing: 16,
            children: [
              Column(
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        _ratingStats['average'].toStringAsFixed(1),
                        style: GoogleFonts.poppins(
                          fontSize: 48,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF003B73),
                        ),
                      ),
                      Text(
                        '/5',
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Based on ${_ratingStats['total']} review${_ratingStats['total'] != 1 ? 's' : ''}',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < 5; i++)
                    Icon(
                      Icons.star,
                      color: i < _ratingStats['average'].floor()
                          ? Colors.amber
                          : i < _ratingStats['average'] 
                              ? Colors.amber
                              : Colors.grey[300],
                      size: 24,
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildRatingDescription(_ratingStats['average']),
        ],
      ),
    );
  }
  
  Widget _buildRatingDescription(double rating) {
    String description;
    Color color;
    IconData icon;
    
    if (rating >= 4.5) {
      description = 'Excellent';
      color = Colors.green;
      icon = Icons.sentiment_very_satisfied;
    } else if (rating >= 4.0) {
      description = 'Very Good';
      color = Colors.green[700]!;
      icon = Icons.sentiment_satisfied;
    } else if (rating >= 3.0) {
      description = 'Good';
      color = Colors.amber[700]!;
      icon = Icons.sentiment_neutral;
    } else if (rating >= 2.0) {
      description = 'Fair';
      color = Colors.orange;
      icon = Icons.sentiment_dissatisfied;
    } else {
      description = 'Poor';
      color = Colors.red;
      icon = Icons.sentiment_very_dissatisfied;
    }
    
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 8),
          Text(
            description,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildRatingDistributionCard() {
    final distribution = _ratingStats['distribution'] as List<int>;
    final total = distribution.fold<int>(0, (previousSum, ratingCount) => previousSum + ratingCount);
    
    return Container(
      padding: const EdgeInsets.all(20),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Rating Distribution',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 16),
          ...List.generate(5, (index) {
            final starCount = 5 - index;
            final count = distribution[index];
            final percent = total > 0 ? count / total : 0.0;
            
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 30,
                    child: Text(
                      '$starCount★',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: Colors.amber[700],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: LinearPercentIndicator(
                      lineHeight: 16.0,
                      percent: percent,
                      backgroundColor: Colors.grey[200],
                      progressColor: _getStarColor(starCount),
                      barRadius: const Radius.circular(8),
                      padding: EdgeInsets.zero,
                      animation: true,
                      animationDuration: 1000,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 30,
                    child: Text(
                      count.toString(),
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                      textAlign: TextAlign.right,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
  
  Widget _buildReviewCard(Map<String, dynamic> review) {
    final Timestamp timestamp = review['date'] as Timestamp;
    final String timeAgo = timeago.format(timestamp.toDate());
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Customer avatar
              CircleAvatar(
                radius: 20,
                backgroundColor: Colors.grey[200],
                backgroundImage: review['customerImage'] != null && 
                                review['customerImage'].toString().isNotEmpty
                    ? NetworkImage(review['customerImage'])
                    : null,
                child: review['customerImage'] == null || 
                       review['customerImage'].toString().isEmpty
                    ? Icon(Icons.person, color: Colors.grey[500])
                    : null,
              ),
              const SizedBox(width: 12),
              
              // Customer name and timestamp
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review['customerName'] ?? 'Customer',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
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
              
              // Service type badge
              if (review['jobType'] != null && review['jobType'].toString().isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF003B73).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    review['jobType'].toString(),
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: const Color(0xFF003B73),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ),
          
          // Rating stars
          const SizedBox(height: 12),
          Row(
            children: [
              ...List.generate(5, (index) => 
                Icon(
                  index < (review['rating'] as num).round() 
                      ? Icons.star 
                      : Icons.star_border,
                  color: Colors.amber,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _getRatingText((review['rating'] as num).toDouble()),
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: _getRatingColor((review['rating'] as num).toDouble()),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
          
          // Review comment
          if (review['comment'] != null && 
              review['comment'].toString().trim().isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[200]!),
              ),
              child: Text(
                review['comment'].toString(),
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.grey[800],
                  height: 1.5,
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            Text(
              'No comment provided',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontStyle: FontStyle.italic,
                color: Colors.grey[500],
              ),
            ),
          ],
        ],
      ),
    );
  }
  
  Widget _buildNoReviewsMessage() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.star_border_rounded,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'No Reviews Yet',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'When you start receiving reviews from customers, they will appear here.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[600],
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: () {
                Get.back();
              },
              icon: const Icon(Icons.arrow_back),
              label: const Text('Back to Profile'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF003B73),
                side: const BorderSide(color: Color(0xFF003B73)),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Color _getStarColor(int stars) {
    switch (stars) {
      case 5:
        return Colors.green;
      case 4:
        return Colors.lightGreen;
      case 3:
        return Colors.amber;
      case 2:
        return Colors.orange;
      case 1:
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
  
  String _getRatingText(double rating) {
    if (rating >= 4.5) {
      return 'Excellent';
    } else if (rating >= 4.0) {
      return 'Very Good';
    } else if (rating >= 3.0) {
      return 'Good';
    } else if (rating >= 2.0) {
      return 'Fair';
    } else {
      return 'Poor';
    }
  }
  
  Color _getRatingColor(double rating) {
    if (rating >= 4.5) {
      return Colors.green;
    } else if (rating >= 4.0) {
      return Colors.green[700]!;
    } else if (rating >= 3.0) {
      return Colors.amber[700]!;
    } else if (rating >= 2.0) {
      return Colors.orange;
    } else {
      return Colors.red;
    }
  }
} 