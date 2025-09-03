import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'homeowner_registration_success_screen.dart';

// Registration step model
class RegistrationStep {
  final String title;
  final String description;
  final Widget content;

  RegistrationStep({
    required this.title,
    required this.description,
    required this.content,
  });
}

class HomeownerRegistrationScreen extends StatefulWidget {
  final String email;
  final String location;
  final GeoPoint? coordinates;

  const HomeownerRegistrationScreen({
    super.key,
    required this.email,
    required this.location,
    this.coordinates,
  });

  @override
  State<HomeownerRegistrationScreen> createState() =>
      _HomeownerRegistrationScreenState();
}

class _HomeownerRegistrationScreenState
    extends State<HomeownerRegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _ageController = TextEditingController();
  final _mobileNumberController = TextEditingController(text: '09');
  late final TextEditingController _emailController;
  bool _isLoading = false;
  
  // Current step index
  int _currentStepIndex = 0;

  // Step progress percentage
  double get _progressPercentage => (_currentStepIndex + 1) / _registrationSteps.length;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.email);
    _firstNameController.addListener(() {
      setState(() {});
    });
    _lastNameController.addListener(() {
      setState(() {});
    });
    _emailController.addListener(() {
      setState(() {});
    });
    _ageController.addListener(() {
      setState(() {});
    });
    _mobileNumberController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _ageController.dispose();
    _mobileNumberController.dispose();
    super.dispose();
  }

  // Generate registration steps
  List<RegistrationStep> get _registrationSteps => [
    // Step 1: First Name
    RegistrationStep(
      title: 'What\'s your name?',
      description: 'Please enter your first name',
      content: _buildTextField(
        controller: _firstNameController,
        label: 'First Name',
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Please enter your first name';
          }
          return null;
        },
      ),
    ),
    
    // Step 2: Last Name
    RegistrationStep(
      title: 'What\'s your last name?',
      description: 'Please enter your family name',
      content: _buildTextField(
        controller: _lastNameController,
        label: 'Last Name',
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Please enter your last name';
          }
          return null;
        },
      ),
    ),
    
    // Step 3: Email Address
    RegistrationStep(
      title: 'Your Email',
      description: 'Your verified email address',
      content: _buildTextField(
        controller: _emailController,
        label: 'Email Address',
        keyboardType: TextInputType.emailAddress,
        readOnly: true,
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Please enter your email';
          }
          if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
              .hasMatch(value)) {
            return 'Please enter a valid email address';
          }
          return null;
        },
      ),
    ),
    
    // Step 4: Age
    RegistrationStep(
      title: 'How old are you?',
      description: 'Please enter your age',
      content: _buildTextField(
        controller: _ageController,
        label: 'Age',
        keyboardType: TextInputType.number,
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Please enter your age';
          }
          final age = int.tryParse(value);
          if (age == null || age < 18) {
            return 'You must be at least 18 years old';
          }
          return null;
        },
      ),
    ),
    
    // Step 5: Mobile Number
    RegistrationStep(
      title: 'Your Phone Number',
      description: 'Please enter your mobile number',
      content: _buildTextField(
        controller: _mobileNumberController,
        label: 'Mobile Number',
        keyboardType: TextInputType.phone,
        validator: (value) {
          if (value == null || value.isEmpty) {
            return 'Please enter your mobile number';
          }
          // Check if it starts with 09 and has 11 total characters (09 + 9 digits)
          if (!value.startsWith('09') || value.length != 11) {
            return 'Please enter a valid Philippine mobile number (09XXXXXXXXX)';
          }
          // Check if all characters after 09 are digits
          if (!RegExp(r'^09[0-9]{9}$').hasMatch(value)) {
            return 'Please enter a valid Philippine mobile number';
          }
          return null;
        },
      ),
    ),
  ];

  // Check if current field is filled
  bool _isCurrentFieldFilled() {
    switch (_currentStepIndex) {
      case 0:
        return _firstNameController.text.trim().isNotEmpty;
      case 1:
        return _lastNameController.text.trim().isNotEmpty;
      case 2:
        return _emailController.text.trim().isNotEmpty;
      case 3:
        return _ageController.text.trim().isNotEmpty;
      case 4:
        return _mobileNumberController.text.trim().length == 11;
      default:
        return false;
    }
  }

  // Validate current step
  bool _validateCurrentStep() {
    // Define validators for each step
    final validators = [
      (value) {
        return _firstNameController.text.trim().isNotEmpty;
      },
      (value) {
        return _lastNameController.text.trim().isNotEmpty;
      },
      (value) {
        return _emailController.text.trim().isNotEmpty;
      },
      (value) {
        final age = int.tryParse(_ageController.text.trim());
        return age != null && age >= 18;
      },
      (value) {
        return _mobileNumberController.text.trim().length == 11 &&
            RegExp(r'^09[0-9]{9}$').hasMatch(_mobileNumberController.text.trim());
      },
    ];
    
    // Validate current step
    if (_currentStepIndex < validators.length) {
      return validators[_currentStepIndex](null);
    }
    
    return false;
  }

  bool _areAllFieldsFilled() {
    return _firstNameController.text.trim().isNotEmpty &&
        _lastNameController.text.trim().isNotEmpty &&
        _emailController.text.trim().isNotEmpty &&
        _ageController.text.trim().isNotEmpty &&
        _mobileNumberController.text.trim().length == 11;
  }

  // Move to the next step
  void _nextStep() {
    if (_currentStepIndex < _registrationSteps.length - 1) {
      setState(() {
        _currentStepIndex++;
      });
    } else {
      _completeRegistration();
    }
  }

  // Move to the previous step
  void _previousStep() {
    if (_currentStepIndex > 0) {
      setState(() {
        _currentStepIndex--;
      });
    }
  }

  Future<void> _saveToFirestore() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      await FirebaseFirestore.instance
          .collection('homeowners')
          .doc(user.uid)
          .set({
        'firstName': _firstNameController.text.trim(),
        'lastName': _lastNameController.text.trim(),
        'email': _emailController.text.trim(),
        'age': int.parse(_ageController.text.trim()),
        'mobileNumber': _mobileNumberController.text.trim(),
        'location': widget.location,
        'coordinates': widget.coordinates,
        'profileImageUrl': '', // Default empty - will show default icon
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'status': 'active',
      });
    } catch (e) {
      rethrow;
    }
  }

  void _completeRegistration() async {
    if (_areAllFieldsFilled()) {
      setState(() => _isLoading = true);

      try {
        await _saveToFirestore();

        if (mounted) {
          // Navigate to the new success screen
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(
              builder: (context) => const HomeownerRegistrationSuccessScreen(),
            ),
            (route) => false,
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Error saving registration: ${e.toString()}',
                style: GoogleFonts.poppins(),
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Please fill in all fields',
            style: GoogleFonts.poppins(),
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentStep = _registrationSteps[_currentStepIndex];
    final isLastStep = _currentStepIndex == _registrationSteps.length - 1;
    
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF003B73)),
          onPressed: _currentStepIndex > 0 ? _previousStep : () => Navigator.pop(context),
        ),
        title: Text(
          'Your Information',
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
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Progress bar
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: _progressPercentage,
                            backgroundColor: Colors.grey[200],
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFF003B73),
                            ),
                            minHeight: 8,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Text(
                        'Step ${_currentStepIndex + 1}/${_registrationSteps.length}',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          color: const Color(0xFF003B73),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                
                const SizedBox(height: 20),
                
                // Step title
                Text(
                  currentStep.title,
                  style: GoogleFonts.poppins(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1E1E1E),
                  ),
                ),
                
                const SizedBox(height: 8),
                
                // Step description
                Text(
                  currentStep.description,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: const Color(0xFF666666),
                  ),
                ),
                
                const SizedBox(height: 32),
                
                // Step content
                currentStep.content,
                
                const Spacer(),
                
                // Next/Complete button
                Container(
                  decoration: BoxDecoration(
                    gradient: _isCurrentFieldFilled() && _validateCurrentStep()
                        ? const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color(0xFF1e40af), // #1e40af
                              Color(0xFF3b82f6), // #3b82f6
                            ],
                          )
                        : null,
                    color: _isCurrentFieldFilled() && _validateCurrentStep()
                        ? null
                        : Colors.grey[300],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ElevatedButton(
                    onPressed: _isCurrentFieldFilled() && !_isLoading && _validateCurrentStep()
                        ? _nextStep
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      foregroundColor: _isCurrentFieldFilled() && _validateCurrentStep()
                          ? Colors.white
                          : Colors.grey[600],
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            isLastStep ? 'Complete Registration' : 'Continue',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
                
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    bool readOnly = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      readOnly: readOnly,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.poppins(
          color: const Color(0xFF666666),
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF0074B7), width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red),
        ),
        filled: true,
        fillColor: readOnly ? Colors.grey[100] : Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      ),
      style: GoogleFonts.poppins(
        fontSize: 16,
        color: readOnly ? Colors.grey[700] : const Color(0xFF1E1E1E),
      ),
      textInputAction: TextInputAction.next,
      onFieldSubmitted: (_) {
        if (_isCurrentFieldFilled() && _validateCurrentStep()) {
          _nextStep();
        }
      },
    );
  }
}

class Routes {
  static const String dashboard = '/dashboard';
}
