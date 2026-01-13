import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'document_upload_screen.dart';
import '../utils/registration_progress.dart';

class PriceRateScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const PriceRateScreen({
    super.key,
    required this.userData,
  });

  @override
  State<PriceRateScreen> createState() => _PriceRateScreenState();
}

class _PriceRateScreenState extends State<PriceRateScreen> {
  final _formKey = GlobalKey<FormState>();

  final List<String> _rateTypes = [
    'Per Hour',
    'Per Day',
    'Per Job',
  ];

  // Per-service pricing state
  final Map<String, TextEditingController> _serviceRateControllers = {};
  final Map<String, String> _serviceRateTypeByService = {};
  List<String> _servicesOffered = [];

  @override
  void initState() {
    super.initState();
    _loadServices();
  }

  @override
  void dispose() {
    // Dispose per-service controllers
    for (final controller in _serviceRateControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _loadServices() {
    // Load services from userData
    final List<dynamic> servicesRaw =
        List<dynamic>.from(widget.userData['services'] ?? []);
    final String? primaryService =
        widget.userData['serviceInfo']?['serviceType'];

    final Set<String> servicesSet = {
      ...servicesRaw.whereType<String>(),
      if (primaryService != null && primaryService.trim().isNotEmpty)
        primaryService.trim(),
    };

    _servicesOffered = servicesSet.toList()..sort();

    // Initialize controllers for each service
    for (final service in _servicesOffered) {
      _serviceRateControllers[service] = TextEditingController();
      _serviceRateTypeByService[service] = 'Per Hour'; // Default rate type
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Skilled Worker Setup',
          style: GoogleFonts.poppins(
            color: const Color(0xFF003B73),
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Progress bar
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
              child: RegistrationProgress.buildProgressIndicator(
                SkilledWorkerRegistrationScreen.priceRate,
                isFreelancer: widget.userData['serviceInfo']?['workerType'] ==
                    'Freelancer',
              ),
            ),

            Expanded(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Set Your Price Rate',
                            style: GoogleFonts.poppins(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF1E1E1E),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Define your base rate for your services',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(horizontal: 24.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Per-Service Pricing
                            if (_servicesOffered.isNotEmpty) ...[
                              Text(
                                'Set rates for each service',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 16),
                              ..._servicesOffered.map((service) {
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 16),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.grey[50],
                                    borderRadius: BorderRadius.circular(12),
                                    border:
                                        Border.all(color: Colors.grey[200]!),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        service,
                                        style: GoogleFonts.poppins(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFF003B73),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: TextFormField(
                                              controller:
                                                  _serviceRateControllers[
                                                      service],
                                              keyboardType:
                                                  TextInputType.number,
                                              inputFormatters: [
                                                FilteringTextInputFormatter
                                                    .allow(RegExp(
                                                        r'^\d+\.?\d{0,2}')),
                                              ],
                                              decoration: InputDecoration(
                                                labelText: 'Price (PHP)',
                                                prefixText: 'P ',
                                                border: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                contentPadding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 12,
                                                ),
                                              ),
                                              validator: (value) {
                                                if (value == null ||
                                                    value.trim().isEmpty) {
                                                  return 'Enter price for $service';
                                                }
                                                try {
                                                  final rate =
                                                      double.parse(value);
                                                  if (rate <= 0) {
                                                    return 'Must be > 0';
                                                  }
                                                  if (rate > 20000) {
                                                    return 'Max ₱20,000';
                                                  }
                                                } catch (_) {
                                                  return 'Invalid number';
                                                }
                                                return null;
                                              },
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          SizedBox(
                                            width: 120,
                                            child:
                                                DropdownButtonFormField<String>(
                                              initialValue: _serviceRateTypeByService[
                                                      service] ??
                                                  'Per Hour',
                                              items: _rateTypes
                                                  .map((type) =>
                                                      DropdownMenuItem<String>(
                                                        value: type,
                                                        child: Text(
                                                          type,
                                                          style: GoogleFonts
                                                              .poppins(
                                                                  fontSize: 14),
                                                        ),
                                                      ))
                                                  .toList(),
                                              onChanged: (val) {
                                                setState(() {
                                                  _serviceRateTypeByService[
                                                          service] =
                                                      val ?? 'Per Hour';
                                                });
                                              },
                                              decoration: InputDecoration(
                                                labelText: 'Rate Type',
                                                border: OutlineInputBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(8),
                                                ),
                                                contentPadding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 4,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ] else ...[
                              // Fallback for no services
                              Text(
                                'No services found. Please go back and select services first.',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: ElevatedButton(
                        onPressed: _servicesOffered.isNotEmpty
                            ? () {
                                if (_formKey.currentState!.validate()) {
                                  // Per-service pricing
                                  final Map<String, dynamic> servicePricing =
                                      {};
                                  for (final service in _servicesOffered) {
                                    final String raw =
                                        _serviceRateControllers[service]
                                                ?.text
                                                .trim() ??
                                            '';
                                    if (raw.isNotEmpty) {
                                      final double rate = double.parse(raw);
                                      servicePricing[service] = {
                                        'baseRate': rate,
                                        'rateType': _serviceRateTypeByService[
                                                service] ??
                                            'Per Hour',
                                      };
                                    }
                                  }

                                  final updatedUserData = {
                                    ...widget.userData,
                                    'servicePricing': servicePricing,
                                    // Keep legacy priceRate for backward compatibility
                                    'priceRate': {
                                      'baseRate': servicePricing.isNotEmpty
                                          ? servicePricing
                                              .values.first['baseRate']
                                          : 0.0,
                                      'rateType': servicePricing.isNotEmpty
                                          ? servicePricing
                                              .values.first['rateType']
                                          : 'Per Hour',
                                    },
                                    // Ensure verificationData is preserved
                                    'verificationData':
                                        widget.userData['verificationData'] ??
                                            {},
                                  };

                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          DocumentUploadScreen(
                                        userData: updatedUserData,
                                      ),
                                    ),
                                  );
                                }
                              }
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _servicesOffered.isNotEmpty
                              ? const Color(0xFF003B73)
                              : Colors.grey[300],
                          foregroundColor: _servicesOffered.isNotEmpty
                              ? Colors.white
                              : Colors.grey[600],
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                          minimumSize: const Size(double.infinity, 56),
                        ),
                        child: Text(
                          'Continue',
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
          ],
        ),
      ),
    );
  }
}
