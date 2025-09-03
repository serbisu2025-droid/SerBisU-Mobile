import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';

class QRCodeScreen extends StatelessWidget {
  final Map<String, dynamic> userData;

  const QRCodeScreen({super.key, required this.userData});

  // Generate a daily reference number based on provider ID and current date
  String _generateDailyReferenceNumber() {
    // Get provider ID
    final providerId = userData['uid'] ?? '';
    
    // Get current date in format YYYYMMDD to change daily
    final today = DateFormat('yyyyMMdd').format(DateTime.now());
    
    // Combine provider ID and date to create a unique but daily changing seed
    final seed = '$providerId-$today-FixItProviderVerification';
    
    // Generate a hash from the seed
    final bytes = utf8.encode(seed);
    final hash = sha256.convert(bytes);
    
    // Create a shorter reference number (first 10 chars of hash in uppercase)
    final refNumber = hash.toString().substring(0, 10).toUpperCase();
    
    return refNumber;
  }

  String _generateQRData() {
    // Get the fullName with fallback to prevent N/A
    String fullName = userData['personalInfo']?['fullName'];
    if (fullName.isEmpty || fullName == 'N/A') {
      // Try to get name from other fields
      fullName = userData['name'] ?? 
                userData['fullName'] ?? 
                userData['businessInfo']?['businessName'] ??
                'Service Provider';
    }
    
    // Generate daily reference number
    final referenceNumber = _generateDailyReferenceNumber();
    
    final verificationData = {
      'fullName': fullName,
      'dateOfBirth': userData['personalInfo']?['dateOfBirth'] ?? '',
      'address': userData['personalInfo']?['address'] ?? '',
      'referenceNumber': referenceNumber,
      'providerId': userData['uid'] ?? '',
      'generatedDate': DateFormat('yyyy-MM-dd').format(DateTime.now()),
      'faceScanUrl': userData['faceScanUrl'] ?? '',
    };
    
    // For debugging - log the QR data
    debugPrint('QR Code data: ${jsonEncode(verificationData)}');
    
    return jsonEncode(verificationData);
  }

  @override
  Widget build(BuildContext context) {
    final referenceNumber = _generateDailyReferenceNumber();
    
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
          'My QR Code',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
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
                    Text(
                      'Service Provider Verification',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF003B73),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      userData['personalInfo']?['fullName'] ?? 'Service Provider',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF003B73).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: const Color(0xFF003B73).withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.verified_user,
                            size: 16, 
                            color: Color(0xFF003B73),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Ref #: $referenceNumber',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF003B73),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Valid only for today',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontStyle: FontStyle.italic,
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: const Color(0xFF0074B7),
                          width: 2,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: QrImageView(
                        data: _generateQRData(),
                        version: QrVersions.auto,
                        size: 250.0,
                        backgroundColor: Colors.white,
                        eyeStyle: const QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: Color(0xFF003B73),
                        ),
                        dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: Color(0xFF003B73),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'Scan this QR code to verify identity',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: const Color(0xFF0074B7),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'This verification code contains your service provider information and photo ID for client verification.',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
} 