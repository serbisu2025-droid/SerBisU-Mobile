import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../utils/app_lifecycle_observer.dart';

class ConnectivityService {
  static final ConnectivityService _instance = ConnectivityService._internal();
  final Connectivity _connectivity = Connectivity();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  bool _isOnline = true;
  late AppLifecycleObserver _lifecycleObserver;

  // Singleton pattern
  factory ConnectivityService() {
    return _instance;
  }

  ConnectivityService._internal() {
    _lifecycleObserver = AppLifecycleObserver(
      onBackground: () async {
        await setUserOffline();
      },
      onForeground: () async {
        await updateUserStatus(true);
      },
    );
  }

  // Initialize the service and start listening for connectivity changes
  void initialize() {
    // Register app lifecycle observer
    WidgetsBinding.instance.addObserver(_lifecycleObserver);

    _connectivity.onConnectivityChanged
        .listen((List<ConnectivityResult> results) {
      final result = results.first;
      if (result == ConnectivityResult.none) {
        _isOnline = false;
        updateUserStatus(false);
      } else {
        _isOnline = true;
        updateUserStatus(true);
      }
    });
  }

  // Dispose method to clean up resources
  void dispose() {
    WidgetsBinding.instance.removeObserver(_lifecycleObserver);
  }

  // Update user's online status in Firestore
  Future<void> updateUserStatus(bool isOnline) async {
    final user = _auth.currentUser;
    if (user != null) {
      try {
        // Check if user is a homeowner
        final homeownerDoc =
            await _firestore.collection('homeowners').doc(user.uid).get();

        if (homeownerDoc.exists) {
          await _firestore.collection('homeowners').doc(user.uid).update({
            'isOnline': isOnline,
            'lastSeen': FieldValue.serverTimestamp(),
          });
          debugPrint(
              'Homeowner status updated to ${isOnline ? "online" : "offline"}');
        } else {
          // Check if user is a Skilled Worker
          final serviceWorkerDoc = await _firestore
              .collection('skilled_workers')
              .doc(user.uid)
              .get();

          if (serviceWorkerDoc.exists) {
            await _firestore
                .collection('skilled_workers')
                .doc(user.uid)
                .update({
              'isOnline': isOnline,
              'lastSeen': FieldValue.serverTimestamp(),
            });
            debugPrint(
                'Skilled Worker status updated to ${isOnline ? "online" : "offline"}');
          }
        }
      } catch (e) {
        debugPrint('Error updating user status: $e');
      }
    }
  }

  // Update user status to offline when app is closed
  Future<void> setUserOffline() async {
    final user = _auth.currentUser;
    if (user != null) {
      try {
        // Check if user is a homeowner
        final homeownerDoc =
            await _firestore.collection('homeowners').doc(user.uid).get();

        if (homeownerDoc.exists) {
          await _firestore.collection('homeowners').doc(user.uid).update({
            'isOnline': false,
            'lastSeen': FieldValue.serverTimestamp(),
          });
          debugPrint('Homeowner status updated to offline (app closed)');
        } else {
          // Check if user is a Skilled Worker
          final serviceWorkerDoc = await _firestore
              .collection('skilled_workers')
              .doc(user.uid)
              .get();

          if (serviceWorkerDoc.exists) {
            await _firestore
                .collection('skilled_workers')
                .doc(user.uid)
                .update({
              'isOnline': false,
              'lastSeen': FieldValue.serverTimestamp(),
            });
            debugPrint('Skilled Worker status updated to offline (app closed)');
          }
        }
      } catch (e) {
        debugPrint('Error updating offline status: $e');
      }
    }
  }

  // Get current connectivity status
  Future<bool> checkConnectivity() async {
    final result = await _connectivity.checkConnectivity();
    // ignore: unrelated_type_equality_checks
    _isOnline = result != ConnectivityResult.none;
    return _isOnline;
  }

  // Get current online status
  bool get isOnline => _isOnline;
}
