import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';
import 'home_dashboard.dart';

class BookingConfirmationScreen extends StatelessWidget {
  final String serviceNumber;
  final String providerName;
  final String serviceType;
  final String serviceAddress;
  final String serviceDate;
  final String price;

  const BookingConfirmationScreen({
    super.key,
    required this.serviceNumber,
    required this.providerName,
    required this.serviceType,
    required this.serviceAddress,
    required this.serviceDate,
    required this.price,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF003B73),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top section with checkmark
            Expanded(
              flex: 2,
              child: Center(
                child: SizedBox(
                  width: 180,
                  height: 180,
                  child: Lottie.network(
                    'https://assets10.lottiefiles.com/packages/lf20_s2lryxtd.json',
                    repeat: false,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        width: 150,
                        height: 150,
                        decoration: BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.greenAccent,
                            width: 5,
                          ),
                        ),
                        child: const Center(
                          child: Icon(
                            Icons.check,
                            color: Colors.white,
                            size: 100,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
            
            // Bottom white card with booking details
            Expanded(
              flex: 5,
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(24),
                    topRight: Radius.circular(24),
                  ),
                ),
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Booking Details',
                          style: GoogleFonts.poppins(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF003B73),
                          ),
                        ),
                        const SizedBox(height: 24),
                        
                        // Service type
                        _buildDetailRow(
                          icon: Icons.handyman,
                          title: 'Service',
                          value: serviceType,
                        ),
                        
                        const Divider(height: 24),
                        
                        // Provider
                        _buildDetailRow(
                          icon: Icons.person,
                          title: 'Provider',
                          value: providerName,
                        ),
                        
                        const Divider(height: 24),
                        
                        // Address
                        _buildDetailRow(
                          icon: Icons.location_on_outlined,
                          title: 'Address',
                          value: serviceAddress,
                        ),
                        
                        const Divider(height: 24),
                        
                        // Date & Time
                        _buildDetailRow(
                          icon: Icons.calendar_today,
                          title: 'Schedule',
                          value: serviceDate,
                        ),
                        
                        const Divider(height: 24),
                        
                        // Price
                        _buildDetailRow(
                          icon: Icons.payments_outlined,
                          title: 'Price',
                          value: price,
                          valueColor: const Color(0xFF003B73),
                          valueFontWeight: FontWeight.w600,
                        ),
                        
                        const SizedBox(height: 40),
                        
                        // Back to home button
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.of(context).pushAndRemoveUntil(
                                MaterialPageRoute(
                                  builder: (context) => const HomeDashboard(),
                                ),
                                (route) => false,
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF003B73),
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              'Back to Home',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        
                        const SizedBox(height: 16),
                        
                        // View bookings button
                        SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.of(context).pushAndRemoveUntil(
                                MaterialPageRoute(
                                  builder: (context) => const HomeDashboard(initialIndex: 1),
                                ),
                                (route) => false,
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF003B73),
                              side: const BorderSide(color: Color(0xFF003B73)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            child: Text(
                              'View My Bookings',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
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
  
  Widget _buildDetailRow({
    required IconData icon,
    required String title,
    required String value,
    Color? valueColor,
    FontWeight? valueFontWeight,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: Colors.grey[200],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Icon(
              icon,
              color: const Color(0xFF003B73),
              size: 24,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey[600],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  color: valueColor ?? Colors.black87,
                  fontWeight: valueFontWeight ?? FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
} 