import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';

import 'verification_details_screen.dart';

class ScanVerificationScreen extends StatefulWidget {
  const ScanVerificationScreen({super.key});

  @override
  State<ScanVerificationScreen> createState() => _ScanVerificationScreenState();
}

class _ScanVerificationScreenState extends State<ScanVerificationScreen> {
  MobileScannerController? cameraController;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  void _initializeCamera() {
    cameraController = MobileScannerController();
  }

  // Validate the reference number by regenerating it with today's date
  bool _validateReferenceNumber(String providerId, String referenceNumber) {
    // Get current date in format YYYYMMDD
    final today = DateFormat('yyyyMMdd').format(DateTime.now());
    
    // Create the same seed used by provider's app
    final seed = '$providerId-$today-FixItProviderVerification';
    
    // Generate a hash from the seed
    final bytes = utf8.encode(seed);
    final hash = sha256.convert(bytes);
    
    // Get first 10 characters in uppercase to match expected reference number
    final expectedRefNumber = hash.toString().substring(0, 10).toUpperCase();
    
    // Compare with provided reference number
    return referenceNumber == expectedRefNumber;
  }

  Future<void> _processQRCode(String data) async {
    try {
      // Decode the data from QR code
      final verificationData = jsonDecode(data);
      
      if (verificationData == null) {
        _showErrorDialog('Invalid QR code format');
        return;
      }
      
      debugPrint('Decoded QR data: $verificationData');
      
      // Check for required fields with multiple fallbacks
      if (!verificationData.containsKey('fullName') || 
          verificationData['fullName'] == null || 
          verificationData['fullName'].toString().trim().isEmpty ||
          verificationData['fullName'] == 'N/A') {
        _showErrorDialog('Invalid QR code: missing provider name');
        return;
      }
      
      // Check if reference number exists
      if (!verificationData.containsKey('referenceNumber') || 
          verificationData['referenceNumber'] == null || 
          verificationData['referenceNumber'].toString().trim().isEmpty) {
        _showErrorDialog('Invalid QR code: missing reference number');
        return;
      }
      
      // Check if provider ID exists
      if (!verificationData.containsKey('providerId') || 
          verificationData['providerId'] == null || 
          verificationData['providerId'].toString().trim().isEmpty) {
        _showErrorDialog('Invalid QR code: missing provider ID');
        return;
      }
      
      // Validate the reference number
      final providerId = verificationData['providerId'].toString();
      final referenceNumber = verificationData['referenceNumber'].toString();
      
      final isValid = _validateReferenceNumber(providerId, referenceNumber);
      
      if (!isValid) {
        _showErrorDialog('Invalid or expired verification code. Please ask for a new QR code.');
        return;
      }
      
      // Transform the data to match what verification_details_screen expects
      final transformedData = {
        'providerId': verificationData['providerId'] ?? 'SP-${DateTime.now().millisecondsSinceEpoch}',
        'providerName': verificationData['fullName'],
        'dateOfBirth': verificationData['dateOfBirth'] ?? '',
        'address': verificationData['address'] ?? '',
        'referenceNumber': verificationData['referenceNumber'],
        'isVerified': true,
        'verificationDate': DateTime.now().toString(),
        'faceScanUrl': verificationData['faceScanUrl'] ?? '',
      };
      
      debugPrint('Transformed data: $transformedData');
      
      // Navigate to verification details screen
      if (mounted) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => VerificationDetailsScreen(
              verificationData: transformedData,
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error processing QR code: $e');
      if (mounted) {
        _showErrorDialog('Could not process QR code');
      }
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (!_isProcessing) {
      final List<Barcode> barcodes = capture.barcodes;
      for (final barcode in barcodes) {
        if (barcode.rawValue != null) {
          setState(() => _isProcessing = true);
          _processQRCode(barcode.rawValue!);
          break;
        }
      }
    }
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Error',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        content: Text(
          message,
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _isProcessing = false;
            },
            child: Text(
              'OK',
              style: GoogleFonts.poppins(),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: const Color(0xFF003B73), // Updated to primary brand color
        elevation: 0,
        title: Text(
          'VERIFY SERVICE PROVIDER',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                MobileScanner(
                  controller: cameraController ?? MobileScannerController(),
                  onDetect: _onDetect,
                ),
                // QR Frame overlay
                Container(
                  width: 250,
                  height: 250,
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: const Color(0xFF0074B7), // Updated to secondary brand color
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Stack(
                    children: [
                      // Top-left corner
                      Positioned(
                        top: -2,
                        left: -2,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: const BoxDecoration(
                            color: Color(0xFF0074B7), // Updated to secondary brand color
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(8),
                            ),
                          ),
                        ),
                      ),
                      // Top-right corner
                      Positioned(
                        top: -2,
                        right: -2,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: const BoxDecoration(
                            color: Color(0xFF0074B7), // Updated to secondary brand color
                            borderRadius: BorderRadius.only(
                              topRight: Radius.circular(8),
                            ),
                          ),
                        ),
                      ),
                      // Bottom-left corner
                      Positioned(
                        bottom: -2,
                        left: -2,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: const BoxDecoration(
                            color: Color(0xFF0074B7), // Updated to secondary brand color
                            borderRadius: BorderRadius.only(
                              bottomLeft: Radius.circular(8),
                            ),
                          ),
                        ),
                      ),
                      // Bottom-right corner
                      Positioned(
                        bottom: -2,
                        right: -2,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: const BoxDecoration(
                            color: Color(0xFF0074B7), // Updated to secondary brand color
                            borderRadius: BorderRadius.only(
                              bottomRight: Radius.circular(8),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Bottom section
          Container(
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            color: Colors.black,
            child: Column(
              children: [
                Text(
                  'Align QR Code within\nframe to scan',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 16,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      await cameraController?.stop();
                      await Future.delayed(const Duration(milliseconds: 500));
                      await cameraController?.start();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF003B73), // Updated to primary brand color
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      'SCAN CODE',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    cameraController?.dispose();
    super.dispose();
  }
} 