import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:unicons/unicons.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../widgets/booking_rating_dialog_helper.dart';

class BookingHistoryScreen extends StatefulWidget {
  const BookingHistoryScreen({super.key});

  @override
  State<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends State<BookingHistoryScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = true;
  List<Map<String, dynamic>> _allBookings = [];
  List<Map<String, dynamic>> _reviewedBookings = [];
  List<Map<String, dynamic>> _toReviewBookings = [];
  final Map<String, Map<String, dynamic>> _serviceIcons = {};

  @override
  void initState() {
    super.initState();
    _loadServiceIcons();
    _loadCompletedBookings();
  }

  Future<void> _loadServiceIcons() async {
    try {
      final servicesSnapshot = await _firestore.collection('services').get();

      for (var doc in servicesSnapshot.docs) {
        final data = doc.data();
        final serviceName = data['name']?.toString().toLowerCase() ?? '';
        if (serviceName.isNotEmpty) {
          _serviceIcons[serviceName] = {
            'icon': data['icon'] ?? '',
            'iconBgColor': data['iconBgColor'] ?? '#3b82f6',
          };
        }
      }
    } catch (e) {
      debugPrint('Error loading service icons: $e');
    }
  }

  Future<void> _loadCompletedBookings() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final currentUser = _auth.currentUser;
      if (currentUser == null) {
        throw Exception('No authenticated user found');
      }

      final bookingsSnapshot = await _firestore
          .collection('bookings')
          .where('homeownerId', isEqualTo: currentUser.uid)
          .where('status', isEqualTo: 'Completed')
          .orderBy('completedAt', descending: true)
          .get();

