import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:serbisu/core/widgets/dob_bottom_picker.dart';
import 'homeowner_registration_success_screen.dart';
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl_phone_field/intl_phone_field.dart';
import 'package:pinput/pinput.dart';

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
  static const List<String> _genderOptions = ['Male', 'Female'];

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _mobileNumberController = TextEditingController();
  String? _selectedGender;
  DateTime? _selectedDateOfBirth;
  int _calculatedAge = 0;
  final TextEditingController _otpController = TextEditingController();
  final FocusNode _otpFocusNode = FocusNode();
  late final TextEditingController _emailController;
  bool _isLoading = false;
  bool _otpSending = false;
// toggles resend label and could be used for UX cues
  bool _otpVerified = false;
  bool _otpSent = false;
  bool _isInitialOtpLoad = true;
  bool _isValidatingPhone = false;
  bool _isVerifying = false;
  int _resendSeconds = 0;
  Timer? _resendTimer;
  String _completePhoneNumber = '';
  static const String _apiBase =
      'https://us-central1-serbisu-d3fef.cloudfunctions.net/api';

  Future<void> _notifyHomeownerSms() async {
    try {
      final String phone = _completePhoneNumber.isNotEmpty
          ? _completePhoneNumber
          : _mobileNumberController.text.trim();
      if (phone.isEmpty) return;
      final String name = (_firstNameController.text.trim().isNotEmpty ||
              _lastNameController.text.trim().isNotEmpty)
          ? '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}'
              .trim()
          : 'Homeowner';
      final String message =
          'Hi $name, thank you for registering with SerBisU! We\'re excited to help you find trusted Skilled Workers.'; // Fix: Missing closing parenthesis
      final uri = Uri.parse('$_apiBase/send-sms');
      await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'message': message,
          'recipients': [phone],
          'campaignTitle': 'Homeowner Registration',
          'draw': 1,
        }),
      );
    } catch (_) {
      // ignore errors
    }
  }

  // Current step index
  int _currentStepIndex = 0;

  // Step progress percentage
  double get _progressPercentage =>
      (_currentStepIndex + 1) / _registrationSteps.length;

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
    _mobileNumberController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _mobileNumberController.dispose();
    _otpController.dispose();
    _otpFocusNode.dispose();
    _resendTimer?.cancel();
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

        // Step 4: Date of Birth (age is auto-computed)
        RegistrationStep(
          title: 'When were you born?',
          description:
              'Select your date of birth (you must be at least 18 years old)',
          content: _buildDateOfBirthStep(),
        ),

        // Step 5: Gender
        RegistrationStep(
          title: 'What\'s your gender?',
          description: 'Please select your gender',
          content: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFE0E0E0)),
              borderRadius: BorderRadius.circular(12),
              color: Colors.white,
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedGender,
                isExpanded: true,
                hint: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'Select your gender',
                    style: GoogleFonts.poppins(
                      color: const Color(0xFF666666),
                      fontSize: 16,
                    ),
                  ),
                ),
                icon: const Padding(
                  padding: EdgeInsets.only(right: 16),
                  child: Icon(Icons.arrow_drop_down, color: Color(0xFF003B73)),
                ),
                items: _genderOptions.map((String value) {
                  return DropdownMenuItem<String>(
                    value: value,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        value,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: const Color(0xFF1E1E1E),
                        ),
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (String? value) {
                  setState(() {
                    _selectedGender = value;
                  });
                },
              ),
            ),
          ),
        ),

        // Step 6: Mobile Number
        RegistrationStep(
          title: 'Your Phone Number',
          description: 'Please enter your mobile number',
          content: Column(
            children: [
              IntlPhoneField(
                controller: _mobileNumberController,
                initialCountryCode: 'PH',
                decoration: InputDecoration(
                  labelText: 'Mobile Number',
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
                    borderSide:
                        const BorderSide(color: Color(0xFF003B73), width: 2),
                  ),
                  errorBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Colors.red),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                ),
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  color: const Color(0xFF1E1E1E),
                ),
                languageCode: "en",
                onChanged: (phone) {
                  setState(() {
                    _completePhoneNumber = phone.completeNumber;
                  });
                },
                onCountryChanged: (country) {
                  // Handle country change if needed
                },
                disableLengthCheck:
                    false, // Let the library handle length validation display
                showDropdownIcon: false,
                flagsButtonPadding: const EdgeInsets.only(left: 10),
                validator: (phone) {
                  if (phone == null || phone.number.isEmpty) {
                    return 'Please enter your mobile number';
                  }
                  return null; // The library handles valid numbering validation internally often
                },
              ),
              if (_isValidatingPhone) ...[
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor:
                            AlwaysStoppedAnimation<Color>(Colors.grey[600]!),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Checking phone number availability...',
                      style: GoogleFonts.poppins(
                        color: Colors.grey[600],
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),

        // Step 7: OTP Verification
        RegistrationStep(
          title: 'Verify Phone Number',
          description: _otpSent
              ? 'Enter the 6-digit code sent to your phone'
              : 'Enter verification code',
          content: _buildOtpSection(),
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
        return _selectedDateOfBirth != null && _calculatedAge >= 18;
      case 4:
        return _selectedGender != null && _selectedGender!.isNotEmpty;
      case 5:
        final digits =
            _mobileNumberController.text.trim().replaceAll(RegExp(r'\D'), '');
        return digits.length >= 10;
      case 6:
        return _otpController.text.trim().length == 6;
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
        return _selectedDateOfBirth != null && _calculatedAge >= 18;
      },
      (value) {
        return _selectedGender != null && _selectedGender!.isNotEmpty;
      },
      (value) {
        // Accept 10 digits (9xxxxxxxxx) or 11 digits (09xxxxxxxxx)
        final digits =
            _mobileNumberController.text.trim().replaceAll(RegExp(r'\D'), '');
        return digits.length >= 10;
      },
      (value) {
        return _otpController.text.trim().length == 6;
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
        _selectedDateOfBirth != null &&
        _calculatedAge >= 18 &&
        _selectedGender != null &&
        _selectedGender!.isNotEmpty &&
        _mobileNumberController.text
                .trim()
                .replaceAll(RegExp(r'\D'), '')
                .length >=
            10 &&
        _otpVerified;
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
        'dateOfBirth': _selectedDateOfBirth!.toIso8601String(),
        'age': _calculatedAge,
        'gender': _selectedGender ?? '',
        'mobileNumber': _completePhoneNumber.isNotEmpty
            ? _completePhoneNumber
            : _mobileNumberController.text.trim(),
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
        // Fire-and-forget: thank-you SMS to homeowner
        // ignore: discarded_futures
        _notifyHomeownerSms();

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
            _otpVerified
                ? 'Please fill in all fields'
                : 'Please verify your phone number first',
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
      resizeToAvoidBottomInset: true,
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF003B73)),
          onPressed: _currentStepIndex > 0
              ? _previousStep
              : () => Navigator.pop(context),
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
            child: SingleChildScrollView(
              padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24),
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
                  const SizedBox(height: 24),
                  // Next/Complete button (hidden on OTP step; OTP section has its own Verify)
                  if (_currentStepIndex != 6)
                    Container(
                      decoration: BoxDecoration(
                        color: _isCurrentFieldFilled() && _validateCurrentStep()
                            ? const Color(0xFF003B73)
                            : Colors.grey[300],
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: ElevatedButton(
                        onPressed: _isCurrentFieldFilled() &&
                                !_isLoading &&
                                _validateCurrentStep()
                            ? _handleContinue
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          foregroundColor:
                              _isCurrentFieldFilled() && _validateCurrentStep()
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
                                isLastStep
                                    ? 'Complete Registration'
                                    : 'Continue',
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
      ),
    );
  }

  int _calculateAgeFromDate(DateTime dateOfBirth) {
    final today = DateTime.now();
    int age = today.year - dateOfBirth.year;
    if (today.month < dateOfBirth.month ||
        (today.month == dateOfBirth.month && today.day < dateOfBirth.day)) {
      age--;
    }
    return age;
  }

  String _formatDateOfBirth(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  Future<void> _pickDateOfBirth() async {
    final now = DateTime.now();
    final initial = _selectedDateOfBirth ??
        now.subtract(const Duration(days: 6570)); // 18 years ago
    final DateTime? picked = await showDateOfBirthPicker(
      context,
      initialDate: initial,
      minDate: now.subtract(const Duration(days: 36500)), // 100 years ago
      maxDate: now.subtract(const Duration(days: 6570)), // 18 years ago
      title: 'Date of Birth',
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDateOfBirth = picked;
        _calculatedAge = _calculateAgeFromDate(picked);
      });
    }
  }

  Widget _buildDateOfBirthStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: _pickDateOfBirth,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFE0E0E0)),
              borderRadius: BorderRadius.circular(12),
              color: Colors.white,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today,
                  color: _selectedDateOfBirth != null
                      ? const Color(0xFF003B73)
                      : Colors.grey[400],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _selectedDateOfBirth != null
                        ? _formatDateOfBirth(_selectedDateOfBirth!)
                        : 'Select your date of birth',
                    style: GoogleFonts.poppins(
                      color: _selectedDateOfBirth != null
                          ? const Color(0xFF1E1E1E)
                          : Colors.grey[400],
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_selectedDateOfBirth != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey[300]!),
              borderRadius: BorderRadius.circular(12),
              color: Colors.grey[50],
            ),
            child: Row(
              children: [
                Icon(Icons.cake_outlined, color: Colors.grey[700]),
                const SizedBox(width: 12),
                Text(
                  '$_calculatedAge years old',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFF1E1E1E),
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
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
          borderSide: const BorderSide(color: Color(0xFF003B73), width: 2),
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

  // ----- OTP UI and handlers -----
  Widget _buildOtpSection() {
    final defaultPinTheme = PinTheme(
      width: 56,
      height: 56,
      textStyle: GoogleFonts.poppins(
        fontSize: 20,
        color: const Color(0xFF003B73),
        fontWeight: FontWeight.w600,
      ),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(12),
        color: Colors.white,
      ),
    );

    final focusedPinTheme = defaultPinTheme.copyDecorationWith(
      border: Border.all(color: const Color(0xFF003B73), width: 2),
      borderRadius: BorderRadius.circular(12),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF003B73).withValues(alpha: 0.2),
          blurRadius: 4,
          offset: const Offset(0, 2),
        ),
      ],
    );

    final submittedPinTheme = defaultPinTheme.copyWith(
      decoration: defaultPinTheme.decoration!.copyWith(
        color: const Color(0xFF003B73).withValues(alpha: 0.05),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Phone display
        Text(
          _completePhoneNumber.isNotEmpty
              ? _completePhoneNumber
              : _mobileNumberController.text.trim(),
          style:
              GoogleFonts.poppins(fontSize: 14, color: const Color(0xFF666666)),
        ),
        const SizedBox(height: 16),
        // Show sending status
        if (_otpSending) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.grey[600]!),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Sending OTP...',
                style: GoogleFonts.poppins(
                  color: Colors.grey[600],
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
        ],

        // Pinput OTP Field
        Pinput(
          length: 6,
          controller: _otpController,
          focusNode: _otpFocusNode,
          defaultPinTheme: defaultPinTheme,
          focusedPinTheme: focusedPinTheme,
          submittedPinTheme: submittedPinTheme,
          pinputAutovalidateMode: PinputAutovalidateMode.onSubmit,
          showCursor: true,
          onCompleted: (pin) => _verifyOtp(),
          onChanged: (value) {
            setState(() {});
          },
        ),

        const SizedBox(height: 24),
        // Verify button
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed:
                (_otpController.text.trim().length == 6 && !_isVerifying) ? _verifyOtp : null,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              backgroundColor: const Color(0xFF003B73),
              foregroundColor: Colors.white,
            ),
            child: _isVerifying
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : Text('Verify',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
          ),
        ),
        const SizedBox(height: 12),
        // Resend line with countdown
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text("Didn't receive code? ",
                style: GoogleFonts.poppins(color: const Color(0xFF666666))),
            TextButton(
              onPressed:
                  (_otpSending || _resendSeconds > 0) ? null : _requestOtp,
              style: TextButton.styleFrom(
                foregroundColor: (_otpSending || _resendSeconds > 0)
                    ? Colors.grey
                    : const Color(0xFF003B73),
              ),
              child: Text(
                _otpSending
                    ? 'Sending...'
                    : _resendSeconds > 0
                        ? 'Resend in ${_formatSeconds(_resendSeconds)}'
                        : 'Resend',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        if (_otpSent && _resendSeconds == 0) ...[
          const SizedBox(height: 8),
          Text(
            'You can request a new code now',
            style: GoogleFonts.poppins(
              color: Colors.green[600],
              fontSize: 12,
            ),
          ),
        ],
        const SizedBox(height: 8),
        if (_otpVerified)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.check_circle, color: Colors.green),
              SizedBox(width: 6),
              Text('Phone verified'),
            ],
          ),
      ],
    );
  }

  Future<bool> _isPhoneNumberAvailable(String phone) async {
    try {
      // Check in skilled_workers collection
      final serviceWorkerQuery = await FirebaseFirestore.instance
          .collection('skilled_workers')
          .where('personalInfo.phoneNumber', isEqualTo: phone)
          .limit(1)
          .get();

      if (serviceWorkerQuery.docs.isNotEmpty) {
        return false;
      }

      // Check in homeowners collection
      final homeownerQuery = await FirebaseFirestore.instance
          .collection('homeowners')
          .where('mobileNumber', isEqualTo: phone)
          .limit(1)
          .get();

      if (homeownerQuery.docs.isNotEmpty) {
        return false;
      }

      return true;
    } catch (e) {
      debugPrint('Error checking phone availability: $e');
      return true; // Allow if check fails to avoid blocking users
    }
  }

  Future<void> _requestOtp() async {
    // Prevent multiple simultaneous requests
    if (_otpSending) return;

    try {
      setState(() {
        _otpSending = true;
        _otpSent = false;
      });

      final mobile = _completePhoneNumber.isNotEmpty
          ? _completePhoneNumber
          : _mobileNumberController.text.trim();

      // Check if phone number is already in use
      final isAvailable = await _isPhoneNumberAvailable(mobile);
      if (!isAvailable) {
        setState(() {
          _otpSending = false;
        });
        _showSnack(
            'This phone number is already registered. Please use a different number.',
            isError: true);
        return;
      }

      final uri = Uri.parse('$_apiBase/otp/request');
      final resp = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'phone': mobile, 'validityMinutes': 5}),
      );

      if (resp.statusCode == 200) {
        setState(() {
          _otpSent = true;
          _startResendCountdown(60);
        });
        _showSnack('OTP sent to $mobile');
      } else {
        setState(() {
          _otpSent = false;
        });
        final msg = _safeError(resp.body);
        _showSnack(msg, isError: true);
      }
    } catch (e) {
      setState(() {
        _otpSent = false;
      });
      _showSnack('Network error. Please check your connection.', isError: true);
    } finally {
      if (mounted) {
        setState(() {
          _otpSending = false;
        });
      }
    }
  }

  Future<void> _verifyOtp() async {
    if (_isVerifying) return;
    
    setState(() {
      _isVerifying = true;
    });

    try {
      final mobile = _completePhoneNumber.isNotEmpty
          ? _completePhoneNumber
          : _mobileNumberController.text.trim();
      final code = _otpController.text.trim();
      final uri = Uri.parse('$_apiBase/otp/verify');
      final resp = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'phone': mobile, 'code': code}),
      );
      if (resp.statusCode == 200) {
        setState(() {
          _otpVerified = true;
        });
        Fluttertoast.showToast(msg: 'Phone verified');
        // Auto-complete registration now
        _completeRegistration();
      } else {
        final msg = _safeError(resp.body);
        Fluttertoast.showToast(
            msg: msg.isNotEmpty ? msg : 'The verification code you entered is incorrect',
            backgroundColor: Colors.red,
            textColor: Colors.white);
      }
    } catch (e) {
      Fluttertoast.showToast(
          msg: 'Verification failed',
          backgroundColor: Colors.red,
          textColor: Colors.white);
    } finally {
      if (mounted) {
        setState(() {
          _isVerifying = false;
        });
      }
    }
  }

  void _startResendCountdown(int seconds) {
    _resendTimer?.cancel();
    setState(() {
      _resendSeconds = seconds;
    });
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_resendSeconds <= 1) {
        t.cancel();
        setState(() {
          _resendSeconds = 0;
        });
      } else {
        setState(() {
          _resendSeconds -= 1;
        });
      }
    });
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    Fluttertoast.showToast(
      msg: msg,
      backgroundColor: isError ? Colors.red : const Color(0xFF003B73),
      textColor: Colors.white,
      toastLength: Toast.LENGTH_SHORT,
    );
  }

  String _safeError(String body) {
    try {
      final m = jsonDecode(body);
      return m['error']?.toString() ?? 'Request failed';
    } catch (_) {
      return 'Request failed';
    }
  }

  String _formatSeconds(int s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return '$m:$ss';
  }

  Future<void> _handleContinue() async {
    // If just finished phone step, initiate OTP
    if (_currentStepIndex == 5) {
      final phone = _completePhoneNumber.isNotEmpty
          ? _completePhoneNumber
          : _mobileNumberController.text.trim();
      // Check if we have enough digits (at least 10)
      final phoneDigits =
          _mobileNumberController.text.trim().replaceAll(RegExp(r'\D'), '');
      if (phoneDigits.length >= 10) {
        setState(() {
          _isValidatingPhone = true;
        });

        // Check availability
        final isAvailable = await _isPhoneNumberAvailable(phone);

        setState(() {
          _isValidatingPhone = false;
        });

        if (!isAvailable) {
          _showSnack(
              'This phone number is already registered. Please use a different number.',
              isError: true);
          return;
        }

        setState(() {
          _currentStepIndex = 6;
        });

        // Only send OTP on initial load of OTP step
        if (_isInitialOtpLoad) {
          await _requestOtp();
          _isInitialOtpLoad = false;
        }
      } else {
        _showSnack('Please enter a valid phone number first', isError: true);
      }
      return;
    }
    // If on OTP step, require verification
    if (_currentStepIndex == 6) {
      if (!_otpVerified) {
        _showSnack('Please verify your phone number', isError: true);
        return;
      }
      // We're on the last step and OTP is verified → complete registration
      _completeRegistration();
      return;
    }
    _nextStep();
  }
}

class Routes {
  static const String dashboard = '/dashboard';
}
