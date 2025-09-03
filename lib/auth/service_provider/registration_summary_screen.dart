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

      // Upload ID documents if available
      String? idFrontUrl, idBackUrl, businessPermitUrl, sectRegistrationUrl, faceScanUrl;
      if (widget.userData['idFrontPath'] != null) {
        final frontRef = FirebaseStorage.instance
            .ref()
            .child('service_providers/${user.uid}/id_front.jpg');
        await frontRef.putFile(File(widget.userData['idFrontPath']));
        idFrontUrl = await frontRef.getDownloadURL();
      }

      if (widget.userData['idBackPath'] != null) {
        final backRef = FirebaseStorage.instance
            .ref()
            .child('service_providers/${user.uid}/id_back.jpg');
        await backRef.putFile(File(widget.userData['idBackPath']));
        idBackUrl = await backRef.getDownloadURL();
      }
      
      // Upload business permit if available
      if (widget.userData['businessPermitPath'] != null) {
        final permitRef = FirebaseStorage.instance
            .ref()
            .child('service_providers/${user.uid}/business_permit.jpg');
        await permitRef.putFile(File(widget.userData['businessPermitPath']));
        businessPermitUrl = await permitRef.getDownloadURL();
      }
      
      // Upload SECT registration if available
      if (widget.userData['sectRegistrationPath'] != null) {
        final sectRef = FirebaseStorage.instance
            .ref()
            .child('service_providers/${user.uid}/sect_registration.jpg');
        await sectRef.putFile(File(widget.userData['sectRegistrationPath']));
        sectRegistrationUrl = await sectRef.getDownloadURL();
      }
      
      // Upload face scan if available
      if (widget.userData['faceScanPath'] != null) {
        final faceScanRef = FirebaseStorage.instance
            .ref()
            .child('service_providers/${user.uid}/face_scan.jpg');
        await faceScanRef.putFile(File(widget.userData['faceScanPath']));
        faceScanUrl = await faceScanRef.getDownloadURL();
      }

      // Create verification data
      final verificationData = {
        'fullName': widget.userData['personalInfo']?['fullName'],
        'dateOfBirth': widget.userData['personalInfo']?['dateOfBirth'],
        'address': widget.userData['location']?['address'] ?? widget.userData['personalInfo']?['address'],
        'idFrontUrl': idFrontUrl,
        'idBackUrl': idBackUrl,
        'businessPermitUrl': businessPermitUrl,
        'sectRegistrationUrl': sectRegistrationUrl,
        'faceScanUrl': faceScanUrl,
        'submittedAt': FieldValue.serverTimestamp(),
        // Include OCR extracted data from ID
        ...widget.userData['verificationData'] ?? {},
      };
      


      // Create the document data
      final documentData = {
        'uid': user.uid,
        'email': user.email,
        'personalInfo': {
          ...widget.userData['personalInfo'] ?? {},
          'address': widget.userData['location']?['address'] ?? widget.userData['personalInfo']?['address'],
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
        'location': widget.userData['locationInfo'] ?? {},
        'orders': 0,
        'profileImage': '', // Default empty - will show default icon
        'idFrontUrl': idFrontUrl,
        'idBackUrl': idBackUrl,
        'businessPermitUrl': businessPermitUrl,
        'sectRegistrationUrl': sectRegistrationUrl,
        'faceScanUrl': faceScanUrl,
        'verificationData': verificationData,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      
      // Create Firestore document
      await FirebaseFirestore.instance
          .collection('service_providers')
          .doc(user.uid)
          .set(documentData);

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

  @override
  Widget build(BuildContext context) {
    final personalInfo = widget.userData['personalInfo'] ?? {};
    final businessInfo = widget.userData['businessInfo'] ?? {};
    final serviceInfo = widget.userData['serviceInfo'] ?? {};
    final locationInfo = widget.userData['location'] ?? {};
    final isFreelancer = serviceInfo['providerType'] == 'Freelancer';

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF003B73)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Image.asset('assets/fixit_logo.png', height: 28),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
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
                      _buildInfoRow('Address',
                          locationInfo['address'] ?? personalInfo['address'] ?? 'Not provided'),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Provider Type
                  _buildSectionCard(
                    title: 'Provider Type',
                    icon: Icons.work,
                    children: [
                      _buildInfoRow('Type', isFreelancer ? 'Freelancer' : 'Business'),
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
                        children: (widget.userData['skills'] as List<String>? ?? []).map((skill) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE6F0F7),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: const Color(0xFF003B73).withValues(alpha: 0.3)),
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
                      _buildInfoRow('Service Type', 
                        widget.userData['serviceInfo']?['serviceType'] ?? 'Not provided'),
                      _buildInfoRow('Experience', 
                        widget.userData['serviceInfo']?['experience'] ?? 'Not provided'),
                      _buildInfoRow('Service Area', 
                        widget.userData['serviceInfo']?['serviceArea'] ?? 'Not provided'),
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
                      _buildInfoRow('Rate Type', 
                        widget.userData['priceRate']?['rateType'] ?? 'Not provided'),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // Working Hours Section
                  _buildSectionCard(
                    title: 'Working Hours',
                    icon: Icons.access_time,
                    children: [
                      _buildInfoRow('From', 
                        widget.userData['serviceInfo']?['workingHours']?['from'] ?? 'Not provided'),
                      _buildInfoRow('To', 
                        widget.userData['serviceInfo']?['workingHours']?['to'] ?? 'Not provided'),
                      _buildInfoRow(
                        'Accept FixUp Orders', 
                        widget.userData['serviceInfo']?['fromFixIt'] == true ? 'Yes' : 'No'),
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
                        children: (widget.userData['availability']?['workingDays'] as List<dynamic>? ?? []).map((day) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE6F0F7),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: const Color(0xFF003B73)),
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
                          widget.userData['serviceInfo']?['bio'] ?? 'Not provided',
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
                       _buildInfoRow(
                         'ID Verification', 
                         'Completed', 
                         isVerified: true
                       ),
                       if (!isFreelancer) ...[
                         _buildInfoRow(
                           'Business Permit', 
                           widget.userData['businessPermitPath'] != null ? 'Uploaded' : 'Not provided', 
                           isVerified: widget.userData['businessPermitPath'] != null
                         ),
                         _buildInfoRow(
                           'SECT Registration', 
                           widget.userData['sectRegistrationPath'] != null ? 'Uploaded' : 'Not provided', 
                           isVerified: widget.userData['sectRegistrationPath'] != null
                         ),
                       ],
                       _buildInfoRow(
                         'Face Scan', 
                         widget.userData['faceScanPath'] != null ? 'Uploaded' : 'Not provided', 
                         isVerified: widget.userData['faceScanPath'] != null
                       ),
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
                          'By accepting, you agree to our terms of service, privacy policy, and service provider guidelines. You confirm that all information provided is accurate and complete.',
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
                            border: Border.all(color: const Color(0xFFDCE9F5)),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          child: Row(
                            children: [
                              Transform.scale(
                                scale: 1.1,
                                child: Checkbox(
                                  value: _acceptedTerms,
                                  onChanged: (value) {
                                    setState(() => _acceptedTerms = value ?? false);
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
                    onPressed: (_isSubmitting || !_acceptedTerms) ? null : _submitRegistration,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF003B73),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: _acceptedTerms ? 4 : 0,
                      shadowColor: const Color(0xFF003B73).withValues(alpha: 0.4),
                      minimumSize: const Size(double.infinity, 56),
                      disabledBackgroundColor: Colors.grey[300],
                      disabledForegroundColor: Colors.grey[600],
                    ),
                    child: _isSubmitting
                        ? const SizedBox(
                            height: 24,
                            width: 24,
                            child: CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              strokeWidth: 2.5,
                            ),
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
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
}
