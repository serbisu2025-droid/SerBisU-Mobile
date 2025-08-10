import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:io' show Platform;
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
// Commented out to prevent crashes
// import 'package:trustdevice_pro_plugin/trustdevice_pro_plugin.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final DeviceInfoPlugin _deviceInfo = DeviceInfoPlugin();
  final GoogleSignIn _googleSignIn = GoogleSignIn();
  // Commented out to prevent crashes
  // final _trustDevicePlugin = TrustdeviceProPlugin();

  // Check if user is logged in
  bool isUserLoggedIn() {
    return _auth.currentUser != null;
  }

  // Get current user ID
  String? getCurrentUserId() {
    return _auth.currentUser?.uid;
  }

  // Check if user is a service provider or homeowner
  Future<String?> getUserRole() async {
    if (_auth.currentUser == null) {
      return null;
    }

    try {
      final userId = _auth.currentUser!.uid;
      
      // Check if user is a service provider
      final spDoc = await _firestore
          .collection('service_providers')
          .doc(userId)
          .get();
      
      if (spDoc.exists) {
        return 'service_provider';
      }
      
      // Check if user is a homeowner
      final homeownerDoc = await _firestore
          .collection('homeowners')
          .doc(userId)
          .get();
      
      if (homeownerDoc.exists) {
        return 'homeowner';
      }
      
      return null;
    } catch (e) {
      return null;
    }
  }

  // Get device identification (combination of various identifiers)
  Future<Map<String, String>> _getDeviceIdentifiers() async {
    Map<String, String> identifiers = {};
    
    try {
      if (kIsWeb) {
        final webInfo = await _deviceInfo.webBrowserInfo;
        identifiers['browser'] = webInfo.browserName.toString();
        identifiers['platform'] = webInfo.platform ?? 'unknown';
        identifiers['userAgent'] = webInfo.userAgent ?? 'unknown';
        return identifiers;
      }
      
      // Comment out TrustDevice plugin usage to prevent crashes
      /*
      try {
        final options = {
          "partner": "homemaster",
          "appKey": "flutter_app",
          "appName": "HomeMaster",
          "country": "us",
          "debug": true, // Set to false in production
        };
        await _trustDevicePlugin.initWithOptions(options);
        
        // Get device information from trustdevice plugin
        final blackBox = await _trustDevicePlugin.getBlackBox();
        if (blackBox.isNotEmpty) {
          identifiers['blackBox'] = blackBox;
        }
      } catch (e) {
        print('Error initializing or getting information from trustdevice plugin: $e');
      }
      */
      
      // Get detailed device info based on platform
      if (Platform.isAndroid) {
        final androidInfo = await _deviceInfo.androidInfo;
        identifiers['deviceId'] = androidInfo.id;
        identifiers['model'] = androidInfo.model;
        identifiers['brand'] = androidInfo.brand;
        identifiers['manufacturer'] = androidInfo.manufacturer;
        identifiers['androidId'] = androidInfo.id;
        identifiers['device'] = androidInfo.device;
        identifiers['product'] = androidInfo.product;
      } else if (Platform.isIOS) {
        final iosInfo = await _deviceInfo.iosInfo;
        identifiers['deviceId'] = iosInfo.identifierForVendor ?? 'unknown';
        identifiers['model'] = iosInfo.model;
        identifiers['name'] = iosInfo.name;
        identifiers['systemName'] = iosInfo.systemName;
        identifiers['systemVersion'] = iosInfo.systemVersion;
        identifiers['localizedModel'] = iosInfo.localizedModel;
        identifiers['utsname'] = '${iosInfo.utsname.sysname}_${iosInfo.utsname.nodename}';
      } else if (Platform.isWindows) {
        final windowsInfo = await _deviceInfo.windowsInfo;
        identifiers['deviceId'] = windowsInfo.deviceId;
        identifiers['computerName'] = windowsInfo.computerName;
        identifiers['systemMemoryInMegabytes'] = windowsInfo.systemMemoryInMegabytes.toString();
        identifiers['userName'] = windowsInfo.userName;
        identifiers['numberOfCores'] = windowsInfo.numberOfCores.toString();
        identifiers['systemVersion'] = windowsInfo.productName;
      }
      
      return identifiers;
    } catch (e) {
      identifiers['error'] = e.toString();
      return identifiers;
    }
  }

  // Log activity to Firestore
  Future<void> _logActivity(String event, String level, Map<String, dynamic> details) async {
    try {
      final userId = _auth.currentUser?.uid ?? 'anonymous';
      final userEmail = _auth.currentUser?.email;
      final userName = _auth.currentUser?.displayName;
      
      // Get user type
      String userType = 'Unknown';
      try {
        final role = await getUserRole();
        if (role == 'service_provider') {
          userType = 'Service Provider';
        } else if (role == 'homeowner') {
          userType = 'Homeowner';
        }
      } catch (e) {
        // Silently handle role check error without affecting the activity logging process
      }
      
      // Get device identifiers
      Map<String, String> deviceIdentifiers = {};
      try {
        deviceIdentifiers = await _getDeviceIdentifiers();
      } catch (e) {
        deviceIdentifiers = {'error': e.toString()};
      }
      
      // Comment out TrustDevice blackbox retrieval to prevent crashes
      String deviceId = 'Unknown';
      
      // Enhanced details with user information
      final enhancedDetails = {
        'email': userEmail,
        'userType': userType,
        'displayName': userName ?? 'Unknown User',
        'deviceIdentifiers': deviceIdentifiers,
        // Include additional info useful for debugging
        'authProvider': _auth.currentUser?.providerData.isNotEmpty == true 
            ? _auth.currentUser?.providerData.first.providerId 
            : 'None',
        ...details,
      };
      
      // Create log entry
      final logEntry = {
        'userId': userId,
        'event': event,
        'level': level,
        'category': 'Authentication',
        'source': 'Mobile App',
        'deviceId': deviceIdentifiers['deviceId'] ?? deviceIdentifiers['androidId'] ?? deviceId,
        'timestamp': FieldValue.serverTimestamp(),
        'details': enhancedDetails,
      };
      
      // Store in Firestore
      await _firestore.collection('logs').add(logEntry);
    } catch (e) {
      // Just print error but don't fail the main operation
    }
  }
  
  // Sign in with email and password
  Future<UserCredential> signInWithEmailAndPassword(String email, String password) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      
      // Get user profile details for logging
      final userDetails = {
        'loginMethod': 'email/password',
        'email': email,
        'uid': result.user?.uid,
        'emailVerified': result.user?.emailVerified,
        'displayName': result.user?.displayName,
        'creationTime': result.user?.metadata.creationTime?.toIso8601String(),
        'lastSignInTime': result.user?.metadata.lastSignInTime?.toIso8601String(),
      };
      
      // Log successful login
      _logActivity(
        'User login successful',
        'INFO',
        userDetails
      );
      
      return result;
    } catch (e) {
      // Extract error details for better logging
      String errorCode = 'unknown_error';
      if (e is FirebaseAuthException) {
        errorCode = e.code;
      }
      
      // Log failed login attempt with detailed info
      _logActivity(
        'Login failed',
        'ERROR',
        {
          'error': e.toString(),
          'errorCode': errorCode,
          'email': email,
          'loginMethod': 'email/password'
        }
      );
      
      rethrow;
    }
  }
  
  // Sign out
  Future<void> signOut() async {
    try {
      // Capture user information before signing out
      final userId = _auth.currentUser?.uid;
      final userEmail = _auth.currentUser?.email;
      final displayName = _auth.currentUser?.displayName;
      
      // Get user type
      String userType = 'Unknown';
      try {
        final role = await getUserRole();
        if (role == 'service_provider') {
          userType = 'Service Provider';
        } else if (role == 'homeowner') {
          userType = 'Homeowner';
        }
      } catch (e) {
        // Silently handle role check error without affecting the logout process
      }
      
      // Prepare logout details
      final logoutDetails = {
        'userId': userId,
        'email': userEmail,
        'displayName': displayName ?? 'Unknown User',
        'userType': userType,
        'sessionDuration': _auth.currentUser?.metadata.lastSignInTime != null
            ? DateTime.now().difference(_auth.currentUser!.metadata.lastSignInTime!).inMinutes
            : null,
        'logoutReason': 'User initiated',
      };
      
      // Log the logout before signing out
      await _logActivity(
        'User logout',
        'INFO',
        logoutDetails
      );
      
      // Then sign out
      await _auth.signOut();
    } catch (e) {
      // Silently handle sign out error without affecting the main operation
      rethrow;
    }
  }

  // Sign in with Google
  Future<UserCredential> signInWithGoogle() async {
    try {
      // Begin Google sign-in process
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
      if (googleUser == null) throw Exception('Google sign in aborted');
      
      // Get Google authentication details
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      
      // Create credential
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      
      // Sign in with Firebase
      final result = await _auth.signInWithCredential(credential);
      
      // Get additional user information from Google
      final userDetails = {
        'loginMethod': 'Google',
        'email': result.user?.email,
        'displayName': result.user?.displayName,
        'photoURL': result.user?.photoURL,
        'googleId': googleUser.id,
        'googleEmail': googleUser.email,
        'googleDisplayName': googleUser.displayName,
        'googlePhotoUrl': googleUser.photoUrl,
      };
      
      // Log successful login with enhanced details
      _logActivity(
        'User login with Google',
        'INFO',
        userDetails
      );
      
      return result;
    } catch (e) {
      // Log failed login attempt with error details
      final errorDetails = {
        'loginMethod': 'Google',
        'error': e.toString(),
        'errorType': e.runtimeType.toString(),
      };
      
      _logActivity(
        'Login with Google failed',
        'ERROR',
        errorDetails
      );
      
      rethrow;
    }
  }
} 