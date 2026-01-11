import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' hide Marker;
import 'package:google_static_maps_controller/google_static_maps_controller.dart'
    as smap;
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:math';
import 'dart:typed_data';
import 'widgets/booking_timeline.dart';
import 'booking_address_screen.dart';
import 'booking_confirmation_screen.dart';
import 'package:lottie/lottie.dart';
import 'package:get/get.dart';

class BookingSummaryScreen extends StatefulWidget {
  final Map<String, dynamic> provider;
  final DateTime selectedDate;
  final String selectedTime;
  final String serviceAddress;
  final String notes;
  final Uint8List? mapSnapshot;
  final String? selectedService;

  const BookingSummaryScreen({
    super.key,
    required this.provider,
    required this.selectedDate,
    required this.selectedTime,
    required this.serviceAddress,
    this.notes = '',
    this.mapSnapshot,
    this.selectedService,
  });

  @override
  State<BookingSummaryScreen> createState() => _BookingSummaryScreenState();
}

class _BookingSummaryScreenState extends State<BookingSummaryScreen> {
  bool _isSubmitting = false;
  bool _agreeToTerms = true;
  late String _serviceAddress;
  LatLng? _addressCoordinates;
  Uint8List? _mapSnapshot;

  @override
  void initState() {
    super.initState();
    _serviceAddress = widget.serviceAddress;
    _mapSnapshot = widget.mapSnapshot;
  }

  // Generate a unique reference number
  String _generateReferenceNumber() {
    final now = DateTime.now();
    final dateStr = DateFormat('yyyyMMdd').format(now);
    final randomComponent = Random().nextInt(10000).toString().padLeft(4, '0');
    final timeComponent = DateFormat('HHmmss').format(now);

    // Format: HM-YYYYMMDD-RANDOM-HHMMSS
    return 'HM-$dateStr-$randomComponent-$timeComponent';
  }

