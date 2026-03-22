import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:serbisu/features/homeowner/dashboard/views/dashboard_view.dart';
import '../role_selection/role_selection.dart';
import '../register/sign_up_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:serbisu/features/skilled_worker/dashboard/views/dashboard_view.dart';
import 'package:sign_in_button/sign_in_button.dart';
import '../forgot_password/forgot_password_screen.dart';
import '../../../core/services/auth_service.dart';
import 'package:unicons/unicons.dart';
import 'dart:io';
import 'dart:convert';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;

import 'package:serbisu/core/constants/app_animations.dart';
import 'package:serbisu/core/widgets/lottie_loading.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _rememberMe = true;
  final _authService = AuthService();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _updateUserOnlineStatus(String userId) async {
    try {
      // Check if user is a homeowner
      final homeownerDoc = await FirebaseFirestore.instance
          .collection('homeowners')
          .doc(userId)
          .get();

      if (homeownerDoc.exists) {
        // Update homeowner's online status
        await FirebaseFirestore.instance
            .collection('homeowners')
            .doc(userId)
            .update({
          'isOnline': true,
          'lastSeen': FieldValue.serverTimestamp(),
        });
        debugPrint('Homeowner online status updated');
      } else {
        // Check if user is a Skilled Worker
        final skilledWorkerDoc = await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(userId)
            .get();

        if (skilledWorkerDoc.exists) {
          // Update Skilled Worker's online status
          await FirebaseFirestore.instance
              .collection('skilled_workers')
              .doc(userId)
              .update({
            'isOnline': true,
            'lastSeen': FieldValue.serverTimestamp(),
          });
          debugPrint('Skilled Worker online status updated');
        }
      }
    } catch (e) {
      debugPrint('Error updating online status: $e');
    }
  }

  // Get both public and local IP addresses
  Future<Map<String, String>> _getDeviceIpAddresses() async {
    final result = {
      'publicIp': 'unknown',
      'localIp': 'unknown',
    };

    // Get local IP first (this is more reliable)
    result['localIp'] = await _getLocalIpAddress();

    // Then try to get public IP
    result['publicIp'] = await _getPublicIpAddress();

    debugPrint(
        'Device IP addresses - Public: ${result['publicIp']}, Local: ${result['localIp']}');
    return result;
  }

  // Get public IP address using external services
  Future<String> _getPublicIpAddress() async {
    try {
      // Try multiple IP services in case one fails
      final services = [
        'https://api.ipify.org?format=json',
        'https://api.myip.com',
        'https://ipinfo.io/json'
      ];

      for (final service in services) {
        try {
          final response = await http
              .get(Uri.parse(service))
              .timeout(const Duration(seconds: 3));

          if (response.statusCode == 200) {
            final data = json.decode(response.body);

            // Different services have different response formats
            if (data.containsKey('ip')) {
              return data['ip'];
            } else if (data.containsKey('query')) {
              return data['query'];
            } else if (data.containsKey('ipAddress')) {
              return data['ipAddress'];
            }
          }
        } catch (e) {
          debugPrint('Error getting IP from $service: $e');
          // Continue to the next service
          continue;
        }
      }

      return 'unknown';
    } catch (e) {
      debugPrint('Error getting public IP address: $e');
      return 'unknown';
    }
  }

  // Get local IP address
  Future<String> _getLocalIpAddress() async {
    try {
      // This will get the local IP, not the public one
      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.IPv4,
      );

      // Try to find WiFi interface first (more useful for mobile devices)
      for (var interface in interfaces) {
        // Common WiFi interface names
        if (interface.name.toLowerCase().contains('wlan') ||
            interface.name.toLowerCase().contains('wifi') ||
            interface.name.toLowerCase().contains('wifi')) {
          for (var addr in interface.addresses) {
            if (!addr.isLoopback) {
              return addr.address;
            }
          }
        }
      }

      // If no WiFi interface found, use any non-loopback address
      for (var interface in interfaces) {
        for (var addr in interface.addresses) {
          if (!addr.isLoopback) {
            return addr.address;
          }
        }
      }

      return 'unknown';
    } catch (e) {
      debugPrint('Error getting local IP address: $e');
      return 'unknown';
    }
  }

  // Log login activity to Firestore logs collection
  Future<void> _logLoginActivity(String userId, String email,
      {bool isGoogle = false}) async {
    try {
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

      // Get IP addresses (both public and local)
      final ipAddresses = await _getDeviceIpAddresses();
      final publicIp = ipAddresses['publicIp'] ?? 'unknown';
      final localIp = ipAddresses['localIp'] ?? 'unknown';

      debugPrint('Device IP addresses - Public: $publicIp, Local: $localIp');

      // Create log entry
      await FirebaseFirestore.instance.collection('logs').add({
        'userId': userId,
        'event': 'User login',
        'level': 'INFO',
        'category': 'Authentication',
        'source': 'Mobile App',
        'timestamp': FieldValue.serverTimestamp(),
        'deviceId': deviceId,
        'ipAddress':
            publicIp, // Keep the main ipAddress field as public IP for compatibility
        'localIpAddress': localIp, // Add a new field for local IP
        'userAgent': 'SerBisU Mobile App', // Fix: Missing closing parenthesis
        'details': {
          'email': email,
          'loginMethod': isGoogle ? 'Google' : 'Email/Password',
          'deviceInfo': deviceModel,
          'platform': Platform.isAndroid
              ? 'Android'
              : Platform.isIOS
                  ? 'iOS'
                  : 'Unknown',
          'userType': 'Unknown', // Will be updated after role check
          'publicIp': publicIp,
          'localIp': localIp,
          'networkInfo': {'publicIp': publicIp, 'localIp': localIp}
        }
      });

      debugPrint('Login activity logged successfully');
    } catch (e) {
      debugPrint('Error logging login activity: $e');
    }
  }

  // Update user type in logs
  Future<void> _updateUserTypeInLog(String userId, String userType) async {
    try {
      // Find the most recent login log for this user
      final querySnapshot = await FirebaseFirestore.instance
          .collection('logs')
          .where('userId', isEqualTo: userId)
          .where('event', isEqualTo: 'User login')
          .orderBy('timestamp', descending: true)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final logId = querySnapshot.docs.first.id;
        await FirebaseFirestore.instance
            .collection('logs')
            .doc(logId)
            .update({'details.userType': userType});
        debugPrint('User type updated in log');
      }
    } catch (e) {
      debugPrint('Error updating user type in log: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    // Set up listener for app lifecycle changes
    WidgetsBinding.instance.addObserver(AppLifecycleObserver(
      onBackground: () async {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          try {
            // Check if user is a homeowner
            final homeownerDoc = await FirebaseFirestore.instance
                .collection('homeowners')
                .doc(user.uid)
                .get();

            if (homeownerDoc.exists) {
              await FirebaseFirestore.instance
                  .collection('homeowners')
                  .doc(user.uid)
                  .update({
                'isOnline': false,
                'lastSeen': FieldValue.serverTimestamp(),
              });
            } else {
              // Check if user is a Skilled Worker
              final skilledWorkerDoc = await FirebaseFirestore.instance
                  .collection('skilled_workers')
                  .doc(user.uid)
                  .get();

              if (skilledWorkerDoc.exists) {
                await FirebaseFirestore.instance
                    .collection('skilled_workers')
                    .doc(user.uid)
                    .update({
                  'isOnline': false,
                  'lastSeen': FieldValue.serverTimestamp(),
                });
              }
            }
          } catch (e) {
            debugPrint('Error updating offline status: $e');
          }
        }
      },
      onForeground: () async {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          try {
            // Check if user is a homeowner
            final homeownerDoc = await FirebaseFirestore.instance
                .collection('homeowners')
                .doc(user.uid)
                .get();

            if (homeownerDoc.exists) {
              await FirebaseFirestore.instance
                  .collection('homeowners')
                  .doc(user.uid)
                  .update({
                'isOnline': true,
                'lastSeen': FieldValue.serverTimestamp(),
              });
            } else {
              // Check if user is a Skilled Worker
              final skilledWorkerDoc = await FirebaseFirestore.instance
                  .collection('skilled_workers')
                  .doc(user.uid)
                  .get();

              if (skilledWorkerDoc.exists) {
                await FirebaseFirestore.instance
                    .collection('skilled_workers')
                    .doc(user.uid)
                    .update({
                  'isOnline': true,
                  'lastSeen': FieldValue.serverTimestamp(),
                });
              }
            }
          } catch (e) {
            debugPrint('Error updating online status: $e');
          }
        }
      },
    ));
  }

  Future<void> _signInWithEmailAndPassword() async {
    if (_emailController.text.trim().isEmpty ||
        _passwordController.text.isEmpty) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            'Missing Information',
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
          ),
          content: const Text('Please fill in all fields'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      // Use AuthService instead of direct Firebase Auth
      await _authService.signInWithEmailAndPassword(
        _emailController.text.trim(),
        _passwordController.text.trim(),
      );

      // Check user role in Firestore
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && mounted) {
        // Check if email is verified
        if (!user.emailVerified) {
          // Sign out the user
          await FirebaseAuth.instance.signOut();

          // Show verification required dialog
          showDialog(
            // ignore: use_build_context_synchronously
            context: context,
            builder: (context) => AlertDialog(
              title: Text(
                'Email Verification Required',
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
              ),
              content: Text(
                'Please verify your email address before signing in. Check your email for a verification link.',
                style: GoogleFonts.poppins(fontSize: 14),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    // Navigate to sign up screen
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const SignUpScreen()),
                    );
                  },
                  child: Text(
                    'Go to Sign Up',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF003B73),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'OK',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF003B73),
                    ),
                  ),
                ),
              ],
            ),
          );
          return;
        }

        // Log login activity
        await _logLoginActivity(user.uid, _emailController.text.trim());

        try {
          // First check if user is a Skilled Worker
          final skilledWorkerDoc = await FirebaseFirestore.instance
              .collection('skilled_workers')
              .doc(user.uid)
              .get();

          // Then check if user is a homeowner
          final homeownerDoc = await FirebaseFirestore.instance
              .collection('homeowners')
              .doc(user.uid)
              .get();

          if (!mounted) return;

          if (skilledWorkerDoc.exists) {
            // Update user type in log
            await _updateUserTypeInLog(user.uid, 'Skilled Worker');

            // User is a Skilled Worker, navigate to Skilled Worker dashboard
            if (mounted) {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(
                    builder: (context) => const SkilledWorkerDashboard()),
                (route) => false,
              );
            }
          } else if (homeownerDoc.exists) {
            // Update user type in log
            await _updateUserTypeInLog(user.uid, 'Homeowner');

            await _updateUserOnlineStatus(user.uid);
            // User is a homeowner, navigate to homeowner dashboard
            if (mounted) {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => const HomeDashboard()),
                (route) => false,
              );
            }
          } else {
            // User needs to complete registration
            if (mounted) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const RoleSelectionScreen(),
                ),
              );
            }
          }
        } catch (e) {
          if (mounted) {
            showDialog(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(
                  'Error',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                ),
                content: Text('Error loading user profile: ${e.toString()}'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('OK'),
                  ),
                ],
              ),
            );
          }
        }
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String errorTitle = 'Sign In Error';
      String errorMessage = 'An error occurred during sign in';

      // Handle specific Firebase Auth errors
      switch (e.code) {
        case 'user-not-found':
          errorTitle = 'Account Not Found';
          errorMessage =
              'No account found with this email address. Please check your email or create a new account.';
          break;
        case 'wrong-password':
          errorTitle = 'Incorrect Password';
          errorMessage =
              'The password you entered is incorrect. Please try again or reset your password.';
          break;
        case 'invalid-email':
          errorTitle = 'Invalid Email';
          errorMessage = 'Please enter a valid email address.';
          break;
        case 'user-disabled':
          errorTitle = 'Account Disabled';
          errorMessage =
              'This account has been disabled. Please contact support for assistance.';
          break;
        case 'too-many-requests':
          errorTitle = 'Too Many Attempts';
          errorMessage =
              'Too many failed sign-in attempts. Please wait a few minutes before trying again.';
          break;
        case 'network-request-failed':
          errorTitle = 'Network Error';
          errorMessage = 'Please check your internet connection and try again.';
          break;
        case 'invalid-credential':
          errorTitle = 'Invalid Credentials';
          errorMessage =
              'The email or password you entered is incorrect. Please check your credentials and try again.';
          break;
        case 'account-exists-with-different-credential':
          errorTitle = 'Account Exists';
          errorMessage =
              'An account already exists with this email but different sign-in method. Please try signing in with Google or reset your password.';
          break;
        case 'operation-not-allowed':
          errorTitle = 'Sign In Disabled';
          errorMessage =
              'Email/password sign-in is currently disabled. Please contact support.';
          break;
        default:
          errorTitle = 'Sign In Error';
          errorMessage =
              e.message ?? 'An unexpected error occurred. Please try again.';
      }

      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            errorTitle,
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
          ),
          content: Text(
            errorMessage,
            style: GoogleFonts.poppins(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'OK',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF003B73),
                ),
              ),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;

      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            'Unexpected Error',
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
          ),
          content: Text(
            'An unexpected error occurred. Please try again later.',
            style: GoogleFonts.poppins(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'OK',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF003B73),
                ),
              ),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _isLoading = true);
    try {
      // Use AuthService instead of direct Google sign-in
      await _authService.signInWithGoogle();

      // Check user role in Firestore
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && mounted) {
        // Log login activity with Google
        await _logLoginActivity(user.uid, user.email ?? 'unknown',
            isGoogle: true);

        try {
          // First check if user is a Skilled Worker
          final skilledWorkerDoc = await FirebaseFirestore.instance
              .collection('skilled_workers')
              .doc(user.uid)
              .get();

          // Then check if user is a homeowner
          final homeownerDoc = await FirebaseFirestore.instance
              .collection('homeowners')
              .doc(user.uid)
              .get();

          if (!mounted) return;

          if (skilledWorkerDoc.exists) {
            // Update user type in log
            await _updateUserTypeInLog(user.uid, 'Skilled Worker');

            // User is a Skilled Worker, navigate to Skilled Worker dashboard
            if (mounted) {
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(
                    builder: (context) => const SkilledWorkerDashboard()),
                (route) => false,
              );
            }
          } else if (homeownerDoc.exists) {
            // Update user type in log
            await _updateUserTypeInLog(user.uid, 'Homeowner');

            await _updateUserOnlineStatus(user.uid);
            // User is a homeowner, navigate to homeowner dashboard
            // ignore: use_build_context_synchronously
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute(builder: (context) => const HomeDashboard()),
              (route) => false,
            );
          } else {
            // User needs to complete registration
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                  builder: (context) => const RoleSelectionScreen()),
            );
          }
        } catch (e) {
          if (mounted) {
            showDialog(
              context: context,
              builder: (context) => AlertDialog(
                title: Text(
                  'Error',
                  style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                ),
                content: Text('Error loading user profile: ${e.toString()}'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('OK'),
                  ),
                ],
              ),
            );
          }
        }
      }
    } catch (e) {
      if (!mounted) return;

      String errorTitle = 'Google Sign In Error';
      String errorMessage = 'Failed to sign in with Google. Please try again.';

      // Handle specific Google sign-in errors
      if (e.toString().contains('sign_in_canceled')) {
        errorTitle = 'Sign In Cancelled';
        errorMessage =
            'Google sign-in was cancelled. Please try again if you want to continue.';
      } else if (e.toString().contains('network_error')) {
        errorTitle = 'Network Error';
        errorMessage = 'Please check your internet connection and try again.';
      } else if (e.toString().contains('sign_in_failed')) {
        errorTitle = 'Sign In Failed';
        errorMessage =
            'Google sign-in failed. Please try again or use email/password sign-in.';
      }

      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            errorTitle,
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
          ),
          content: Text(
            errorMessage,
            style: GoogleFonts.poppins(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                'OK',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF003B73),
                ),
              ),
            ),
          ],
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
          children: [
            // Logo positioned independently - won't affect other elements
            Positioned(
              top: -50,
              left: -25.0,
              child: Image.asset(
                'assets/SerBisU.png',
                height: 250,
                width: 250,
              ),
            ),
            // Form content with fixed top offset
            SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Fixed spacing from top for form content
                    const SizedBox(height: 120),
                    Text(
                      'Skilled Services, Verified for You',
                      style: GoogleFonts.poppins(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.black,
                      ),
                    ),
                    const SizedBox(height: 40),
                    // Email field
                    TextField(
                      controller: _emailController,
                      decoration: InputDecoration(
                        hintText: 'E-Mail',
                        prefixIcon:
                            Icon(UniconsLine.envelope, color: Colors.grey[600]),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide:
                              BorderSide(color: const Color(0xFF003B73)),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Password field
                    TextField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        hintText: 'Password',
                        prefixIcon:
                            Icon(UniconsLine.lock, color: Colors.grey[600]),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePassword
                                ? UniconsLine.eye_slash
                                : UniconsLine.eye,
                            color: Colors.grey[600],
                          ),
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide:
                              BorderSide(color: const Color(0xFF003B73)),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 14),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Remember me and forgot password
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Checkbox(
                              value: _rememberMe,
                              onChanged: (value) {
                                setState(() {
                                  _rememberMe = value ?? true;
                                });
                              },
                              activeColor: const Color(0xFF003B73),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            Text(
                              'Remember Me',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const ForgotPasswordScreen(),
                              ),
                            );
                          },
                          style: TextButton.styleFrom(
                            foregroundColor: const Color(0xFF003B73),
                            padding: EdgeInsets.zero,
                            minimumSize: const Size(0, 0),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          child: Text(
                            'Forgot Password?',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 30),
                    // Sign in button
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            Color(0xFF1e40af), // #1e40af
                            Color(0xFF3b82f6), // #3b82f6
                          ],
                        ),
                        borderRadius: BorderRadius.all(Radius.circular(8)),
                      ),
                      child: ElevatedButton(
                        onPressed:
                            _isLoading ? null : _signInWithEmailAndPassword,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: 0,
                        ),
                        child: _isLoading
                            ? SizedBox(
                                height: 20,
                                width: 20,
                                child: AppLottie.asset(
                                  AppAnimations.loadingAnimation,
                                  width: 20,
                                  height: 20,
                                  repeat: true,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                'Sign In',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    // Create account button - now an outlined button
                    OutlinedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const SignUpScreen(),
                          ),
                        );
                      },
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF003B73),
                        side: const BorderSide(color: Color(0xFF003B73)),
                        minimumSize: const Size(double.infinity, 50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        'Create Account',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Row(
                      children: [
                        Expanded(child: Divider()),
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: Text('Or Sign In With'),
                        ),
                        Expanded(child: Divider()),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Full width Google sign-in button
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: SignInButton(
                        Buttons.google,
                        text: "Sign in with Google",
                        onPressed: _signInWithGoogle,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      resizeToAvoidBottomInset: true,
    );
  }
}

// Add this class to handle app lifecycle changes
class AppLifecycleObserver extends WidgetsBindingObserver {
  final Function() onBackground;
  final Function() onForeground;

  AppLifecycleObserver({
    required this.onBackground,
    required this.onForeground,
  });

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      onBackground();
    } else if (state == AppLifecycleState.resumed) {
      onForeground();
    }
  }
}
