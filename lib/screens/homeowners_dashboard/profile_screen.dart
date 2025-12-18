import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../auth/sign_in_screen.dart';
import 'edit_profile_screen.dart';
import 'package:unicons/unicons.dart';
import 'package:shimmer/shimmer.dart';
import 'scan_verification_screen.dart';
import 'favorites_screen.dart';
import 'booking_history_screen.dart'; // Added for AppLifecycleObserver
import 'contact_support_screen.dart';
import 'package:get_x/get.dart';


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
    WidgetsBinding.instance.addObserver(AppLifecycleObserver(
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
    ));
  }

  @override
  void dispose() {
    // Remove app lifecycle observer
    WidgetsBinding.instance.removeObserver(AppLifecycleObserver(
      onBackground: () async {},
      onForeground: () async {},
    ));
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
          : SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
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
                                  color: Colors.black.withValues(alpha: 0.1),
                                  width: 2,
                                ),
                              ),
                              child: CircleAvatar(
                                radius: 35,
                                backgroundColor: Colors.grey[200],
                                backgroundImage: _profileImageUrl.isNotEmpty
                                    ? NetworkImage(_profileImageUrl) as ImageProvider
                                    : null,
                                child: _profileImageUrl.isEmpty
                                    ? Icon(
                                        UniconsLine.user,
                                        size: 40,
                                        color: const Color(0xFF003B73),
                                      )
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 20),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (_fullName.isNotEmpty)
                                    Text(
                                      _fullName,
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
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Account Settings Section
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Account Settings',
                          style: GoogleFonts.poppins(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),

                  _buildMenuItem(
                    icon: UniconsLine.edit_alt,
                    title: 'Edit Profile',
                    onTap: () async {
                      final currentContext = context;
                      final user = _auth.currentUser;
                      if (user != null) {
                        try {
                          await _firestore
                              .collection('homeowners')
                              .doc(user.uid)
                              .get();
                        } catch (e) {
                          debugPrint('Error pre-fetching user data: $e');
                        }
                      }

                      if (!mounted || !currentContext.mounted) return;

                      Navigator.push(
                        currentContext,
                        MaterialPageRoute(
                          builder: (context) => const EditProfileScreen(),
                        ),
                      ).then((_) => _loadUserData());
                    },
                    showDivider: true,
                  ),

                  _buildMenuItem(
                    icon: UniconsLine.history,
                    title: 'Booking History',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const BookingHistoryScreen(),
                        ),
                      );
                    },
                    showDivider: true,
                  ),
                  _buildMenuItem(
                    icon: UniconsLine.heart,
                    title: 'My Favorites',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const FavoritesScreen(),
                        ),
                      );
                    },
                    showDivider: true,
                  ),

                  // Service Provider Section
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Service Provider',
                          style: GoogleFonts.poppins(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),

                  _buildMenuItem(
                    icon: UniconsLine.qrcode_scan,
                    title: 'Scan Verification',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const ScanVerificationScreen(),
                        ),
                      );
                    },
                    showDivider: true,
                  ),

                  // Support Section
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Support',
                          style: GoogleFonts.poppins(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                            color: Colors.black,
                          ),
                        ),
                      ],
                    ),
                  ),

                  _buildMenuItem(
                    icon: UniconsLine.info_circle,
                    title: 'Visit Our Website',
                    onTap: () async {
                      final Uri url = Uri.parse('https://serbisu-playstore.web.app/'); //TODO: Change to the actual website
                      if (await canLaunchUrl(url)) {
                        await launchUrl(url);
                      }
                    },
                    showDivider: true,
                  ),
                  _buildMenuItem(
                    icon: UniconsLine.comment_dots,
                    title: 'Contact Support',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const ContactSupportScreen(),
                        ),
                      );
                    },
                    showDivider: true,
                  ),

                  // Logout Button
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.black, width: 1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: TextButton(
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (context) => _buildLogoutDialog(context),
                          );
                        },
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          'Log out',
                          style: GoogleFonts.poppins(
                            color: Colors.black,
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Version Text
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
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
                  
                  // Extra space at bottom to ensure scrollability
                  const SizedBox(height: 100),
                ],
              ),
            ),
    );
  }


  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool showDivider = false,
  }) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 24,
                  color: Colors.black,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      color: Colors.black,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  color: Colors.grey[400],
                ),
              ],
            ),
          ),
        ),
        if (showDivider)
          Divider(
            height: 1,
            color: Colors.grey[200],
            indent: 20,
            endIndent: 20,
          ),
      ],
    );
  }

  Widget _buildLogoutDialog(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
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
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Get.back(),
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
                                      final currentContext = context;
                                      try {
                                        final user = _auth.currentUser;
                                        if (user != null) {
                                          final userData = await _firestore
                                              .collection('homeowners')
                                              .doc(user.uid)
                                              .get();
                                          
                                          // First log the logout event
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
                                              'displayName': userData.exists ? 
                                                  '${userData.data()?['firstName'] ?? ''} ${userData.data()?['lastName'] ?? ''}' : '',
                                              'userType': 'Homeowner',
                                              'deviceInfo': 'Mobile Device'
                                            }
                                          });
                                          
                                          // Then update status to offline
                                          await _updateUserOfflineStatus();
                                        }
                                        
                                        // Finally sign out
                                        await _auth.signOut();
                                        
                                        if (currentContext.mounted) {
                                          Navigator.of(currentContext).pushAndRemoveUntil(
                                            MaterialPageRoute(
                                              builder: (context) => const SignInScreen(),
                                            ),
                                            (route) => false,
                                          );
                                        }
                                      } catch (e) {
                                        debugPrint('Error during logout: $e');
                                        // Still try to sign out even if logging failed
                                        await _auth.signOut();
                                        if (currentContext.mounted) {
                                          Navigator.of(currentContext).pushAndRemoveUntil(
                                            MaterialPageRoute(
                                              builder: (context) => const SignInScreen(),
                                            ),
                                            (route) => false,
                                          );
                                        }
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
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w500,
                      ),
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
}
