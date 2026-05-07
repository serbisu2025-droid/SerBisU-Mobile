import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;
import 'verification_details_view.dart';

class ScanVerificationScreen extends StatefulWidget {
  const ScanVerificationScreen({super.key});

  @override
  State<ScanVerificationScreen> createState() => _ScanVerificationScreenState();
}

class _ScanVerificationScreenState extends State<ScanVerificationScreen>
    with TickerProviderStateMixin {
  MobileScannerController? cameraController;
  bool _isProcessing = false;
  late AnimationController _scanLineController;
  late Animation<double> _scanLineAnimation;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
    _initializeAnimations();
  }

  void _initializeAnimations() {
    _scanLineController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );

    _scanLineAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(
      parent: _scanLineController,
      curve: Curves.easeInOut,
    ));

    _scanLineController.repeat();
  }

  void _initializeCamera() {
    cameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: CameraFacing.back,
      torchEnabled: false,
    );
  }

  // Validate the reference number by regenerating it with today's date
  bool _validateReferenceNumber(String workerId, String referenceNumber) {
    // Get current date in format YYYYMMDD
    final today = DateFormat('yyyyMMdd').format(DateTime.now());

    // Create the same seed used by worker's app
    final seed = '$workerId-$today-SerBisUWorkerVerification';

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
        _showErrorDialog('Invalid QR code: missing worker name');
        return;
      }

      // Check if reference number exists
      if (!verificationData.containsKey('referenceNumber') ||
          verificationData['referenceNumber'] == null ||
          verificationData['referenceNumber'].toString().trim().isEmpty) {
        _showErrorDialog('Invalid QR code: missing reference number');
        return;
      }

      // Check if worker ID exists
      if (!verificationData.containsKey('workerId') ||
          verificationData['workerId'] == null ||
          verificationData['workerId'].toString().trim().isEmpty) {
        _showErrorDialog('Invalid QR code: missing worker ID');
        return;
      }

      // Validate the reference number
      // Validate the reference number
      final workerId = verificationData['workerId'].toString();
      final referenceNumber = verificationData['referenceNumber'].toString();

      final isValid = _validateReferenceNumber(workerId, referenceNumber);

      // Log the scan attempt regardless of validity
      await _logQRScanActivity(verificationData, isValid);

      if (!isValid) {
        _showErrorDialog(
            'Invalid or expired verification code. Please ask for a new QR code.');
        return;
      }

      // Fetch the latest worker data from Firestore to get the specific address
      String workerAddress = verificationData['address'] ?? 'N/A';
      try {
        final workerDoc = await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(workerId)
            .get();
        if (workerDoc.exists) {
          final workerData = workerDoc.data() as Map<String, dynamic>;
          if (workerData.containsKey('location') &&
              workerData['location'] is Map &&
              workerData['location']['address'] != null) {
            workerAddress = workerData['location']['address'].toString();
          }
        }
      } catch (e) {
        debugPrint('Error fetching worker address: $e');
      }

      // Transform the data to match what verification_details_screen expects
      final transformedData = {
        'workerId': workerId,
        'workerName': verificationData['fullName'],
        'dateOfBirth': verificationData['dateOfBirth'] ?? '',
        'address': workerAddress,
        'referenceNumber': referenceNumber,
        'isVerified': true,
        'verificationDate': DateTime.now().toString(),
        'faceScanUrl': verificationData['faceScanUrl'] ?? '',
      };

      debugPrint('Transformed data: $transformedData');

      // Navigate to verification details screen
      if (mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => VerificationDetailsScreen(
              verificationData: transformedData,
            ),
          ),
        );
        // Reset state when coming back
        if (mounted) {
          setState(() {
            _isProcessing = false;
          });
          _scanLineController.repeat();
        }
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
          _scanLineController.stop();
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
              setState(() => _isProcessing = false);
              _scanLineController.repeat();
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

  // Log QR code scan activity
  Future<void> _logQRScanActivity(
      Map<String, dynamic> verificationData, bool isValid) async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) return;

      // Get device info
      final deviceInfoPlugin = DeviceInfoPlugin();
      String deviceId = 'unknown';
      String deviceModel = 'unknown';

      if (Platform.isAndroid) {
        final androidInfo = await deviceInfoPlugin.androidInfo;
        deviceId = androidInfo.id;
        deviceModel = '${androidInfo.manufacturer} ${androidInfo.model}';
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfoPlugin.iosInfo;
        deviceId = iosInfo.identifierForVendor ?? 'unknown';
        deviceModel = iosInfo.model;
      }

      // Get IP address
      String ipAddress = 'unknown';
      try {
        final response = await http
            .get(Uri.parse('https://api.ipify.org?format=json'))
            .timeout(const Duration(seconds: 3));
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          ipAddress = data['ip'] ?? 'unknown';
        }
      } catch (e) {
        debugPrint('Error getting IP address: $e');
      }

      // Get homeowner details
      final homeownerDoc = await FirebaseFirestore.instance
          .collection('homeowners')
          .doc(currentUser.uid)
          .get();

      String homeownerName = 'Unknown Homeowner';
      if (homeownerDoc.exists) {
        final homeownerData = homeownerDoc.data() as Map<String, dynamic>;
        homeownerName =
            '${homeownerData['firstName'] ?? ''} ${homeownerData['lastName'] ?? ''}'
                .trim();
        if (homeownerName.isEmpty) {
          homeownerName = 'Unknown Homeowner';
        }
      }

      // Prepare log entry
      final logEntry = {
        'userId': currentUser.uid,
        'event': isValid
            ? 'QR Code Verification Success'
            : 'QR Code Verification Failed',
        'level': isValid ? 'INFO' : 'WARNING',
        'category': 'Skilled Worker Verification',
        'source': 'Mobile App',
        'timestamp': FieldValue.serverTimestamp(),
        'deviceId': deviceId,
        'ipAddress': ipAddress,
        'userAgent': 'SerBisU Mobile App', // Fix: Missing closing parenthesis
        'details': {
          'homeownerName': homeownerName,
          'homeownerId': currentUser.uid,
          'workerName': verificationData['fullName'] ?? 'Unknown Worker',
          'workerId': verificationData['workerId'] ?? '',
          'referenceNumber': verificationData['referenceNumber'] ?? '',
          'scanTime': DateTime.now().toString(),
          'isValid': isValid,
          'deviceInfo': deviceModel,
          'platform': Platform.isAndroid
              ? 'Android'
              : Platform.isIOS
                  ? 'iOS'
                  : 'Unknown',
          'location': verificationData['address'] ?? 'Unknown Location',
        }
      };

      // Add log entry to Firestore
      await FirebaseFirestore.instance.collection('logs').add(logEntry);

      debugPrint('QR scan activity logged: ${isValid ? 'Success' : 'Failed'}');
    } catch (e) {
      debugPrint('Error logging QR scan activity: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5), // Light gray background
      appBar: AppBar(
        backgroundColor: const Color(0xFF003B73),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Scan QR Code',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
      ),

      body: Column(
        children: [
          // Header section
          SizedBox(
            height: 20,
          ),
          Container(
            margin: const EdgeInsets.fromLTRB(20, 4, 20, 4),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withValues(alpha: 0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Scan QR Code',
                  style: GoogleFonts.poppins(
                    color: Colors.black,
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Point your camera at the QR code to scan and verify the Skilled Worker',
                  style: GoogleFonts.poppins(
                    color: Colors.grey[600],
                    fontSize: 15,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),

          // Spacer to center the camera
          const Spacer(),

          // Scanner section
          Container(
            height: 300,
            margin: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withValues(alpha: 0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Stack(
                children: [
                  MobileScanner(
                    controller: cameraController ?? MobileScannerController(),
                    onDetect: _onDetect,
                    fit: BoxFit.cover,
                  ),

                  // Scanning frame with corner markers
                  Center(
                    child: SizedBox(
                      width: 200,
                      height: 200,
                      child: Stack(
                        children: [
                          // Corner L-shaped markers
                          ..._buildCornerMarkers(),

                          // Scanning line
                          AnimatedBuilder(
                            animation: _scanLineAnimation,
                            builder: (context, child) {
                              return Positioned(
                                top: _scanLineAnimation.value * 200 - 1,
                                left: 0,
                                right: 0,
                                child: Container(
                                  height: 2,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Colors.transparent,
                                        const Color(0xFF003B73),
                                        Colors.transparent,
                                      ],
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF003B73)
                                            .withValues(alpha: 0.8),
                                        blurRadius: 4,
                                        spreadRadius: 1,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Processing overlay
                  if (_isProcessing)
                    Container(
                      color: Colors.white.withValues(alpha: 0.9),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(
                                  Color(0xFF003B73)),
                              strokeWidth: 3,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Processing QR Code...',
                              style: GoogleFonts.poppins(
                                color: const Color(0xFF003B73),
                                fontSize: 18,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Small spacing between camera and button
          const SizedBox(
            height: 45,
          ),

          // Scan button positioned a little lower
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(70, 8, 70, 8),
            child: SizedBox(
              height: 50,
              child: ElevatedButton(
                onPressed: _isProcessing
                    ? null
                    : () async {
                        await cameraController?.stop();
                        await Future.delayed(const Duration(milliseconds: 500));
                        await cameraController?.start();
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF003B73),
                  shadowColor: Colors.transparent,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
                child: Text(
                  'SCAN',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ),

          // Spacer to center the camera
          const Spacer(),
        ],
      ),
    );
  }

  List<Widget> _buildCornerMarkers() {
    const cornerSize = 25.0;
    const cornerThickness = 3.0;
    const markerColor = Color(0xFF003B73);

    return [
      // Top-left corner L-shape
      Positioned(
        top: 0,
        left: 0,
        child: Container(
          width: cornerSize,
          height: cornerThickness,
          color: markerColor,
        ),
      ),
      Positioned(
        top: 0,
        left: 0,
        child: Container(
          width: cornerThickness,
          height: cornerSize,
          color: markerColor,
        ),
      ),

      // Top-right corner L-shape
      Positioned(
        top: 0,
        right: 0,
        child: Container(
          width: cornerSize,
          height: cornerThickness,
          color: markerColor,
        ),
      ),
      Positioned(
        top: 0,
        right: 0,
        child: Container(
          width: cornerThickness,
          height: cornerSize,
          color: markerColor,
        ),
      ),

      // Bottom-left corner L-shape
      Positioned(
        bottom: 0,
        left: 0,
        child: Container(
          width: cornerSize,
          height: cornerThickness,
          color: markerColor,
        ),
      ),
      Positioned(
        bottom: 0,
        left: 0,
        child: Container(
          width: cornerThickness,
          height: cornerSize,
          color: markerColor,
        ),
      ),

      // Bottom-right corner L-shape
      Positioned(
        bottom: 0,
        right: 0,
        child: Container(
          width: cornerSize,
          height: cornerThickness,
          color: markerColor,
        ),
      ),
      Positioned(
        bottom: 0,
        right: 0,
        child: Container(
          width: cornerThickness,
          height: cornerSize,
          color: markerColor,
        ),
      ),
    ];
  }

  @override
  void dispose() {
    _scanLineController.dispose();
    cameraController?.dispose();
    super.dispose();
  }
}
