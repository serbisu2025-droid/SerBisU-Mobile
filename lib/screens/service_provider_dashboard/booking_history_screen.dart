import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import 'package:unicons/unicons.dart';
import 'package:get_x/get.dart';

class SPBookingHistoryScreen extends StatefulWidget {
  const SPBookingHistoryScreen({super.key});

  @override
  State<SPBookingHistoryScreen> createState() => _SPBookingHistoryScreenState();
}

class _SPBookingHistoryScreenState extends State<SPBookingHistoryScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  bool _isLoading = true;
  List<Map<String, dynamic>> _completedBookings = [];
  final formatter = NumberFormat.currency(locale: 'en_PH', symbol: 'P', decimalDigits: 2);
  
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
          .where('providerId', isEqualTo: currentUser.uid)
          .where('status', isEqualTo: 'Completed')
          .orderBy('completedAt', descending: true)
          .get();
      
      final bookings = bookingsSnapshot.docs.map((doc) {
        final data = doc.data();
        // Format price properly
        String priceStr = data['price']?.toString().replaceAll('₱', '').replaceAll('P', '') ?? '0.00';
        double price = double.tryParse(priceStr) ?? 0.0;
        
        return {
          'id': doc.id,
          'customerName': data['customerName'] ?? 'Customer',
          'customerId': data['customerId'] ?? data['homeownerId'],
          'customerImage': data['customerImage'],
          'jobType': data['jobType'] ?? 'Service',
          'address': data['address'] ?? 'No address provided',
          'date': data['date'] ?? 'No date specified',
          'price': price,
          'completedAt': data['completedAt'] as Timestamp?,
          'referenceNumber': data['referenceNumber'] ?? 'HM-00000000',
          'rating': data['rating'],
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
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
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
          'Booking History',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.back(),
        ),
      ),
      body: _isLoading
          ? _buildLoadingState()
          : _completedBookings.isEmpty
              ? _buildEmptyState()
              : _buildBookingList(),
    );
  }
  
  Widget _buildLoadingState() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Shimmer.fromColors(
        baseColor: Colors.grey[300]!,
        highlightColor: Colors.grey[100]!,
        child: ListView.builder(
          itemCount: 5,
          itemBuilder: (context, index) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: Container(
                height: 80,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
  
  Widget _buildEmptyState() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(24),
        margin: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 15,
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
              child: const Icon(
                UniconsLine.history,
                size: 48,
                color: Color(0xFF003B73),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'No Completed Jobs',
              style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF003B73),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Your completed jobs will appear here once services are completed and verified.',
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
  
  Widget _buildBookingList() {
    return RefreshIndicator(
      onRefresh: _loadCompletedBookings,
      color: const Color(0xFF003B73),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _completedBookings.length,
        itemBuilder: (context, index) {
          final booking = _completedBookings[index];
          return _buildBookingCard(booking);
        },
      ),
    );
  }
  
  Widget _buildBookingCard(Map<String, dynamic> booking) {
    // Format the completion date
    String formattedDate = 'Completed';
    if (booking['completedAt'] != null) {
      final completedAt = (booking['completedAt'] as Timestamp).toDate();
      formattedDate = DateFormat('MMM d, y').format(completedAt);
    }
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        title: Row(
          children: [
            Icon(
              Icons.calendar_today_rounded,
              size: 16,
              color: Colors.grey[700],
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                formattedDate,
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: Colors.black87,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            children: [
              Icon(
                Icons.confirmation_number_outlined,
                size: 16,
                color: Colors.grey[700],
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  booking['referenceNumber'],
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: Colors.grey[700],
                    letterSpacing: 0.3,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        trailing: SizedBox(
          height: 36,
          child: ElevatedButton(
            onPressed: () {
              _showBookingDetails(booking);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF003B73),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
              elevation: 0,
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
      ),
    );
  }
  
  void _showBookingDetails(Map<String, dynamic> booking) {
    // Format price
    String formattedPrice = formatter.format(booking['price']);
    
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
              margin: const EdgeInsets.only(top: 10),
              width: 40,
              height: 5,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                'Booking Details',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF003B73),
                ),
              ),
            ),
            Divider(height: 1, color: Colors.grey[200]),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Reference number
                    _buildDetailItem(
                      'Reference Number',
                      booking['referenceNumber'],
                      Icons.confirmation_number_outlined,
                    ),
                    const SizedBox(height: 16),
                    
                    // Customer info
                    _buildDetailItem(
                      'Customer',
                      booking['customerName'],
                      Icons.person_outline,
                    ),
                    const SizedBox(height: 16),
                    
                    // Service type
                    _buildDetailItem(
                      'Service Type',
                      booking['jobType'],
                      Icons.home_repair_service_outlined,
                    ),
                    const SizedBox(height: 16),
                    
                    // Date
                    _buildDetailItem(
                      'Service Date',
                      booking['date'],
                      Icons.event_outlined,
                    ),
                    const SizedBox(height: 16),
                    
                    // Service address
                    _buildDetailItem(
                      'Service Address',
                      booking['address'],
                      Icons.location_on_outlined,
                    ),
                    const SizedBox(height: 16),
                    
                    // Price
                    _buildDetailItem(
                      'Price',
                      formattedPrice,
                      Icons.payments_outlined,
                    ),
                    
                    // Rating row if available
                    if (booking['rating'] != null) ...[
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              color: Colors.amber,
                              size: 24,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Customer Rating',
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                      color: Colors.grey[800],
                                    ),
                                  ),
                                  Text(
                                    '${booking['rating'].toStringAsFixed(1)}/5',
                                    style: GoogleFonts.poppins(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.amber[800],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Divider(height: 1, color: Colors.grey[200]),
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Get.back(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF003B73),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    'Close',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildDetailItem(String label, String value, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: const Color(0xFF003B73).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            size: 20,
            color: const Color(0xFF003B73),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
} 