import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fluttertoast/fluttertoast.dart';

class ServiceDetailsScreen extends StatelessWidget {
  final String serviceName;
  final String iconPath;
  final bool isNetworkImage;
  final String? serviceId;
  final String? description;

  const ServiceDetailsScreen({
    super.key,
    required this.serviceName,
    required this.iconPath,
    this.isNetworkImage = false,
    this.serviceId,
    this.description,
  });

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
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          serviceName,
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Service header with icon
                  Container(
                width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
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
                    // Service icon
                        Container(
                      width: 80,
                      height: 80,
                          decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: _buildServiceIcon(),
                    ),
                    const SizedBox(height: 16),
                    // Service name
                              Text(
                      serviceName,
                                style: GoogleFonts.poppins(
                        fontSize: 24,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                      textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Service providers section
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Service Providers',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
              ),
              
                  const SizedBox(height: 16),
                  
              // Placeholder for service providers
              Center(
                child: Padding(
      padding: const EdgeInsets.all(24),
        child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
                        Icons.people,
                        size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
                        'No service providers available',
              style: GoogleFonts.poppins(
                fontSize: 16,
                          color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            Text(
                        'Service providers will appear here once they are added',
              style: GoogleFonts.poppins(
                fontSize: 14,
                          color: Colors.grey[500],
              ),
                        textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
              ),
              
              // Book now button
              Padding(
                padding: const EdgeInsets.all(24),
                child: ElevatedButton(
                  onPressed: () {
                 
                    Fluttertoast.showToast(
                      msg: 'Booking functionality coming soon!',
                      toastLength: Toast.LENGTH_SHORT,
                      gravity: ToastGravity.BOTTOM,
                      backgroundColor: Colors.blue,
                      textColor: Colors.white,
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF003B73),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    minimumSize: const Size(double.infinity, 50),
                  ),
                  child: Text(
                    'Book Now',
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
    );
  }

  Widget _buildServiceIcon() {
    if (isNetworkImage) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(
          iconPath,
          width: 60,
          height: 60,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return _buildFallbackIcon();
          },
        ),
      );
    } else {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.asset(
          iconPath,
          width: 60,
          height: 60,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return _buildFallbackIcon();
        },
      ),
    );
    }
  }

  Widget _buildFallbackIcon() {
    return Container(
                    width: 60,
                    height: 60,
                          decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        Icons.handyman,
        size: 30,
        color: Colors.grey[600],
      ),
    );
  }
} 