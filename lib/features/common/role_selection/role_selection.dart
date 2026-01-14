import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:serbisu/features/skilled_worker/registration/views/location_screen.dart';
import '../login/sign_in_screen.dart';
import '../../homeowner/registration/homeowner_location.dart';
import 'package:firebase_auth/firebase_auth.dart';

class RoleSelectionScreen extends StatefulWidget {
  const RoleSelectionScreen({super.key});

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  String? _selectedRole;

  void _goToSignIn() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => const SignInScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _goToSignIn();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.black),
            onPressed: _goToSignIn,
          ),
          title: Image.asset('assets/SerBisU.png', height: 36),
        ),
        body: SafeArea(
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 20),
                Text(
                  'I am',
                  style: GoogleFonts.poppins(
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                    color: const Color.fromARGB(255, 80, 78, 78),
                  ),
                ),
                const SizedBox(height: 40),
                _buildRoleOption(
                    'Skilled Worker', 'I offer professional services.'),
                const SizedBox(height: 16),
                _buildRoleOption(
                    'Homeowner', 'I am looking for home services.'),
                const SizedBox(height: 24),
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
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                  ),
                  child: ElevatedButton(
                    onPressed: _selectedRole != null
                        ? () {
                            if (_selectedRole == 'Skilled Worker') {
                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => LocationScreen(
                                    userData: {
                                      'personalInfo': {},
                                      'serviceInfo': {
                                        'serviceType': 'Skilled Worker',
                                        'workerType': 'Freelancer',
                                      },
                                    },
                                  ),
                                ),
                              );
                            } else {
                              // Get the current user's email
                              final user = FirebaseAuth.instance.currentUser;
                              final email = user?.email ?? '';

                              Navigator.pushReplacement(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      HomeownerLocationScreen(userEmail: email),
                                ),
                              );
                            }
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      'Next',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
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

  Widget _buildRoleOption(String title, String description) {
    final isSelected = _selectedRole == title;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedRole = title;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFE0E0E0) : Colors.white,
          border: Border.all(
              color: isSelected ? const Color(0xFF0074B7) : Colors.grey),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: isSelected
                    ? const Color(0xFF0074B7)
                    : const Color(0xFF1E1E1E),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              description,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: const Color(0xFF666666),
              ),
            ),
            if (isSelected) const Icon(Icons.check, color: Color(0xFF0074B7)),
          ],
        ),
      ),
    );
  }
}
