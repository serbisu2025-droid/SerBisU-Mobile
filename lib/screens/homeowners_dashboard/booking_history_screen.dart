import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:unicons/unicons.dart';

class BookingHistoryScreen extends StatefulWidget {
  const BookingHistoryScreen({super.key});

  @override
  State<BookingHistoryScreen> createState() => _BookingHistoryScreenState();
}

class _BookingHistoryScreenState extends State<BookingHistoryScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = true;
  List<Map<String, dynamic>> _completedBookings = [];
  
  @override
  void initState() {
    super.initState();
    _loadCompletedBookings();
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
          'providerName': data['provider']?['name'] ?? 'Provider',
          'providerImage': data['provider']?['profileImage'] ?? '',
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
        _completedBookings = bookings;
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
        _completedBookings.removeWhere((booking) => booking['id'] == bookingId);
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Booking history deleted successfully',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to delete booking history',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showBookingDetails(Map<String, dynamic> booking) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: Column(
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                                color: const Color(0xFF003B73).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            _getServiceIcon(booking['jobType']),
                            color: const Color(0xFF003B73),
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                booking['jobType'],
                                style: GoogleFonts.poppins(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF1E1E1E),
                                ),
                              ),
                              Text(
                                booking['price'],
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  color: const Color(0xFF003B73),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _buildDetailSection(
                      'Service Provider',
                      booking['providerName'],
                      UniconsLine.user,
                    ),
                    _buildDetailSection(
                      'Reference Number',
                      booking['referenceNumber'],
                      UniconsLine.receipt,
                    ),
                    _buildDetailSection(
                      'Service Date',
                      DateFormat('MMM dd, yyyy \'at\' hh:mm a')
                          .format((booking['completedAt'] as Timestamp).toDate()),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 16,
                color: Colors.grey[600],
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            content,
            style: GoogleFonts.poppins(
              fontSize: 15,
              color: const Color(0xFF1E1E1E),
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
      formattedDate = DateFormat('dd MMM yyyy \'•\' hh:mm a').format(completedAt);
    }
    
    return InkWell(
      onTap: () => _showBookingDetails(booking),
      onLongPress: () => _showDeleteConfirmation(booking['id']),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Service Icon
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: const Color(0xFF003B73).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _getServiceIcon(booking['jobType']),
                color: const Color(0xFF003B73),
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            
            // Booking Details
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Service Type
                      Expanded(
                        child: Text(
                          booking['jobType'],
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFF1E1E1E),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Amount
                      Text(
                        booking['price'],
                        style: GoogleFonts.poppins(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF1E1E1E),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      // Reference Number
                      Expanded(
                        child: Text(
                          'Ref: ${booking['referenceNumber']}',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: Colors.grey[600],
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      // Status
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.green[50],
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'completed',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.green[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  // Date
                  Text(
                    formattedDate,
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  IconData _getServiceIcon(String jobType) {
    final type = jobType.toLowerCase();
    if (type.contains('plumb')) return UniconsLine.wrench;
    if (type.contains('electric')) return UniconsLine.plug;
    if (type.contains('clean')) return UniconsLine.brush_alt;
    if (type.contains('paint')) return UniconsLine.paint_tool;
    if (type.contains('repair')) return UniconsLine.wrench;
    if (type.contains('garden') || type.contains('lawn')) return UniconsLine.trees;
    if (type.contains('pest')) return UniconsLine.bug;
    if (type.contains('lock')) return UniconsLine.lock;
    if (type.contains('roof')) return UniconsLine.home;
    if (type.contains('construct')) return UniconsLine.constructor;
    if (type.contains('air') || type.contains('hvac')) return UniconsLine.wind;
    return UniconsLine.wrench;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'Booking History',
          style: GoogleFonts.poppins(
            color: const Color(0xFF003B73),
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: IconButton(
          icon: const Icon(UniconsLine.angle_left_b, color: Color(0xFF1E1E1E)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? _buildLoadingState()
          : _completedBookings.isEmpty
              ? _buildEmptyState()
              : ListView.separated(
                  itemCount: _completedBookings.length,
                  separatorBuilder: (context, index) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    return _buildBookingCard(_completedBookings[index]);
                  },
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
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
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
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF1E1E1E),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              'You have no completed service bookings yet. They will appear here once services are completed.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[600],
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
} 