      final bookings = bookingsSnapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'jobType': data['jobType'] ?? 'Service',
          'workerName': data['worker']?['name'] ?? 'Worker',
          'workerImage': data['worker']?['profileImage'] ?? '',
          'price': data['price'] ?? 'P0',
          'date': data['date'] ?? 'No date specified',
          'completedAt': data['completedAt'] as Timestamp?,
          'referenceNumber': data['referenceNumber'] ?? 'HM-00000000',
          'rating': data['rating'],
          'address': data['address'] ?? 'No address specified',
          'description': data['description'] ?? 'No description available',
        };
      }).toList();

      setState(() {
        _allBookings = bookings;
        _reviewedBookings =
            bookings.where((b) => b['rating'] != null).toList();
        _toReviewBookings =
            bookings.where((b) => b['rating'] == null).toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteBooking(String bookingId) async {
    try {
      await _firestore.collection('bookings').doc(bookingId).delete();
      setState(() {
        _allBookings.removeWhere((booking) => booking['id'] == bookingId);
        _reviewedBookings.removeWhere((booking) => booking['id'] == bookingId);
        _toReviewBookings.removeWhere((booking) => booking['id'] == bookingId);
      });
      Fluttertoast.showToast(
        msg: 'Booking history deleted successfully',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.green,
        textColor: Colors.white,
      );
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Failed to delete booking history',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
  }

  void _showBookingDetails(Map<String, dynamic> booking) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        child: Column(
          children: [
            // Enhanced handle bar
            Container(
              margin: const EdgeInsets.only(top: 16),
              width: 50,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            // Header section
            Container(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: _buildServiceIcon(booking['jobType'],
                            size: 64, iconSize: 32),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              booking['jobType'],
                              style: GoogleFonts.poppins(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF1E1E1E),
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF003B73)
                                    .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                booking['price'],
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  color: const Color(0xFF003B73),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  // Status badge
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.green[200]!,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          UniconsLine.check_circle,
                          size: 16,
                          color: Colors.green[600],
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Service Completed',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            color: Colors.green[600],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildDetailSection(
                      'Skilled Worker',
                      booking['workerName'],
                      UniconsLine.user,
                    ),
                    _buildDetailSection(
                      'Reference Number',
                      booking['referenceNumber'],
                      UniconsLine.receipt,
                    ),
                    _buildDetailSection(
                      'Service Date',
                      DateFormat('MMM dd, yyyy \'at\' hh:mm a').format(
                          (booking['completedAt'] as Timestamp).toDate()),
                      UniconsLine.calendar_alt,
                    ),
                    _buildDetailSection(
                      'Service Location',
                      booking['address'],
                      UniconsLine.location_point,
                    ),
                    if (booking['description'].toString().isNotEmpty)
                      _buildDetailSection(
                        'Description',
                        booking['description'],
                        UniconsLine.notes,
                      ),
                    if (booking['rating'] != null)
                      _buildDetailSection(
                        'Your Rating',
                        '${booking['rating'].toStringAsFixed(1)} / 5.0',
                        UniconsLine.star,
                      ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailSection(String title, String content, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.grey[200]!,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF003B73).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  size: 16,
                  color: const Color(0xFF003B73),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey[700],
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            content,
            style: GoogleFonts.poppins(
              fontSize: 15,
              color: const Color(0xFF1E1E1E),
              fontWeight: FontWeight.w500,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirmation(String bookingId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Delete Booking History',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          'Are you sure you want to delete this booking history? This action cannot be undone.',
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(
                color: Colors.grey[600],
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteBooking(bookingId);
            },
            child: Text(
              'Delete',
              style: GoogleFonts.poppins(
                color: Colors.red,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingCard(Map<String, dynamic> booking) {
    String formattedDate = '';
    if (booking['completedAt'] != null) {
      final completedAt = (booking['completedAt'] as Timestamp).toDate();
      formattedDate =
          DateFormat('MMM dd, yyyy \'at\' hh:mm a').format(completedAt);
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (booking['rating'] == null) {
              BookingRatingDialogHelper.showRatingDialog(context, booking['id'],
                  onSuccess: _loadCompletedBookings);
            } else {
              _showBookingDetails(booking);
            }
          },
          onLongPress: () => _showDeleteConfirmation(booking['id']),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.grey.withValues(alpha: 0.1),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                  spreadRadius: 0,
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Service Icon with enhanced styling
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: _buildServiceIcon(booking['jobType'],
                      size: 56, iconSize: 28),
                ),
                const SizedBox(width: 16),

                // Booking Details with improved layout
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Service Type and Price Row
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              booking['jobType'],
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1E1E1E),
                                height: 1.2,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: const Color(0xFF003B73)
                                  .withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              booking['price'],
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF003B73),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Reference Number and Status Row
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Ref: ${booking['referenceNumber']}',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (booking['rating'] == null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.amber[50],
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: Colors.amber[200]!,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    UniconsLine.star,
                                    size: 12,
                                    color: Colors.amber[700],
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'To Review',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      color: Colors.amber[700],
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.green[50],
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: Colors.green[200]!,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    UniconsLine.check_circle,
                                    size: 12,
                                    color: Colors.green[600],
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Completed',
                                    style: GoogleFonts.poppins(
                                      fontSize: 11,
                                      color: Colors.green[600],
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Date with icon
                      Row(
                        children: [
                          Icon(
                            UniconsLine.calendar_alt,
                            size: 14,
                            color: Colors.grey[500],
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              formattedDate,
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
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
      ),
    );
  }

  Widget _buildServiceIcon(String jobType,
      {double size = 48, double iconSize = 24}) {
    final iconData = _getServiceIconData(jobType);
    final iconUrl = iconData['icon'] ?? '';
    final iconBgColor = iconData['iconBgColor'] ?? '#3b82f6';

    // Check if we have a valid icon URL
    bool isNetworkImage = iconUrl.isNotEmpty &&
        (iconUrl.startsWith('http://') || iconUrl.startsWith('https://'));

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: _parseColor(iconBgColor).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: isNetworkImage
          ? ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: CachedNetworkImage(
                imageUrl: iconUrl,
                fit: BoxFit.cover,
                placeholder: (context, url) => Shimmer.fromColors(
                  baseColor: Colors.grey[300]!,
                  highlightColor: Colors.grey[100]!,
                  child: Container(color: Colors.white),
                ),
                errorWidget: (context, url, error) {
                  return Icon(
                    _getServiceIcon(jobType),
                    color: _parseColor(iconBgColor),
                    size: iconSize,
                  );
                },
              ),
            )
          : Icon(
              _getServiceIcon(jobType),
              color: _parseColor(iconBgColor),
              size: iconSize,
            ),
    );
  }

  Map<String, dynamic> _getServiceIconData(String jobType) {
    final serviceName = jobType.toLowerCase();

    // Try to find exact match first
    if (_serviceIcons.containsKey(serviceName)) {
      return _serviceIcons[serviceName]!;
    }

    // Try to find partial match
    for (String key in _serviceIcons.keys) {
      if (serviceName.contains(key) || key.contains(serviceName)) {
        return _serviceIcons[key]!;
      }
    }

    // Return default if no match found
    return {
      'icon': '',
      'iconBgColor': '#3b82f6',
    };
  }

  Color _parseColor(String colorString) {
    try {
      // Remove # if present
      String cleanColor = colorString.replaceAll('#', '');

      // Add alpha if not present (make it 6 characters)
      if (cleanColor.length == 6) {
        cleanColor = 'FF$cleanColor';
      }

      return Color(int.parse(cleanColor, radix: 16));
    } catch (e) {
      return const Color(0xFF3b82f6); // Default blue color
    }
  }

  IconData _getServiceIcon(String jobType) {
    final type = jobType.toLowerCase();
    if (type.contains('plumb')) return UniconsLine.wrench;
    if (type.contains('electric')) return UniconsLine.plug;
    if (type.contains('clean')) return UniconsLine.brush_alt;
    if (type.contains('paint')) return UniconsLine.paint_tool;
    if (type.contains('repair')) return UniconsLine.wrench;
    if (type.contains('garden') || type.contains('lawn')) {
      return UniconsLine.trees;
    }
    if (type.contains('pest')) return UniconsLine.bug;
    if (type.contains('lock')) return UniconsLine.lock;
    if (type.contains('roof')) return UniconsLine.home;
    if (type.contains('construct')) return UniconsLine.constructor;
    if (type.contains('air') || type.contains('hvac')) return UniconsLine.wind;
    return UniconsLine.wrench;
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: const Color(0xFF003B73),
          elevation: 0,
          title: Text(
            'Booking History',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
          leading: IconButton(
            icon: const Icon(UniconsLine.angle_left_b, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          bottom: TabBar(
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white.withValues(alpha: 0.7),
            labelStyle: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
            unselectedLabelStyle: GoogleFonts.poppins(
              fontWeight: FontWeight.w400,
              fontSize: 14,
            ),
            tabs: const [
              Tab(text: 'History'),
              Tab(text: 'To Review'),
            ],
          ),
        ),
        body: _isLoading
            ? _buildLoadingState()
            : TabBarView(
                children: [
                  // History Tab
                  RefreshIndicator(
                    onRefresh: _loadCompletedBookings,
                    color: const Color(0xFF003B73),
                    child: _allBookings.isEmpty
                        ? _buildEmptyState()
                        : ListView.builder(
                            padding: const EdgeInsets.only(top: 8, bottom: 20),
                            itemCount: _allBookings.length,
                            itemBuilder: (context, index) {
                              return _buildBookingCard(_allBookings[index]);
                            },
                          ),
                  ),
                  // To Review Tab
                  RefreshIndicator(
                    onRefresh: _loadCompletedBookings,
                    color: const Color(0xFF003B73),
                    child: _toReviewBookings.isEmpty
                        ? _buildEmptyToReviewState()
                        : ListView.builder(
                            padding: const EdgeInsets.only(top: 8, bottom: 20),
                            itemCount: _toReviewBookings.length,
                            itemBuilder: (context, index) {
                              return _buildBookingCard(_toReviewBookings[index]);
                            },
                          ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 5,
      itemBuilder: (context, index) {
        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Column(
              children: [
                Container(
                  height: 50,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(12),
                      topRight: Radius.circular(12),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 120,
                              height: 20,
                              color: Colors.white,
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: 160,
                              height: 16,
                              color: Colors.white,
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
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  padding: const EdgeInsets.all(32),
                  constraints: const BoxConstraints(maxWidth: 320),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 20,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: const Color(0xFF003B73).withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          UniconsLine.history,
                          size: 48,
                          color: const Color(0xFF003B73),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'No Booking History',
                        style: GoogleFonts.poppins(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E1E1E),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'You have no completed service bookings yet. They will appear here once services are completed.',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          color: Colors.grey[600],
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF003B73).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              UniconsLine.info_circle,
                              size: 16,
                              color: const Color(0xFF003B73),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Pull down to refresh',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: const Color(0xFF003B73),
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
            ),
          ),
        );
      },
    );
  }
  Widget _buildEmptyToReviewState() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Container(
                  padding: const EdgeInsets.all(32),
                  constraints: const BoxConstraints(maxWidth: 320),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 20,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          UniconsLine.star,
                          size: 48,
                          color: Colors.amber[700],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'No Pending Reviews',
                        style: GoogleFonts.poppins(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1E1E1E),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'You have no completed bookings waiting for a review. Great job staying up to date!',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          color: Colors.grey[600],
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF003B73).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              UniconsLine.info_circle,
                              size: 16,
                              color: const Color(0xFF003B73),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Pull down to refresh',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: const Color(0xFF003B73),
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
            ),
          ),
        );
      },
    );
  }
}

