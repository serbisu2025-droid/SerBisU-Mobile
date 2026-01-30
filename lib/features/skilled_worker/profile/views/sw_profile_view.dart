import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:serbisu/app/routes/app_routes.dart';
import 'package:serbisu/features/skilled_worker/support/views/support_view.dart';
import 'package:serbisu/features/common/login/sign_in_screen.dart';
import 'package:serbisu/features/skilled_worker/dashboard/views/personal_information_view.dart';
import 'package:serbisu/features/skilled_worker/dashboard/views/qr_code_view.dart';
import 'package:serbisu/features/skilled_worker/dashboard/views/business_information_view.dart';
import 'package:serbisu/features/skilled_worker/services/views/my_services_view.dart';
import 'package:serbisu/features/skilled_worker/services/views/working_hours_view.dart';
import 'package:serbisu/features/skilled_worker/services/views/service_area_view.dart';
import 'package:serbisu/features/skilled_worker/services/views/pricing_view.dart';
import 'package:serbisu/features/skilled_worker/dashboard/views/privacy_policy_view.dart';
import 'package:serbisu/features/skilled_worker/dashboard/views/terms_of_service_view.dart';
import 'package:serbisu/features/skilled_worker/services/views/gallery_view.dart';
import 'package:serbisu/features/skilled_worker/reviews/views/reviews_view.dart';
import 'package:serbisu/features/skilled_worker/jobs/views/booking_history_view.dart';
import 'package:serbisu/core/services/auth_service.dart';
import 'package:shimmer/shimmer.dart';
import 'package:unicons/unicons.dart';
import 'package:serbisu/core/utils/back_button_handler.dart';
import 'package:serbisu/core/widgets/lottie_loading.dart';
import 'package:settings_ui/settings_ui.dart';

class SWProfileScreen extends StatefulWidget {
  const SWProfileScreen({super.key});

  @override
  State<SWProfileScreen> createState() => _SWProfileScreenState();
}

