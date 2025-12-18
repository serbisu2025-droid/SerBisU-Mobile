import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';
import 'package:get_x/get.dart';

class QRCodeScreen extends StatelessWidget {
  final Map<String, dynamic>? userData;

  const QRCodeScreen({super.key, this.userData});

  Map<String, dynamic> get _userData {
    return userData ?? Get.arguments as Map<String, dynamic>? ?? {};
  }

  // Generate a daily reference number based on provider ID and current date
  String _generateDailyReferenceNumber() {
    // Get provider ID
    final providerId = _userData['uid'] ?? '';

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
    String fullName = _userData['personalInfo']?['fullName'];
    if (fullName.isEmpty || fullName == 'N/A') {
      // Try to get name from other fields
      fullName = _userData['name'] ??
          _userData['fullName'] ??
          _userData['businessInfo']?['businessName'] ??
          'Service Provider';
    }

    // Generate daily reference number
    final referenceNumber = _generateDailyReferenceNumber();

    final verificationData = {
      'fullName': fullName,
      'dateOfBirth': _userData['personalInfo']?['dateOfBirth'] ?? '',
      'address': _userData['personalInfo']?['address'] ?? '',
      'referenceNumber': referenceNumber,
      'providerId': _userData['uid'] ?? '',
      'generatedDate': DateFormat('yyyy-MM-dd').format(DateTime.now()),
      'faceScanUrl': _userData['faceScanUrl'] ?? '',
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
          onPressed: () => Get.back(),
        ),
      ),
      body: Stack(
        children: [
          // Decorative background blobs
          Positioned(
            top: -60,
            left: -40,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF1e40af).withValues(alpha: 0.15),
                    const Color(0xFF3b82f6).withValues(alpha: 0.08)
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -70,
            right: -50,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFF3b82f6).withValues(alpha: 0.12),
                    const Color(0xFF1e40af).withValues(alpha: 0.06)
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final double qrSize =
                      (constraints.maxWidth - 96).clamp(200.0, 320.0);
                  final String fullName = (_userData['personalInfo']
                              ?['fullName'] ??
                          'Service Provider')
                      .toString();
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE5EAF1)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.06),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF003B73)
                                        .withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                        color: const Color(0xFF003B73)
                                            .withValues(alpha: 0.15)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.verified_user,
                                          color: Color(0xFF003B73), size: 18),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Service Provider Verification',
                                        style: GoogleFonts.poppins(
                                          color: const Color(0xFF003B73),
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Text(
                              fullName,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Ref #: $referenceNumber',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: const Color(0xFF003B73),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Valid only for today',
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: Colors.grey[600],
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                            const SizedBox(height: 18),
                            GestureDetector(
                              onTap: () {
                                showDialog(
                                  context: context,
                                  builder: (ctx) {
                                    return Dialog(
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(16)),
                                      child: Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: QrImageView(
                                          data: _generateQRData(),
                                          version: QrVersions.auto,
                                          size: 320,
                                          backgroundColor: Colors.white,
                                          eyeStyle: const QrEyeStyle(
                                            eyeShape: QrEyeShape.square,
                                            color: Color(0xFF003B73),
                                          ),
                                          dataModuleStyle:
                                              const QrDataModuleStyle(
                                            dataModuleShape:
                                                QrDataModuleShape.square,
                                            color: Color(0xFF003B73),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                      color: const Color(0xFF0074B7), width: 2),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: QrImageView(
                                  data: _generateQRData(),
                                  version: QrVersions.auto,
                                  size: qrSize,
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
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Tap the QR to enlarge',
                              style: GoogleFonts.poppins(
                                  fontSize: 12, color: Colors.grey[600]),
                            ),
                            const SizedBox(height: 20),
                            const SizedBox(height: 8),
                            Text(
                              'This code contains your profile and ID verification details for clients to confirm your identity.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                  height: 1.4),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
