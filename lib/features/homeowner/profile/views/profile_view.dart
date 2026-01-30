import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:serbisu/app/routes/app_routes.dart';
import 'package:serbisu/core/utils/app_lifecycle_observer.dart';
import 'package:serbisu/core/widgets/lottie_loading.dart';
import 'package:serbisu/features/homeowner/booking/views/booking_history_view.dart';
import 'package:serbisu/features/homeowner/favorites/views/favorites_view.dart';
import 'package:serbisu/features/homeowner/profile/views/edit_profile_view.dart';
import 'package:serbisu/features/homeowner/support/views/contact_support_view.dart';
import 'package:serbisu/features/homeowner/support/views/scan_verification_view.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:unicons/unicons.dart';
import 'package:shimmer/shimmer.dart';
import 'package:settings_ui/settings_ui.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with AutomaticKeepAliveClientMixin {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isLoading = true;
  String _email = '';
  String _fullName = '';
  String _profileImageUrl = '';
  bool _hasLoadedInitialData = false;

  @override
  bool get wantKeepAlive => true; // Keep the state alive when switching tabs

  // Add this function to update user status to offline
  Future<void> _updateUserOfflineStatus() async {
    final user = _auth.currentUser;
    if (user != null) {
      try {
        await _firestore.collection('homeowners').doc(user.uid).update({
          'isOnline': false,
          'lastSeen': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint('Error updating offline status: $e');
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _loadUserData();

    // Add app lifecycle observer
    WidgetsBinding.instance.addObserver(
      AppLifecycleObserver(
        onBackground: () async {
          await _updateUserOfflineStatus();
        },
        onForeground: () async {
          final user = _auth.currentUser;
          if (user != null) {
            try {
              await _firestore.collection('homeowners').doc(user.uid).update({
                'isOnline': true,
                'lastSeen': FieldValue.serverTimestamp(),
              });
            } catch (e) {
              debugPrint('Error updating online status: $e');
            }
          }
        },
      ),
    );
  }

  @override
  void dispose() {
    // Remove app lifecycle observer
    WidgetsBinding.instance.removeObserver(
      AppLifecycleObserver(
        onBackground: () async {},
        onForeground: () async {},
      ),
    );
    super.dispose();
  }

  Future<void> _loadUserData() async {
    if (!mounted) return;

    // Only show loading indicator on first load
    if (!_hasLoadedInitialData) {
      setState(() => _isLoading = true);
    }

    try {
      final user = _auth.currentUser;
      if (user != null) {
        // Set email from auth
        setState(() => _email = user.email ?? '');

        // Use _firestore to get user's name and profile image
        final userDoc =
            await _firestore.collection('homeowners').doc(user.uid).get();
        if (userDoc.exists) {
          final data = userDoc.data();
          if (data != null) {
            setState(() {
              _fullName =
                  '${data['firstName'] ?? ''} ${data['lastName'] ?? ''}'.trim();
              _profileImageUrl = data['profileImageUrl'] ?? '';
            });
          }
        } else {
          debugPrint('User profile not found in Firestore');
        }
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasLoadedInitialData = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          'Account',
          style: GoogleFonts.poppins(
            color: Colors.black,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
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
                // User Profile Header
                CustomSettingsSection(
                  child: Container(
                    padding: const EdgeInsets.all(24),
                    color: Colors.white,
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF003B73),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF003B73)
                                    .withValues(alpha: 0.3),
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: CircleAvatar(
                                  radius: 35,
                                  backgroundColor: Colors.grey[200],
                                  backgroundImage: _profileImageUrl.isNotEmpty
                                      ? NetworkImage(_profileImageUrl)
                                      : null,
                                  child: _profileImageUrl.isEmpty
                                      ? Icon(
                                          UniconsLine.user,
                                          size: 35,
                                          color: const Color(0xFF003B73),
                                        )
                                      : null,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _fullName.isNotEmpty
                                          ? _fullName
                                          : "Homeowner",
                                      style: GoogleFonts.poppins(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _email,
                                      style: GoogleFonts.poppins(
                                        color:
                                            Colors.white.withValues(alpha: 0.8),
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.amber,
                                  borderRadius: BorderRadius.circular(50),
                                ),
                                child: IconButton(
                                  icon: const Icon(UniconsLine.edit_alt,
                                      color: Colors.white),
                                  onPressed: () async {
                                    final currentContext = context;
                                    final user = _auth.currentUser;
                                    if (user != null) {
                                      try {
                                        await _firestore
                                            .collection('homeowners')
                                            .doc(user.uid)
                                            .get();
                                      } catch (e) {
                                        debugPrint(
                                            'Error pre-fetching user data: $e');
                                      }
                                    }
                                    if (!mounted || !currentContext.mounted)
                                      return;
                                    Navigator.push(
                                      currentContext,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            const EditProfileScreen(),
                                      ),
                                    ).then((_) => _loadUserData());
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Account Settings
                SettingsSection(
                  title: Text(
                    'Account Settings',
                    style: GoogleFonts.poppins(
                      color: const Color(0xFF003B73),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  tiles: [
                    SettingsTile.navigation(
                      leading: _buildIcon(UniconsLine.history, Colors.purple),
                      title: Text(
                        'Booking History',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: const Color(0xFF1E1E1E),
                        ),
                      ),
                      description: Text(
                        'View your past bookings',
                        style: GoogleFonts.poppins(fontSize: 12),
                      ),
                      onPressed: (context) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const BookingHistoryScreen(),
                          ),
                        );
                      },
                    ),
                    SettingsTile.navigation(
                      leading: _buildIcon(UniconsLine.heart, Colors.pink),
                      title: Text(
                        'My Favorites',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: const Color(0xFF1E1E1E),
                        ),
                      ),
                      description: Text(
                        'View your favorite workers',
                        style: GoogleFonts.poppins(fontSize: 12),
                      ),
                      onPressed: (context) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const FavoritesScreen(),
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
                      color: const Color(0xFF003B73),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  tiles: [
                    SettingsTile.navigation(
                      leading:
                          _buildIcon(UniconsLine.qrcode_scan, Colors.black),
                      title: Text(
                        'Scan Verification',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: const Color(0xFF1E1E1E),
                        ),
                      ),
                      description: Text(
                        'Verify worker QR code',
                        style: GoogleFonts.poppins(fontSize: 12),
                      ),
                      onPressed: (context) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                const ScanVerificationScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),

                // Support
                SettingsSection(
                  title: Text(
                    'Support',
                    style: GoogleFonts.poppins(
                      color: const Color(0xFF003B73),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  tiles: [
                    SettingsTile.navigation(
                      leading: _buildIcon(UniconsLine.globe, Colors.blue),
                      title: Text(
                        'Visit Our Website',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: const Color(0xFF1E1E1E),
                        ),
                      ),
                      description: Text(
                        'Check our latest updates',
                        style: GoogleFonts.poppins(fontSize: 12),
                      ),
                      onPressed: (context) async {
                        final Uri url =
                            Uri.parse('https://serbisu-playstore.web.app/');
                        if (await canLaunchUrl(url)) {
                          await launchUrl(url);
                        }
                      },
                    ),
                    SettingsTile.navigation(
                      leading:
                          _buildIcon(UniconsLine.comment_dots, Colors.orange),
                      title: Text(
                        'Contact Support',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: const Color(0xFF1E1E1E),
                        ),
                      ),
                      description: Text(
                        'Get help with your issues',
                        style: GoogleFonts.poppins(fontSize: 12),
                      ),
                      onPressed: (context) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ContactSupportScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),

                // Account
                SettingsSection(
                  title: Text(
                    'Account',
                    style: GoogleFonts.poppins(
                      color: const Color(0xFF003B73),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  tiles: [
                    SettingsTile.navigation(
                      leading: _buildIcon(UniconsLine.signout, Colors.red),
                      title: Text(
                        'Sign Out',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: Colors.red,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      description: Text(
                        'Log out from the app',
                        style: GoogleFonts.poppins(fontSize: 12),
                      ),
                      onPressed: (context) {
                        showDialog(
                          context: context,
                          builder: (context) => _buildLogoutDialog(context),
                        );
                      },
                    ),
                  ],
                ),

                CustomSettingsSection(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 20, bottom: 50),
                    child: Center(
                      child: Text(
                        'Version 1.0.0',
                        style: GoogleFonts.poppins(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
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
                    onPressed: () async {
                      Get.back();
                      Get.dialog(
                        PopScope(
                          canPop: false,
                          child: Scaffold(
                            backgroundColor: Colors.white,
                            body: Center(
                              child: LottieLoading(
                                size: 160,
                                message: 'Logging out...',
                              ),
                            ),
                          ),
                        ),
                        barrierDismissible: false,
                      );
                      try {
                        final user = _auth.currentUser;
                        if (user != null) {
                          final userData = await _firestore
                              .collection('homeowners')
                              .doc(user.uid)
                              .get();

                          await _firestore.collection('logs').add({
                            'userId': user.uid,
                            'event': 'User Logout',
                            'level': 'INFO',
                            'category': 'Authentication',
                            'source': 'Mobile App',
                            'ipAddress': 'Mobile Device',
                            'userAgent': 'Flutter App',
                            'timestamp': FieldValue.serverTimestamp(),
                            'details': {
                              'email': user.email,
                              'displayName': userData.exists
                                  ? '${userData.data()?['firstName'] ?? ''} ${userData.data()?['lastName'] ?? ''}'
                                  : '',
                              'userType': 'Homeowner',
                              'deviceInfo': 'Mobile Device',
                            },
                          });

                          await _updateUserOfflineStatus();
                        }
                        await _auth.signOut();
                      } catch (e) {
                        debugPrint('Error during logout: $e');
                        await _auth.signOut();
                      } finally {
                        if (Get.isDialogOpen == true) {
                          Get.back(closeOverlays: true);
                        }
                        Get.offAllNamed(AppRoutes.signIn);
                      }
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
}