  void _editAddress() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: '/booking_summary'),
        builder: (context) => BookingAddressScreen(
          provider: widget.provider,
          selectedDate: widget.selectedDate,
          selectedTime: widget.selectedTime,
          notes: widget.notes,
          isEditing: true,
        ),
      ),
    );

    // If we returned from the address screen with a new address
    if (result != null && mounted) {
      setState(() {
        _serviceAddress = result['address'];
        if (result['coordinates'] != null) {
          _addressCoordinates = result['coordinates'];
        }
        // Note: We don't update mapSnapshot here as it's only captured on initial checkout
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final baseRate =
        widget.provider['priceRate']?['baseRate']?.toString() ?? '0.00';
    final totalAmount = 'P$baseRate';

    return Scaffold(
      backgroundColor: Colors.grey[100],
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
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.back(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Checkout',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 18,
              ),
            ),
            Text(
              widget.provider['name'],
              style: GoogleFonts.poppins(
                color: Colors.white.withValues(alpha: 0.9),
                fontWeight: FontWeight.normal,
                fontSize: 14,
              ),
            ),
          ],
        ),
        titleSpacing: 0,
      ),
      body: Stack(
        children: [
          Column(
            children: [
              const BookingTimeline(currentStep: 3),
              Divider(height: 1, color: Colors.grey[300], thickness: 1),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Service Address Card
                      Card(
                        margin: const EdgeInsets.all(16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Icon(Icons.location_on_outlined,
                                          color: Colors.black87, size: 24),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Service address',
                                        style: GoogleFonts.poppins(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.black87,
                                        ),
                                      ),
                                    ],
                                  ),
                                  IconButton(
                                    icon: Icon(Icons.edit,
                                        color: Colors.grey[600]),
                                    onPressed: _editAddress,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              // Map preview
                              Container(
                                height: 180,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  color: Colors.grey[200],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: _mapSnapshot != null
                                      ? Image.memory(
                                          _mapSnapshot!,
                                          fit: BoxFit.cover,
                                          width: double.infinity,
                                          height: 180,
                                        )
                                      : _addressCoordinates != null
                                          ? smap.StaticMap(
                                              width: MediaQuery.of(context)
                                                      .size
                                                      .width -
                                                  64,
                                              height: 180,
                                              scaleToDevicePixelRatio: true,
                                              googleApiKey:
                                                  "AIzaSyCtyhwMzSaAIfsN7FcIPr0wrqSU0uQjK8g",
                                              markers: [
                                                smap.Marker(
                                                  color: Colors.blue,
                                                  locations: [
                                                    smap.Location(
                                                      _addressCoordinates!
                                                          .latitude,
                                                      _addressCoordinates!
                                                          .longitude,
                                                    ),
                                                  ],
                                                ),
                                              ],
                                              center: smap.Location(
                                                _addressCoordinates!.latitude,
                                                _addressCoordinates!.longitude,
                                              ),
                                              zoom: 15,
                                            )
                                          : Stack(
                                              children: [
                                                Container(
                                                  color: Colors.grey[200],
                                                  width: double.infinity,
                                                  height: double.infinity,
                                                ),
                                                Center(
                                                  child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      Icon(
                                                        Icons.location_on,
                                                        color: Colors.blue,
                                                        size: 36,
                                                      ),
                                                      const SizedBox(height: 8),
                                                      Text(
                                                        'Map preview not available',
                                                        style:
                                                            GoogleFonts.poppins(
                                                          color:
                                                              Colors.grey[600],
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                _serviceAddress,
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${DateFormat('MMMM d, y').format(widget.selectedDate)}, ${widget.selectedTime}',
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  color: Colors.grey[600],
                                ),
                              ),

                              if (widget.notes.isNotEmpty) ...[
                                const SizedBox(height: 16),
                                Text(
                                  'Service Instructions',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey[700],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.notes,
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),

                      // Payment Method Card
                      Card(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              Icon(Icons.payments_outlined,
                                  size: 24, color: Colors.grey[700]),
                              const SizedBox(width: 12),
                              Text(
                                'Cash',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                totalAmount,
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Order Summary Card
                      Card(
                        margin: const EdgeInsets.all(16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.receipt_long,
                                      size: 24, color: Colors.grey[700]),
                                  const SizedBox(width: 12),
                                  Text(
                                    'Order summary',
                                    style: GoogleFonts.poppins(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${(widget.selectedService ?? widget.provider['serviceType'])} Service',
                                    style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    totalAmount,
                                    style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              const Divider(height: 1),
                              const SizedBox(height: 16),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Subtotal',
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                  Text(
                                    totalAmount,
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Service fee',
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                  Text(
                                    'P0.00',
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),

                      // Terms and Conditions
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 24,
                              height: 24,
                              child: Checkbox(
                                value: _agreeToTerms,
                                onChanged: (value) {
                                  setState(() {
                                    _agreeToTerms = value ?? true;
                                  });
                                },
                                activeColor: const Color(0xFF003B73),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'I hereby agree to the service terms and conditions for this booking.',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Total Section
                      Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Total (incl. fees and tax)',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    color: Colors.grey[600],
                                  ),
                                ),
                                Text(
                                  totalAmount,
                                  style: GoogleFonts.poppins(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Add padding at the bottom for the button
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Button positioned at bottom
          Positioned(
            bottom: 20,
            left: 16,
            right: 16,
            child: SizedBox(
              height: 52,
              width: double.infinity,
              child: ElevatedButton(
                onPressed:
                    _agreeToTerms && !_isSubmitting ? _submitBooking : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF003B73),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 0),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: 0,
                  disabledBackgroundColor: Colors.grey[300],
                ),
                child: Text(
                  'Place Order',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),

          if (_isSubmitting) _buildLoadingOverlay(),
        ],
      ),
    );
  }

  Widget _buildLoadingOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.5),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 180,
                  height: 180,
                  child: Lottie.asset(
                    'assets/animations/circular_loader.json',
                    fit: BoxFit.contain,
                    repeat: true,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Submitting your booking...',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Please wait a moment',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submitBooking() async {
    if (_isSubmitting) {
      return;
    }
    setState(() {
      _isSubmitting = true;
    });

    try {
      // Get current user's name
      final currentUser = FirebaseAuth.instance.currentUser;
      final userDoc = await FirebaseFirestore.instance
          .collection('homeowners')
          .doc(currentUser?.uid)
          .get();

      final userData = userDoc.data();
      // Combine firstName and lastName
      final homeownerName =
          '${userData?['firstName'] ?? ''} ${userData?['lastName'] ?? ''}'
              .trim();
      final finalHomeownerName =
          homeownerName.isEmpty ? 'Homeowner' : homeownerName;

      // Generate reference number
      final referenceNumber = _generateReferenceNumber();

      // Upload map snapshot to Firebase Storage if available
      String? mapSnapshotUrl;
      if (_mapSnapshot != null) {
        try {
          final storageRef = FirebaseStorage.instance
              .ref()
              .child('map_snapshots')
              .child(
                  '${referenceNumber}_${DateTime.now().millisecondsSinceEpoch}.png');

          final uploadTask = storageRef.putData(_mapSnapshot!);
          final snapshot = await uploadTask;
          mapSnapshotUrl = await snapshot.ref.getDownloadURL();
        } catch (e) {
          debugPrint('Failed to upload map snapshot: $e');
          // Continue without map snapshot if upload fails
        }
      }

      // Create a new booking in Firestore
      final selectedService =
          widget.selectedService ?? widget.provider['serviceType'];
      final booking = {
        'customerName': finalHomeownerName,
        'jobType': selectedService,
        'address': _serviceAddress,
        'date':
            '${DateFormat('MMMM d, y').format(widget.selectedDate)}, ${widget.selectedTime}',
        'price':
            'P${widget.provider['priceRate']?['baseRate']?.toString() ?? '0.00'}',
        'status': 'Pending',
        'providerId': widget.provider['uid'],
        'homeownerId': currentUser?.uid,
        'notes': widget.notes,
        'createdAt': FieldValue.serverTimestamp(),
        'notificationSent': false,
        'referenceNumber': referenceNumber,
        'mapSnapshotUrl':
            mapSnapshotUrl, // Store the download URL instead of the image data
        'bookingDetails': {
          'date': widget.selectedDate,
          'time': widget.selectedTime,
          'baseRate': widget.provider['priceRate']?['baseRate'],
          'rateType': widget.provider['priceRate']?['rateType'] ?? 'Per Hour',
        },
        'provider': {
          'name': widget.provider['name'],
          'serviceType': selectedService,
          'profileImage': widget.provider['profileImage'],
        }
      };

      // Add the booking to Firestore
      await FirebaseFirestore.instance.collection('bookings').add(booking);

      // Navigate to confirmation screen instead of showing dialog
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });

        // Navigate to the confirmation screen
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (context) => BookingConfirmationScreen(
              serviceNumber: referenceNumber,
              providerName: widget.provider['name'],
              serviceType: selectedService,
              serviceAddress: _serviceAddress,
              serviceDate:
                  '${DateFormat('MMMM d, y').format(widget.selectedDate)}, ${widget.selectedTime}',
              price:
                  'P${widget.provider['priceRate']?['baseRate']?.toString() ?? '0.00'}',
            ),
          ),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });

        Fluttertoast.showToast(
          msg: 'Failed to send booking. Please try again.',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
      }
    }
  }
}