class _SWProfileScreenState extends State<SWProfileScreen>
    with WidgetsBindingObserver {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AuthService _authService = AuthService();

  bool _isLoading = true;
  Map<String, dynamic> _userData = {};
  String _email = '';

  @override
  void initState() {
    super.initState();
    _loadUserData();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _loadUserData() async {
    setState(() => _isLoading = true);

    try {
      final user = _auth.currentUser;
      if (user != null) {
        // Set email from auth
        setState(() => _email = user.email ?? '');

        final doc =
            await _firestore.collection('skilled_workers').doc(user.uid).get();
        if (doc.exists) {
          setState(() {
            _userData = doc.data() ?? {};
          });
        }
      }
    } catch (e) {
      // Handle error silently
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _signOut() async {
    if (!mounted) return;
    Get.dialog(
      PopScope(
        canPop: false,
        child: Scaffold(
          backgroundColor: Colors.white,
          body: Center(
            child: LottieLoading(size: 160, message: 'Logging out...'),
          ),
        ),
      ),
      barrierDismissible: false,
    );
    try {
      await _authService.signOut();
    } catch (e) {
      // Still navigate to sign-in on error
    } finally {
      if (Get.isDialogOpen == true) {
        Get.back(closeOverlays: true);
      }
      Get.offAllNamed(AppRoutes.signIn);
    }
  }

  void _showLogoutConfirmationDialog() {
    showDialog(
      context: context,
      builder: (context) => _buildLogoutDialog(context),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BackButtonHandler(
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FA),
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
            'Account',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        body: _isLoading
            ? _buildSkeletonUI()
            : SettingsList(
                physics: const AlwaysScrollableScrollPhysics(),
                lightTheme: const SettingsThemeData(
                  settingsListBackground: Color(0xFFF8F9FA),
                  settingsSectionBackground: Colors.white,
                  dividerColor: Colors.transparent,
                ),
                sections: [
                  // Profile Header & Stats
                  CustomSettingsSection(
                    child: Column(
                      children: [
                        Container(
                          color: Colors.white,
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color:
                                            Colors.black.withValues(alpha: 0.1),
                                        width: 2,
                                      ),
                                    ),
                                    child: CircleAvatar(
                                      radius: 35,
                                      backgroundColor: Colors.grey[200],
                                      backgroundImage:
                                          _userData['profileImage'] != null &&
                                                  _userData['profileImage']
                                                      .toString()
                                                      .isNotEmpty
                                              ? NetworkImage(
                                                  _userData['profileImage'])
                                              : null,
                                      child: _userData['profileImage'] ==
                                                  null ||
                                              _userData['profileImage']
                                                  .toString()
                                                  .isEmpty
                                          ? Icon(
                                              _userData['serviceInfo']
                                                          ?['workerType'] ==
                                                      'Freelancer'
                                                  ? Icons.person
                                                  : Icons.business,
                                              size: 40,
                                              color: const Color(0xFF003B73),
                                            )
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(width: 20),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _userData['personalInfo']
                                                  ?['fullName'] ??
                                              'Skilled Worker',
                                          style: GoogleFonts.poppins(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.black,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          _email,
                                          style: GoogleFonts.poppins(
                                            fontSize: 14,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        // Verification status badge
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _isVerified(_userData)
                                                ? const Color(0xFFE6F4EA)
                                                : const Color(0xFFFFF8E1),
                                            borderRadius:
                                                BorderRadius.circular(16),
                                            border: Border.all(
                                              color: _isVerified(_userData)
                                                  ? const Color(0xFF34A853)
                                                  : const Color(0xFFFFA000),
                                              width: 1,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                _isVerified(_userData)
                                                    ? Icons.verified_user
                                                    : Icons.pending,
                                                size: 14,
                                                color: _isVerified(_userData)
                                                    ? const Color(0xFF34A853)
                                                    : const Color(0xFFFFA000),
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                _isVerified(_userData)
                                                    ? 'Verified Account'
                                                    : 'Verification Pending',
                                                style: GoogleFonts.poppins(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w500,
                                                  color: _isVerified(_userData)
                                                      ? const Color(0xFF34A853)
                                                      : const Color(0xFFFFA000),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        // Stats row
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 16,
                          ),
                          color: Colors.white, // Keep background consistent
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _buildStatItem(
                                'Orders',
                                _userData['orders']?.toString() ?? '0',
                              ),
                              _buildRatingItem(
                                'Rating',
                                _getFormattedRating(_userData),
                                _getFormattedTotalRatings(_userData),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Account Settings
                  SettingsSection(
                    title: Text(
                      'Account Settings',
                      style: GoogleFonts.poppins(
                        fontSize: 16, // Matched size to previous
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF003B73),
                      ),
                    ),
                    tiles: [
                      SettingsTile.navigation(
                        leading:
                            _buildIcon(UniconsLine.edit_alt, Colors.blueAccent),
                        title: Text(
                          'Edit Profile',
                          style: GoogleFonts.poppins(fontSize: 16),
                        ),
                        onPressed: (context) async {
                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const PersonalInformationScreen(),
                            ),
                          );
                          if (result == true) {
                            _loadUserData();
                          }
                        },
                      ),
                      if (_userData['serviceInfo']?['workerType'] !=
                          'Freelancer')
                        SettingsTile.navigation(
                          leading:
                              _buildIcon(UniconsLine.building, Colors.orange),
                          title: Text(
                            'Business Information',
                            style: GoogleFonts.poppins(fontSize: 16),
                          ),
                          onPressed: (context) async {
                            final result = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const BusinessInformationScreen(),
                              ),
                            );
                            if (result == true) {
                              _loadUserData();
                            }
                          },
                        ),
                      SettingsTile.navigation(
                        leading: _buildIcon(UniconsLine.history, Colors.purple),
                        title: Text(
                          'Booking History',
                          style: GoogleFonts.poppins(fontSize: 16),
                        ),
                        onPressed: (context) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const SWBookingHistoryScreen(),
                            ),
                          );
                        },
                      ),
                      SettingsTile.navigation(
                        leading: _buildIcon(UniconsLine.star, Colors.amber),
                        title: Text(
                          'Reviews & Ratings',
                          style: GoogleFonts.poppins(fontSize: 16),
                        ),
                        onPressed: (context) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const ReviewsScreen(),
                            ),
                          );
                        },
                      ),
                      SettingsTile.navigation(
                        leading:
                            _buildIcon(UniconsLine.qrcode_scan, Colors.black),
                        title: Text(
                          'My QR Code',
                          style: GoogleFonts.poppins(fontSize: 16),
                        ),
                        onPressed: (context) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  QRCodeScreen(userData: _userData),
                            ),
                          );
                        },
                      ),
                    ],
                  ),

                  // Skilled Worker
                  SettingsSection(
                    title: Text(
                      'Skilled Worker',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF003B73),
                      ),
                    ),
                    tiles: [
                      SettingsTile.navigation(
                        leading: _buildIcon(UniconsLine.wrench, Colors.teal),
                        title: Text(
                          'My Services',
                          style: GoogleFonts.poppins(fontSize: 16),
                        ),
                        onPressed: (context) async {
                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const MyServicesScreen(),
                            ),
                          );
                          if (result == true) {
                            _loadUserData();
                          }
                        },
                      ),
                      SettingsTile.navigation(
                        leading: _buildIcon(UniconsLine.clock, Colors.indigo),
                        title: Text(
                          'Availability',
                          style: GoogleFonts.poppins(fontSize: 16),
                        ),
                        onPressed: (context) async {
                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const WorkingHoursScreen(),
                            ),
                          );
                          if (result == true) {
                            _loadUserData();
                          }
                        },
                      ),
                      SettingsTile.navigation(
                        leading: _buildIcon(UniconsLine.map_marker, Colors.red),
                        title: Text(
                          'Service Area',
                          style: GoogleFonts.poppins(fontSize: 16),
                        ),
                        onPressed: (context) async {
                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const ServiceAreaScreen(),
                            ),
                          );
                          if (result == true) {
                            _loadUserData();
                          }
                        },
                      ),
                      SettingsTile.navigation(
                        leading:
                            _buildIcon(UniconsLine.dollar_alt, Colors.green),
                        title: Text(
                          'Pricing',
                          style: GoogleFonts.poppins(fontSize: 16),
                        ),
                        onPressed: (context) async {
                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const PricingScreen(),
                            ),
                          );
                          if (result == true) {
                            _loadUserData();
                          }
                        },
                      ),
                      SettingsTile.navigation(
                        leading:
                            _buildIcon(UniconsLine.image, Colors.deepPurple),
                        title: Text(
                          'Gallery',
                          style: GoogleFonts.poppins(fontSize: 16),
                        ),
                        onPressed: (context) async {
                          final result = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const GalleryScreen(),
                            ),
                          );
                          if (result == true) {
                            _loadUserData();
                          }
                        },
                      ),
                    ],
                  ),

                  // Support
                  SettingsSection(
                    title: Text(
                      'Support',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF003B73),
                      ),
                    ),
                    tiles: [
                      SettingsTile.navigation(
                        leading:
                            _buildIcon(UniconsLine.comment_dots, Colors.cyan),
                        title: Text(
                          'Contact Support',
                          style: GoogleFonts.poppins(fontSize: 16),
                        ),
                        onPressed: (context) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const ContactSupportScreen(),
                            ),
                          );
                        },
                      ),
                      SettingsTile.navigation(
                        leading:
                            _buildIcon(UniconsLine.info_circle, Colors.grey),
                        title: Text(
                          'Privacy Policy',
                          style: GoogleFonts.poppins(fontSize: 16),
                        ),
                        onPressed: (context) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const PrivacyPolicyScreen(),
                            ),
                          );
                        },
                      ),
                      SettingsTile.navigation(
                        leading:
                            _buildIcon(UniconsLine.file_alt, Colors.blueGrey),
                        title: Text(
                          'Terms of Service',
                          style: GoogleFonts.poppins(fontSize: 16),
                        ),
                        onPressed: (context) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const TermsOfServiceScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),

                  // Logout
                  SettingsSection(
                    title: Text(
                      'Account',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF003B73),
                      ),
                    ),
                    tiles: [
                      SettingsTile.navigation(
                        leading: _buildIcon(UniconsLine.signout, Colors.red),
                        title: Text(
                          'Log out',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            color: Colors.red,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onPressed: (context) {
                          _showLogoutConfirmationDialog();
                        },
                      ),
                    ],
                  ),

                  // Version
                  CustomSettingsSection(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 20, bottom: 50),
                      child: Center(
                        child: Text(
                          'Version 1.0.0',
                          style: GoogleFonts.poppins(
                            color: Colors.black,
                            fontSize: 14,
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

  Widget _buildIcon(IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        shape: BoxShape.circle,
      ),
      child: Icon(
        icon,
        color: color,
        size: 20,
      ),
    );
  }

  // ... rest of the existing methods ...

  Widget _buildSkeletonUI() {
    return SingleChildScrollView(
      child: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Row(
                  children: [
                    Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Container(
                        width: 70,
                        height: 70,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Shimmer.fromColors(
                            baseColor: Colors.grey[300]!,
                            highlightColor: Colors.grey[100]!,
                            child: Container(
                              width: 150,
                              height: 24,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Shimmer.fromColors(
                            baseColor: Colors.grey[300]!,
                            highlightColor: Colors.grey[100]!,
                            child: Container(
                              width: 120,
                              height: 16,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ...List.generate(4, (index) => _buildSkeletonSection()),
        ],
      ),
    );
  }

  Widget _buildSkeletonSection() {
    return Container(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Container(
              width: 120,
              height: 20,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          ...List.generate(
            2,
            (index) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  Shimmer.fromColors(
                    baseColor: Colors.grey[300]!,
                    highlightColor: Colors.grey[100]!,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Shimmer.fromColors(
                      baseColor: Colors.grey[300]!,
                      highlightColor: Colors.grey[100]!,
                      child: Container(
                        height: 16,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogoutDialog(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF003B73).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                UniconsLine.signout,
                color: const Color(0xFF003B73),
                size: 32,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Logout',
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF1E1E1E),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Are you sure you want to logout?',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey[600]),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      side: const BorderSide(color: Color(0xFF003B73)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      'Cancel',
                      style: GoogleFonts.poppins(
                        color: const Color(0xFF003B73),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {
                      // First pop the dialog, then sign out
                      Navigator.pop(context);
                      _signOut();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF003B73),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      'Logout',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w500),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Helper methods
  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.poppins(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF003B73),
          ),
        ),
        Text(
          label,
          style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey[600]),
        ),
      ],
    );
  }

  Widget _buildRatingItem(String label, String value, int totalRatings) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Colors.amber[700],
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.star, color: Colors.amber, size: 20),
          ],
        ),
        Text(
          '$label (${totalRatings > 0 ? '$totalRatings ${totalRatings == 1 ? 'review' : 'reviews'}' : 'No reviews yet'})',
          style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey[600]),
        ),
      ],
    );
  }

  // Helper to safely get rating as double
  double _getRatingValue(Map<String, dynamic> userData) {
    if (!userData.containsKey('rating')) return 0.0;

    final rating = userData['rating'];
    if (rating is double) return rating;
    if (rating is int) return rating.toDouble();
    if (rating is String) return double.tryParse(rating) ?? 0.0;
    return 0.0;
  }

  // Helper to safely get total ratings as int
  int _getTotalRatingsValue(Map<String, dynamic> userData) {
    if (!userData.containsKey('totalRatings')) return 0;

    final totalRatings = userData['totalRatings'];
    if (totalRatings is int) return totalRatings;
    if (totalRatings is String) return int.tryParse(totalRatings) ?? 0;
    return 0;
  }

  // Format rating for display
  String _getFormattedRating(Map<String, dynamic> userData) {
    return _getRatingValue(userData).toStringAsFixed(1);
  }

  // Get total ratings value for display
  int _getFormattedTotalRatings(Map<String, dynamic> userData) {
    return _getTotalRatingsValue(userData);
  }

  // Helper to check if the Skilled Worker account is verified
  bool _isVerified(Map<String, dynamic> userData) {
    // Check the status field, which is set by the admin when verifying
    final status = userData['status'];

    // Return true if status is 'verified', false for any other status (pending, rejected, etc.)
    return status == 'verified';
  }
}
