import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../login/sign_in_screen.dart';
import '../register/sign_up_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:unicons/unicons.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _acceptedTerms = false;
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // Log signup activity to Firestore logs collection
  Future<void> _logSignupActivity(String userId, String email) async {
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

      // Create log entry
      await FirebaseFirestore.instance.collection('logs').add({
        'userId': userId,
        'event': 'User signup',
        'level': 'INFO',
        'category': 'Authentication',
        'source': 'Mobile App',
        'timestamp': FieldValue.serverTimestamp(),
        'deviceId': deviceId,
        'userAgent': 'SerBisU Mobile App',
        'details': {
          'email': email,
          'signupMethod': 'Email/Password',
          'deviceInfo': deviceModel,
          'platform': Platform.isAndroid
              ? 'Android'
              : Platform.isIOS
                  ? 'iOS'
                  : 'Unknown'
        }
      });

      debugPrint('Signup activity logged successfully');
    } catch (e) {
      debugPrint('Error logging signup activity: $e');
    }
  }

  Future<void> _signUp() async {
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

    if (!_acceptedTerms) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            'Terms Required',
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
          ),
          content: const Text('Please accept the terms and conditions'),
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
      final userCredential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      // Log signup activity
      if (userCredential.user != null) {
        await _logSignupActivity(
            userCredential.user!.uid, _emailController.text.trim());
      }

      // Send verification email
      await userCredential.user?.sendEmailVerification();

      // Show verification required dialog
      if (!mounted) return;

      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            'Email Verification Required',
            style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
          ),
          content: Text(
            'A verification email has been sent to ${_emailController.text.trim()}. Please check your email and click the verification link to complete your registration.',
            style: GoogleFonts.poppins(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                // Sign out the user since they haven't verified yet
                FirebaseAuth.instance.signOut();
                // Navigate back to sign in screen
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => const SignInScreen()),
                );
              },
              child: Text(
                'OK',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF003B73),
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                // Resend verification email
                try {
                  await userCredential.user?.sendEmailVerification();
                  if (mounted) {
                    // ignore: use_build_context_synchronously
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Verification email resent!',
                          style: GoogleFonts.poppins(),
                        ),
                        backgroundColor: const Color(0xFF003B73),
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    // ignore: use_build_context_synchronously
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Failed to resend email. Please try again.',
                          style: GoogleFonts.poppins(),
                        ),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
                // Sign out and go to sign in
                FirebaseAuth.instance.signOut();
                Navigator.pushReplacement(
                  // ignore: use_build_context_synchronously
                  context,
                  MaterialPageRoute(builder: (context) => const SignInScreen()),
                );
              },
              child: Text(
                'Resend Email',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF003B73),
                ),
              ),
            ),
          ],
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String errorTitle = 'Registration Error';
      String errorMessage = 'An error occurred during registration';

      // Handle specific Firebase Auth errors
      switch (e.code) {
        case 'email-already-in-use':
          errorTitle = 'Email Already Registered';
          errorMessage =
              'This email address is already registered. Please try signing in instead or use a different email.';
          break;
        case 'invalid-email':
          errorTitle = 'Invalid Email';
          errorMessage = 'Please enter a valid email address.';
          break;
        case 'weak-password':
          errorTitle = 'Weak Password';
          errorMessage =
              'Password is too weak. Please choose a stronger password with at least 6 characters.';
          break;
        case 'operation-not-allowed':
          errorTitle = 'Registration Disabled';
          errorMessage =
              'Email/password registration is currently disabled. Please contact support.';
          break;
        case 'network-request-failed':
          errorTitle = 'Network Error';
          errorMessage = 'Please check your internet connection and try again.';
          break;
        case 'too-many-requests':
          errorTitle = 'Too Many Attempts';
          errorMessage =
              'Too many registration attempts. Please wait a few minutes before trying again.';
          break;
        default:
          errorTitle = 'Registration Error';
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

  // Function to show terms and conditions dialog
  void _showTermsAndConditions() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Terms and Conditions',
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'SerBisU Service Terms and Conditions',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '1. Service Agreement',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'By using SerBisU services, you agree to be bound by these terms and conditions. Our platform connects users with qualified Skilled Workers for home maintenance and repair services.',
                style: GoogleFonts.poppins(fontSize: 12),
              ),
              const SizedBox(height: 16),
              Text(
                '2. User Responsibilities',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '• Provide accurate information when creating your account\n• Ensure all contact details are current and valid\n• Treat Skilled Workers with respect and professionalism\n• Pay for services as agreed upon with the Skilled Worker',
                style: GoogleFonts.poppins(fontSize: 12),
              ),
              const SizedBox(height: 16),
              Text(
                '3. Skilled Worker Standards',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'All Skilled Workers on our platform are verified and licensed professionals. They are required to maintain high standards of service and customer satisfaction.',
                style: GoogleFonts.poppins(fontSize: 12),
              ),
              const SizedBox(height: 16),
              Text(
                '4. Payment and Billing',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Payment terms are agreed upon between you and the Skilled Worker. SerBisU facilitates the connection but is not responsible for payment disputes between users and Skilled Workers.',
                style: GoogleFonts.poppins(fontSize: 12),
              ),
              const SizedBox(height: 16),
              Text(
                '5. Privacy and Data Protection',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'We are committed to protecting your privacy. Your personal information is collected, used, and stored in accordance with our Privacy Policy and applicable data protection laws.',
                style: GoogleFonts.poppins(fontSize: 12),
              ),
              const SizedBox(height: 16),
              Text(
                '6. Limitation of Liability',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'SerBisU acts as a platform connecting users with Skilled Workers. We are not liable for the quality of work performed by Skilled Workers or any damages that may occur during service provision.',
                style: GoogleFonts.poppins(fontSize: 12),
              ),
              const SizedBox(height: 16),
              Text(
                '7. Account Termination',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'We reserve the right to suspend or terminate accounts that violate these terms or engage in fraudulent or inappropriate behavior.',
                style: GoogleFonts.poppins(fontSize: 12),
              ),
              const SizedBox(height: 16),
              Text(
                '8. Changes to Terms',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'We may update these terms from time to time. Continued use of our services after changes constitutes acceptance of the new terms.',
                style: GoogleFonts.poppins(fontSize: 12),
              ),
              const SizedBox(height: 16),
              Text(
                'By using SerBisU, you acknowledge that you have read, understood, and agree to be bound by these terms and conditions.',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: const Color(0xFF003B73),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Close',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: const Color(0xFF003B73),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Function to generate a 6-digit OTP

  // Function to show OTP dialog and get user input

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 30),
                // Logo on the left side
                Align(
                  alignment: Alignment.centerLeft,
                  child: Image.asset(
                    'assets/SerBisU.png',
                    height: 140,
                    width: 140,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Create Account',
                  style: GoogleFonts.poppins(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.black,
                  ),
                ),
                Text(
                  'Enter your details to get started',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Colors.grey[600],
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
                      borderSide: BorderSide(color: const Color(0xFF003B73)),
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
                    prefixIcon: Icon(UniconsLine.lock, color: Colors.grey[600]),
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
                      borderSide: BorderSide(color: const Color(0xFF003B73)),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                  ),
                ),
                const SizedBox(height: 20),
                // Terms and conditions checkbox
                Row(
                  children: [
                    Checkbox(
                      value: _acceptedTerms,
                      onChanged: (value) =>
                          setState(() => _acceptedTerms = value ?? false),
                      activeColor: const Color(0xFF003B73),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Expanded(
                      child: RichText(
                        text: TextSpan(
                          style: const TextStyle(
                              color: Color(0xFF666666), fontSize: 14),
                          children: [
                            const TextSpan(text: 'I Agree With SerBisU\'s '),
                            WidgetSpan(
                              child: GestureDetector(
                                onTap: _showTermsAndConditions,
                                child: Text(
                                  'Term & Conditions',
                                  style: GoogleFonts.poppins(
                                    color: const Color(0xFF003B73),
                                    fontWeight: FontWeight.w500,
                                    decoration: TextDecoration.underline,
                                    decorationColor: const Color(0xFF003B73),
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
                const SizedBox(height: 30),
                // Sign up button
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
                    onPressed: _isLoading ? null : _signUp,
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
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child:
                                CircularProgressIndicator(color: Colors.white),
                          )
                        : Text(
                            'Sign Up',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 20),
                // Sign in link
                OutlinedButton(
                  onPressed: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const SignInScreen(),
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
                    'Sign In',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
