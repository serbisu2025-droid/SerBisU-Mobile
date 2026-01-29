import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:serbisu/firebase_options.dart';
import 'package:serbisu/test/document_ai_test_screen.dart';

/// Standalone test app for Document AI
/// Run this to test Document AI functionality without running the full app
///
/// To run: flutter run -t lib/test/document_ai_test_main.dart
void main() {
  runApp(const DocumentAITestApp());
}

class DocumentAITestApp extends StatelessWidget {
  const DocumentAITestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Document AI Test',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const AuthenticationWrapper(),
    );
  }
}

/// Wrapper that handles Firebase initialization and authentication
class AuthenticationWrapper extends StatefulWidget {
  const AuthenticationWrapper({super.key});

  @override
  State<AuthenticationWrapper> createState() => _AuthenticationWrapperState();
}

class _AuthenticationWrapperState extends State<AuthenticationWrapper> {
  bool _isInitializing = true;
  String? _error;
  bool _isAuthenticated = false;

  @override
  void initState() {
    super.initState();
    _initializeAndAuthenticate();
  }

  Future<void> _initializeAndAuthenticate() async {
    setState(() {
      _isInitializing = true;
      _error = null;
    });

    try {
      // Step 1: Initialize Firebase
      debugPrint('🔧 Initializing Firebase...');
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      debugPrint('✅ Firebase initialized');

      // Step 2: Check if already signed in
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        debugPrint('✅ Already signed in: ${currentUser.uid}');
        setState(() {
          _isAuthenticated = true;
          _isInitializing = false;
        });
        return;
      }

      // Step 3: Sign in anonymously
      debugPrint('🔐 Signing in anonymously...');
      final userCredential = await FirebaseAuth.instance.signInAnonymously();
      debugPrint('✅ Signed in anonymously: ${userCredential.user?.uid}');

      setState(() {
        _isAuthenticated = true;
        _isInitializing = false;
      });
    } catch (e) {
      debugPrint('❌ Authentication error: $e');

      String errorMessage = 'Failed to authenticate';
      String solution = '';

      // Provide specific error messages and solutions
      if (e.toString().contains('auth/operation-not-allowed')) {
        errorMessage = 'Anonymous authentication is not enabled';
        solution = 'Enable Anonymous sign-in in Firebase Console:\n'
            '1. Go to Firebase Console\n'
            '2. Click Authentication → Sign-in method\n'
            '3. Enable "Anonymous" provider\n'
            '4. Restart the app';
      } else if (e.toString().contains('network')) {
        errorMessage = 'Network connection error';
        solution = 'Check your internet connection and try again';
      } else if (e.toString().contains('firebase_app_check')) {
        errorMessage = 'Firebase App Check issue';
        solution = 'This can be safely ignored for testing';
      } else {
        errorMessage = e.toString();
        solution = 'Check console logs for details';
      }

      setState(() {
        _error = errorMessage;
        _isInitializing = false;
        _isAuthenticated = false;
      });
      debugPrint("$_isAuthenticated + $solution");
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isInitializing) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 24),
              const Text(
                'Initializing...',
                style: TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 8),
              Text(
                'Setting up Firebase and Authentication',
                style: TextStyle(fontSize: 14, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Authentication Error'),
          backgroundColor: Colors.red,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.error_outline,
                  size: 80,
                  color: Colors.red[300],
                ),
                const SizedBox(height: 24),
                const Text(
                  'Authentication Failed',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Error:',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: const TextStyle(fontSize: 14),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                if (_error!
                    .contains('Anonymous authentication is not enabled')) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.lightbulb_outline,
                                color: Colors.blue.shade700),
                            const SizedBox(width: 8),
                            const Text(
                              'Solution:',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          '1. Open Firebase Console\n'
                          '2. Go to Authentication → Sign-in method\n'
                          '3. Click on "Anonymous" provider\n'
                          '4. Toggle "Enable" switch\n'
                          '5. Click "Save"\n'
                          '6. Tap "Retry" button below',
                          style: TextStyle(fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
                ElevatedButton.icon(
                  onPressed: _initializeAndAuthenticate,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 16,
                    ),
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () {
                    // Show detailed error in dialog
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('Detailed Error'),
                        content: SingleChildScrollView(
                          child: Text(
                            _error!,
                            style: const TextStyle(fontFamily: 'monospace'),
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Close'),
                          ),
                        ],
                      ),
                    );
                  },
                  child: const Text('View Full Error'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Successfully authenticated, show test screen
    return const DocumentAITestScreen();
  }
}
