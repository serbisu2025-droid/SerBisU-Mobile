import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:serbisu/auth/service_provider/location_screen.dart';
import 'package:serbisu/auth/service_provider/utils/registration_progress.dart';
import '../role_selection.dart';

class ServiceProviderSelectionScreen extends StatefulWidget {
  const ServiceProviderSelectionScreen({super.key});

  @override
  ServiceProviderSelectionScreenState createState() =>
      ServiceProviderSelectionScreenState();
}

class ServiceProviderSelectionScreenState
    extends State<ServiceProviderSelectionScreen> {
  String? _selectedRole;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF003B73)),
          onPressed: () {
            // Navigate back to role selection since this screen was opened with pushReplacement
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => const RoleSelectionScreen(),
              ),
            );
          },
        ),
        title: Text(
          'Service Provider Setup',
          style: GoogleFonts.poppins(
            color: const Color(0xFF003B73),
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Progress Indicator
              RegistrationProgress.buildProgressIndicator(
                  ServiceProviderRegistrationScreen.serviceType),

              const SizedBox(height: 20),
              Text(
                'What type of service provider are you?',
                style: GoogleFonts.poppins(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1E1E1E),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Choose the option that best describes you',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  color: const Color(0xFF666666),
                ),
              ),
              const SizedBox(height: 32),
              _buildRoleOption('Business', 'I run a business with employees'),
              const SizedBox(height: 16),
              _buildRoleOption(
                  'Freelancer', 'I offer services on a project basis'),

              const Spacer(),

              ElevatedButton(
                onPressed: _selectedRole != null
                    ? () {
                        // Navigate to the ServiceProviderSelectionScreen or PhoneVerificationScreen
                        if (_selectedRole == 'Service Provider') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  const ServiceProviderSelectionScreen(),
                            ),
                          );
                        } else {
                          // Navigate to the PhoneVerificationScreen for other roles
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => LocationScreen(
                                userData: {
                                  'personalInfo': {},
                                  'serviceInfo': {
                                    'serviceType':
                                        'Service Provider', // This will be replaced later with actual service
                                    'providerType':
                                        _selectedRole, // Store whether this is a Freelancer or Business
                                  },
                                },
                              ),
                            ),
                          );
                        }
                      }
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _selectedRole != null
                      ? const Color(0xFF003B73)
                      : Colors.grey[300],
                  foregroundColor:
                      _selectedRole != null ? Colors.white : Colors.grey[600],
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  'Continue',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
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
          color: isSelected ? const Color(0xFFE6F0F9) : Colors.white,
          border: Border.all(
              color: isSelected ? const Color(0xFF003B73) : Colors.grey[300]!),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: isSelected
                          ? const Color(0xFF003B73)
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
                ],
              ),
            ),
            if (isSelected)
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFF003B73),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check,
                  color: Colors.white,
                  size: 16,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
