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
  String? _selectedBusinessType;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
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
           _selectedBusinessType != null;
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
          // Phone captured later with OTP verification
        },
        // Ensure verificationData is preserved
        'verificationData': widget.userData['verificationData'] ?? {},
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

            // Mobile number removed – now captured at the end with OTP
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _businessNameController.dispose();
    super.dispose();
  }
}
