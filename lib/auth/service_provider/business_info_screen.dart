import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'service_offer_selection.dart';
import 'utils/registration_progress.dart';
import 'widgets/registration_steps_widget.dart';

class BusinessInfoScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const BusinessInfoScreen({
    super.key,
    required this.userData,
  });

  @override
  State<BusinessInfoScreen> createState() => _BusinessInfoScreenState();
}

class _BusinessInfoScreenState extends State<BusinessInfoScreen> {
  final _formKey = GlobalKey<FormState>();
  final _businessNameController = TextEditingController();
  final _businessPhoneController = TextEditingController();
  String? _selectedBusinessType;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Debug userData to understand why navigation is incorrect
    debugPrint('BusinessInfoScreen - Full userData: ${widget.userData}');
    debugPrint('BusinessInfoScreen - Provider Type: ${widget.userData['serviceInfo']?['providerType']}');
  }

  final List<String> _businessTypes = [
    'Sole Proprietorship',
    'Partnership',
    'Corporation',
    'Limited Liability Company (LLC)',
    'Small Business',
  ];

  bool get _isFormValid {
    return _businessNameController.text.isNotEmpty && 
           _selectedBusinessType != null && 
           _businessPhoneController.text.isNotEmpty;
  }

  void _submitForm() {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() => _isLoading = true);
      
      // Get data from previous screens (assuming it was passed to this screen)
      final userData = {
        ...widget.userData, // Pass data from previous screen
        'businessInfo': {
          ...widget.userData['businessInfo'] ?? {},
          'businessName': _businessNameController.text,
          'businessType': _selectedBusinessType,
          'businessPhone': _businessPhoneController.text,
        },
      };

      // Simulate network delay for demo
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          setState(() => _isLoading = false);
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ServiceOfferSelectionScreen(
                userData: userData,
              ),
            ),
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return RegistrationStepsWidget(
      currentScreen: ServiceProviderRegistrationScreen.businessInfo,
      title: 'Business Information',
      description: 'Tell us about your business',
      canContinue: _isFormValid,
      isLoading: _isLoading,
      onContinue: _submitForm,
      content: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Business Name Field
            TextFormField(
              controller: _businessNameController,
              decoration: InputDecoration(
                labelText: 'Business Name',
                labelStyle: GoogleFonts.poppins(color: Colors.grey[700]),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey[300]!),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                      color: Color(0xFF003B73), width: 1.5),
                ),
                filled: true,
                fillColor: Colors.white,
              ),
              validator: (value) => value?.isEmpty ?? true
                  ? 'Please enter your business name'
                  : null,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 20),

            // Business Type Dropdown
            DropdownButtonFormField<String>(
              decoration: InputDecoration(
                labelText: 'Business Type',
                labelStyle: GoogleFonts.poppins(color: Colors.grey[700]),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey[300]!),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                      color: Color(0xFF003B73), width: 1.5),
                ),
                filled: true,
                fillColor: Colors.white,
              ),
              value: _selectedBusinessType,
              items: _businessTypes.map((type) {
                return DropdownMenuItem(
                  value: type,
                  child: Text(
                    type,
                    style: GoogleFonts.poppins(),
                  ),
                );
              }).toList(),
              onChanged: (value) {
                setState(() {
                  _selectedBusinessType = value;
                });
              },
              validator: (value) =>
                  value == null ? 'Please select a business type' : null,
            ),
            const SizedBox(height: 20),

            // Business Phone Field
            TextFormField(
              controller: _businessPhoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: 'Mobile Number',
                hintText: '09XXXXXXXXX',
                labelStyle: GoogleFonts.poppins(color: Colors.grey[700]),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey[300]!),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(
                      color: Color(0xFF003B73), width: 1.5),
                ),
                filled: true,
                fillColor: Colors.white,
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter your business phone';
                }
                if (value.length != 11) {
                  return 'Phone number must be 11 digits';
                }
                if (!value.startsWith('09')) {
                  return 'Phone number must start with 09';
                }
                if (!RegExp(r'^[0-9]+$').hasMatch(value)) {
                  return 'Phone number must contain only digits';
                }
                return null;
              },
              onChanged: (_) => setState(() {}),
              maxLength: 11,
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _businessNameController.dispose();
    _businessPhoneController.dispose();
    super.dispose();
  }
}
