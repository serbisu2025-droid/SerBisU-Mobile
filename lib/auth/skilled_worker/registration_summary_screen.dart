import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'registration_success_screen.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';

class RegistrationSummaryScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  final String documentId;

  const RegistrationSummaryScreen({
    super.key,
    required this.userData,
    required this.documentId,
  });

  @override
  State<RegistrationSummaryScreen> createState() =>
      _RegistrationSummaryScreenState();
}

class _RegistrationSummaryScreenState extends State<RegistrationSummaryScreen> {
  bool _acceptedTerms = false;
  bool _isSubmitting = false;

  Future<void> _submitRegistration() async {
    setState(() => _isSubmitting = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('User not authenticated');
      }

      // Determine if this is a freelancer
      final isFreelancer =
          widget.userData['serviceInfo']?['workerType'] == 'Freelancer';

      // SMS notification will be sent from the success screen

      // Upload all documents in parallel for faster submission
      String? idFrontUrl,
          idBackUrl,
          businessPermitUrl,
          sectRegistrationUrl,
          faceScanUrl;
      String? brgyClearanceUrl;
      List<String> proofOfWorkUrls = [];

      // Create list of upload tasks
      List<Future<void>> uploadTasks = [];

      // ID Front upload
      if (widget.userData['idFrontPath'] != null) {
        uploadTasks.add(() async {
          final frontRef = FirebaseStorage.instance
              .ref()
              .child('skilled_workers/${user.uid}/id_front.jpg');
          await frontRef.putFile(File(widget.userData['idFrontPath']));
          idFrontUrl = await frontRef.getDownloadURL();
        }());
      }

      // ID Back upload
      if (widget.userData['idBackPath'] != null) {
        uploadTasks.add(() async {
          final backRef = FirebaseStorage.instance
              .ref()
              .child('skilled_workers/${user.uid}/id_back.jpg');
          await backRef.putFile(File(widget.userData['idBackPath']));
          idBackUrl = await backRef.getDownloadURL();
        }());
      }

      // Business Permit upload
      if (widget.userData['businessPermitPath'] != null) {
        uploadTasks.add(() async {
          final file = File(widget.userData['businessPermitPath']);
          final fileName = file.path.split('/').last;
          final isPdf = fileName.toLowerCase().endsWith('.pdf');
          final permitRef = FirebaseStorage.instance.ref().child(
              'skilled_workers/${user.uid}/business_permit${isPdf ? '.pdf' : '.jpg'}');
          await permitRef.putFile(file);
          businessPermitUrl = await permitRef.getDownloadURL();
        }());
      }

      // SECT Registration upload
      if (widget.userData['sectRegistrationPath'] != null) {
        uploadTasks.add(() async {
          final file = File(widget.userData['sectRegistrationPath']);
          final fileName = file.path.split('/').last;
          final isPdf = fileName.toLowerCase().endsWith('.pdf');
          final sectRef = FirebaseStorage.instance.ref().child(
              'skilled_workers/${user.uid}/sect_registration${isPdf ? '.pdf' : '.jpg'}');
          await sectRef.putFile(file);
          sectRegistrationUrl = await sectRef.getDownloadURL();
        }());
      }

      // Face Scan upload
      if (widget.userData['faceScanPath'] != null) {
        uploadTasks.add(() async {
          final faceScanRef = FirebaseStorage.instance
              .ref()
              .child('skilled_workers/${user.uid}/face_scan.jpg');
          await faceScanRef.putFile(File(widget.userData['faceScanPath']));
          faceScanUrl = await faceScanRef.getDownloadURL();
        }());
      }

      // Barangay Clearance upload (for freelancers)
      if (widget.userData['brgyClearancePath'] != null) {
        uploadTasks.add(() async {
          final file = File(widget.userData['brgyClearancePath']);
          final fileName = file.path.split('/').last;
          final isPdf = fileName.toLowerCase().endsWith('.pdf');
          final brgyRef = FirebaseStorage.instance.ref().child(
              'skilled_workers/${user.uid}/brgy_clearance${isPdf ? '.pdf' : '.jpg'}');
          await brgyRef.putFile(file);
          brgyClearanceUrl = await brgyRef.getDownloadURL();
        }());
      }

      // Proof of Work uploads (for freelancers)
      if (widget.userData['proofOfWorkPaths'] != null) {
        final proofPaths =
            (widget.userData['proofOfWorkPaths'] as List<dynamic>)
                .cast<String>();
        for (int i = 0; i < proofPaths.length; i++) {
          final index = i; // Capture the loop variable
          uploadTasks.add(() async {
            final proofRef = FirebaseStorage.instance
                .ref()
                .child('skilled_workers/${user.uid}/proof_of_work_$index.jpg');
            await proofRef.putFile(File(proofPaths[index]));
            final proofUrl = await proofRef.getDownloadURL();
            proofOfWorkUrls.add(proofUrl);
          }());
        }
      }

      // Execute all uploads in parallel
      await Future.wait(uploadTasks);

      // Create verification data
      final verificationData = {
        'fullName': widget.userData['personalInfo']?['fullName'],
        'dateOfBirth': widget.userData['personalInfo']?['dateOfBirth'],
        'address': widget.userData['location']?['address'] ??
            widget.userData['personalInfo']?['address'],
        'idFrontUrl': idFrontUrl,
        'idBackUrl': idBackUrl,
        'businessPermitUrl': businessPermitUrl,
        'sectRegistrationUrl': sectRegistrationUrl,
        'faceScanUrl': faceScanUrl,
        'brgyClearanceUrl': brgyClearanceUrl,
        'proofOfWorkUrls': proofOfWorkUrls,
        'submittedAt': FieldValue.serverTimestamp(),
        // Store original file names
        'businessPermitFileName': widget.userData['businessPermitPath'] != null
            ? File(widget.userData['businessPermitPath']).path.split('/').last
            : null,
        'sectRegistrationFileName': widget.userData['sectRegistrationPath'] !=
                null
            ? File(widget.userData['sectRegistrationPath']).path.split('/').last
            : null,
        'brgyClearanceFileName': widget.userData['brgyClearancePath'] != null
            ? File(widget.userData['brgyClearancePath']).path.split('/').last
            : null,
        // Include OCR extracted data from ID
        ...widget.userData['verificationData'] ?? {},
      };

      // Calculate age from date of birth
      final dateOfBirth = widget.userData['personalInfo']?['dateOfBirth'];
      final int age = _calculateAge(dateOfBirth);

      // Create the document data
      final documentData = {
        'uid': user.uid,
        'email': user.email,
        'personalInfo': {
          ...widget.userData['personalInfo'] ?? {},
          'address': widget.userData['location']?['address'] ??
              widget.userData['personalInfo']?['address'],
          'age': age, // Add calculated age
        },
        'businessInfo': widget.userData['businessInfo'] ?? {},
        'serviceInfo': widget.userData['serviceInfo'] ?? {},
        'services': widget.userData['services'] ?? [],
        'serviceAreas': widget.userData['serviceAreas'] ?? [],
        'availability': widget.userData['availability'] ?? {},
        'documentId': widget.documentId,
        'status': 'pending',
        'rating': 0.0,
        'totalRatings': 0,
        'skills': widget.userData['skills'] ?? [],
        'priceRate': widget.userData['priceRate'] ?? {},
        'servicePricing': widget.userData['servicePricing'] ?? {},
        'location': widget.userData['location'] ?? {},
        'coordinates': widget.userData['coordinates'],
        'orders': 0,
        'profileImage': '', // Default empty - will show default icon
        'idFrontUrl': idFrontUrl,
        'idBackUrl': idBackUrl,
        'businessPermitUrl': businessPermitUrl,
        'sectRegistrationUrl': sectRegistrationUrl,
        'faceScanUrl': faceScanUrl,
        'brgyClearanceUrl': brgyClearanceUrl,
        'proofOfWorkUrls': proofOfWorkUrls,
        'verificationData': verificationData,
        'age': age, // Add age at top level for easy access
        // Store original file names at top level for easy access
        'businessPermitFileName': widget.userData['businessPermitPath'] != null
            ? File(widget.userData['businessPermitPath']).path.split('/').last
            : null,
        'sectRegistrationFileName': widget.userData['sectRegistrationPath'] !=
                null
            ? File(widget.userData['sectRegistrationPath']).path.split('/').last
            : null,
        'brgyClearanceFileName': widget.userData['brgyClearancePath'] != null
            ? File(widget.userData['brgyClearancePath']).path.split('/').last
            : null,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Create Firestore document
      await FirebaseFirestore.instance
          .collection('skilled_workers')
          .doc(user.uid)
          .set(documentData);

      // For freelancers, add Proof of Work images to gallery
      if (isFreelancer && proofOfWorkUrls.isNotEmpty) {
        final galleryRef = FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(user.uid)
            .collection('gallery');

        for (int i = 0; i < proofOfWorkUrls.length; i++) {
          await galleryRef.add({
            'imageUrl': proofOfWorkUrls[i],
            'caption': 'Proof of Work',
            'timestamp': FieldValue.serverTimestamp(),
            'isProofOfWork': true,
          });
        }

        // Also add to the main document's gallery array
        final List<Map<String, dynamic>> galleryItems = proofOfWorkUrls
            .map((url) => {
                  'imageUrl': url,
                  'caption': 'Proof of Work',
                  'timestamp': FieldValue.serverTimestamp(),
                  'isProofOfWork': true,
                })
            .toList();

        await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(user.uid)
            .update({
          'gallery': galleryItems,
        });
      }

      // SMS already triggered earlier

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (context) => const RegistrationSuccessScreen(),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<bool> _showExitConfirmationDialog() async {
    return await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: Colors.orange[600],
                  size: 28,
                ),
                const SizedBox(width: 12),
                Text(
                  'Exit Registration?',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1E1E1E),
                  ),
                ),
              ],
            ),
            content: Text(
              'You have already verified your phone number. Going back will require you to verify your phone number again. Are you sure you want to continue?',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[700],
                height: 1.5,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.grey[600],
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  'Cancel',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red[600],
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text(
                  'Exit',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final personalInfo = widget.userData['personalInfo'] ?? {};
    final businessInfo = widget.userData['businessInfo'] ?? {};
    final serviceInfo = widget.userData['serviceInfo'] ?? {};
    final locationInfo = widget.userData['location'] ?? {};
    final isFreelancer = serviceInfo['workerType'] == 'Freelancer';

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        // Prevent back button during submission
        if (_isSubmitting) {
          return;
        }
        // Prevent going back to OTP screen - show confirmation dialog
        final shouldPop = await _showExitConfirmationDialog();
        if (!shouldPop) {
          // User cancelled, prevent navigation
          return;
        }
        // User confirmed exit, allow navigation
        if (context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: _isSubmitting
              ? null
              : IconButton(
                  icon: const Icon(Icons.arrow_back, color: Color(0xFF003B73)),
                  onPressed: () => Navigator.pop(context),
                ),
          title: Image.asset('assets/SerBisU.png', height: 42),
          centerTitle: true,
          automaticallyImplyLeading: !_isSubmitting,
        ),
        body: SafeArea(
          child: Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                    horizontal: 20.0, vertical: 16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 15,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Registration Summary',
                            style: GoogleFonts.poppins(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF003B73),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Please review your information before submitting',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Personal Information Section
                    _buildSectionCard(
                      title: 'Personal Information',
                      icon: Icons.person,
                      children: [
                        _buildInfoRow(
                            'Name', personalInfo['fullName'] ?? 'Not provided'),
                        _buildInfoRow('Date of Birth',
                            _formatDateOfBirth(personalInfo['dateOfBirth'])),
                        _buildInfoRow('Age',
                            '${_calculateAge(personalInfo['dateOfBirth'])} years'),
                        _buildInfoRow(
                            'Address',
                            locationInfo['address'] ??
                                personalInfo['address'] ??
                                'Not provided'),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Worker Type
                    _buildSectionCard(
                      title: 'Worker Type',
                      icon: Icons.work,
                      children: [
                        _buildInfoRow(
                            'Type', isFreelancer ? 'Freelancer' : 'Business'),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Business Information Section (only if not freelancer)
                    if (!isFreelancer)
                      _buildSectionCard(
                        title: 'Business Information',
                        icon: Icons.business,
                        children: [
                          _buildInfoRow('Business Name',
                              businessInfo['businessName'] ?? 'Not provided'),
                          _buildInfoRow('Business Type',
                              businessInfo['businessType'] ?? 'Not provided'),
                          _buildInfoRow('Business Phone',
                              businessInfo['businessPhone'] ?? 'Not provided'),
                        ],
                      ),

                    if (!isFreelancer) const SizedBox(height: 16),

                    // Service Information Section
                    _buildSectionCard(
                      title: 'Service Information',
                      icon: Icons.home_repair_service,
                      children: [
                        _buildInfoRow('Service Type',
                            serviceInfo['serviceType'] ?? 'Not provided'),
                        _buildInfoRow('Experience',
                            serviceInfo['experience'] ?? 'Not provided'),
                        _buildInfoRow('Service Area',
                            serviceInfo['serviceArea'] ?? 'Not provided'),
                        _buildInfoRow('Working Hours',
                            '${serviceInfo['workingHours']?['from'] ?? 'N/A'} - ${serviceInfo['workingHours']?['to'] ?? 'N/A'}'),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Skills Section
                    _buildSectionCard(
                      title: 'Skills',
                      icon: Icons.construction,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children:
                              ((widget.userData['skills'] as List<dynamic>?)
                                          ?.cast<String>() ??
                                      [])
                                  .map((skill) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE6F0F7),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                    color: const Color(0xFF003B73)
                                        .withValues(alpha: 0.3)),
                              ),
                              child: Text(
                                skill,
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  color: const Color(0xFF003B73),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Service Offer Section
                    _buildSectionCard(
                      title: 'Service Offer',
                      icon: Icons.handyman,
                      children: [
                        _buildInfoRow(
                            'Service Type',
                            widget.userData['serviceInfo']?['serviceType'] ??
                                'Not provided'),
                        _buildInfoRow(
                            'Experience',
                            widget.userData['serviceInfo']?['experience'] ??
                                'Not provided'),
                        _buildInfoRow(
                            'Service Area',
                            widget.userData['serviceInfo']?['serviceArea'] ??
                                'Not provided'),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Price Rate Section
                    _buildSectionCard(
                      title: 'Price Rate',
                      icon: Icons.payment,
                      children: [
                        _buildInfoRow('Base Rate',
                            'P ${widget.userData['priceRate']?['baseRate']?.toString() ?? 'Not provided'}'),
                        _buildInfoRow(
                            'Rate Type',
                            widget.userData['priceRate']?['rateType'] ??
                                'Not provided'),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Working Hours Section
                    _buildSectionCard(
                      title: 'Working Hours',
                      icon: Icons.access_time,
                      children: [
                        _buildInfoRow(
                            'From',
                            widget.userData['serviceInfo']?['workingHours']
                                    ?['from'] ??
                                'Not provided'),
                        _buildInfoRow(
                            'To',
                            widget.userData['serviceInfo']?['workingHours']
                                    ?['to'] ??
                                'Not provided'),
                        _buildInfoRow(
                            'Accept SerBisU Orders', // Fix: Missing closing parenthesis
                            widget.userData['serviceInfo']?['fromFixIt'] == true
                                ? 'Yes'
                                : 'No'),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Working Days Section
                    _buildSectionCard(
                      title: 'Working Days',
                      icon: Icons.calendar_today,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: ((widget.userData['availability']
                                          ?['workingDays'] as List<dynamic>?)
                                      ?.cast<String>() ??
                                  [])
                              .map((day) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE6F0F7),
                                borderRadius: BorderRadius.circular(20),
                                border:
                                    Border.all(color: const Color(0xFF003B73)),
                              ),
                              child: Text(
                                day.toString(),
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFF003B73),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // About Section
                    _buildSectionCard(
                      title: 'About',
                      icon: Icons.info,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            widget.userData['serviceInfo']?['bio'] ??
                                'Not provided',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: const Color(0xFF1A1A1A),
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Document Verification Status
                    _buildSectionCard(
                      title: 'Document Verification',
                      icon: Icons.verified_user,
                      children: [
                        _buildInfoRow('ID Verification', 'Completed',
                            isVerified: true),
                        if (isFreelancer) ...[
                          _buildInfoRow(
                              'Barangay Clearance',
                              widget.userData['brgyClearancePath'] != null
                                  ? 'Uploaded'
                                  : 'Not provided',
                              isVerified:
                                  widget.userData['brgyClearancePath'] != null),
                          _buildInfoRow(
                              'Proof of Work',
                              widget.userData['proofOfWorkPaths'] != null &&
                                      (widget.userData['proofOfWorkPaths']
                                              as List)
                                          .isNotEmpty
                                  ? 'Uploaded (${(widget.userData['proofOfWorkPaths'] as List).length} images)'
                                  : 'Not provided (optional)',
                              isVerified: widget.userData['proofOfWorkPaths'] !=
                                      null &&
                                  (widget.userData['proofOfWorkPaths'] as List)
                                      .isNotEmpty),
                        ] else ...[
                          _buildInfoRow(
                              'Business Permit',
                              widget.userData['businessPermitPath'] != null
                                  ? 'Uploaded'
                                  : 'Not provided',
                              isVerified:
                                  widget.userData['businessPermitPath'] !=
                                      null),
                          _buildInfoRow(
                              'SECT Registration',
                              widget.userData['sectRegistrationPath'] != null
                                  ? 'Uploaded'
                                  : 'Not provided',
                              isVerified:
                                  widget.userData['sectRegistrationPath'] !=
                                      null),
                        ],
                        _buildInfoRow(
                            'Face Scan',
                            widget.userData['faceScanPath'] != null
                                ? 'Uploaded'
                                : 'Not provided',
                            isVerified:
                                widget.userData['faceScanPath'] != null),
                      ],
                    ),

                    const SizedBox(height: 24),

                    // Terms and Conditions
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 15,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.gavel,
                                color: Color(0xFF003B73),
                                size: 24,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Terms and Conditions',
                                style: GoogleFonts.poppins(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF003B73),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'By accepting, you agree to our terms of service, privacy policy, and Skilled Worker guidelines. You confirm that all information provided is accurate and complete.',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: Colors.grey[700],
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFF0F7FF),
                              borderRadius: BorderRadius.circular(12),
                              border:
                                  Border.all(color: const Color(0xFFDCE9F5)),
                            ),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                            child: Row(
                              children: [
                                Transform.scale(
                                  scale: 1.1,
                                  child: Checkbox(
                                    value: _acceptedTerms,
                                    onChanged: (value) {
                                      setState(() =>
                                          _acceptedTerms = value ?? false);
                                    },
                                    activeColor: const Color(0xFF003B73),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'I accept the terms and conditions',
                                    style: GoogleFonts.poppins(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w500,
                                      color: const Color(0xFF003B73),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 32),

                    // Submit Button
                    ElevatedButton(
                      onPressed: (_isSubmitting || !_acceptedTerms)
                          ? null
                          : _submitRegistration,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF003B73),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: _acceptedTerms ? 4 : 0,
                        shadowColor:
                            const Color(0xFF003B73).withValues(alpha: 0.4),
                        minimumSize: const Size(double.infinity, 56),
                        disabledBackgroundColor: Colors.grey[300],
                        disabledForegroundColor: Colors.grey[600],
                      ),
                      child: _isSubmitting
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white),
                                    strokeWidth: 2.5,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  'Submitting...',
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            )
                          : Text(
                              'Submit Registration',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),

                    const SizedBox(height: 40),
                  ],
                ),
              ),
              if (_isSubmitting)
                Container(
                  color: Colors.black.withValues(alpha: 0.5),
                  child: const Center(
                    child: CircularProgressIndicator(
                      valueColor:
                          AlwaysStoppedAnimation<Color>(Color(0xFF003B73)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                color: const Color(0xFF003B73),
                size: 24,
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF003B73),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(height: 1, thickness: 1, color: Color(0xFFEEEEEE)),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isVerified = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[700],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: const Color(0xFF1A1A1A),
                    ),
                  ),
                ),
                if (isVerified) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.verified,
                          color: Colors.green,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Verified',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.green,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateOfBirth(String? dateOfBirth) {
    if (dateOfBirth == null || dateOfBirth.isEmpty) {
      return 'Not provided';
    }

    try {
      final DateTime date = DateTime.parse(dateOfBirth);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return 'Invalid date';
    }
  }

  int _calculateAge(String? dateOfBirth) {
    if (dateOfBirth == null || dateOfBirth.isEmpty) {
      return 0;
    }

    try {
      final DateTime birthDate = DateTime.parse(dateOfBirth);
      final DateTime today = DateTime.now();

      int age = today.year - birthDate.year;

      // Adjust age if birthday hasn't occurred yet this year
      final bool hasHadBirthdayThisYear = today.month > birthDate.month ||
          (today.month == birthDate.month && today.day >= birthDate.day);

      if (!hasHadBirthdayThisYear) {
        age--;
      }

      return age;
    } catch (e) {
      return 0;
    }
  }
}
