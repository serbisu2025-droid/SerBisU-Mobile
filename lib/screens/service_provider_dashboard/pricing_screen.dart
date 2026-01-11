import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:get/get.dart';

class PricingScreen extends StatefulWidget {
  const PricingScreen({super.key});

  @override
  State<PricingScreen> createState() => _PricingScreenState();
}

class _PricingScreenState extends State<PricingScreen> {
  final _formKey = GlobalKey<FormState>();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isLoading = true;
  bool _isSaving = false;

  final List<String> _rateTypes = [
    'Per Hour',
    'Per Day',
    'Per Job',
  ];

  // Per-service pricing state
  final Map<String, TextEditingController> _serviceRateControllers = {};
  final Map<String, String> _serviceRateTypeByService = {};
  List<String> _servicesOffered = [];

  static const String _defaultRateType = 'Per Hour';

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  @override
  void dispose() {
    // Dispose per-service controllers
    for (final controller in _serviceRateControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadUserData() async {
    setState(() => _isLoading = true);

    try {
      final user = _auth.currentUser;
      if (user != null) {
        final doc = await _firestore
            .collection('service_providers')
            .doc(user.uid)
            .get();

        if (doc.exists && mounted) {
          final data = doc.data() ?? {};
          setState(() {
            // Load offered services
            final List<dynamic> servicesRaw =
                List<dynamic>.from(data['services'] ?? const []);
            final String? primaryService = data['serviceInfo']?['serviceType'];
            final Set<String> servicesSet = {
              ...servicesRaw.whereType<String>(),
              if (primaryService != null && primaryService.trim().isNotEmpty)
                primaryService.trim(),
            };
            _servicesOffered = servicesSet.toList()..sort();

            // Load per-service pricing and seed controllers
            Map<String, dynamic> servicePricing =
                Map<String, dynamic>.from(data['servicePricing'] ?? {});

            // If no servicePricing data, try to convert from legacy priceRate format
            if (servicePricing.isEmpty && data['priceRate'] != null) {
              final priceRate = data['priceRate'] as Map<String, dynamic>?;
              if (priceRate != null && priceRate.isNotEmpty) {
                // Convert legacy priceRate to servicePricing format for the first service
                final firstService =
                    _servicesOffered.isNotEmpty ? _servicesOffered.first : null;
                if (firstService != null) {
                  servicePricing[firstService] = {
                    'baseRate': priceRate['baseRate'] ?? 0.0,
                    'rateType': priceRate['rateType'] ?? _defaultRateType,
                  };
                }
              }
            }

            for (final service in _servicesOffered) {
              // Controller
              final ctrl = TextEditingController();
              final dynamic priceEntry = servicePricing[service];
              if (priceEntry is Map<String, dynamic>) {
                final dynamic baseRateAny = priceEntry['baseRate'];
                if (baseRateAny is num) {
                  ctrl.text = baseRateAny.toString();
                } else if (baseRateAny is String) {
                  ctrl.text = baseRateAny;
                }
                final String? rateType = priceEntry['rateType'] as String?;
                if (rateType != null && _rateTypes.contains(rateType)) {
                  _serviceRateTypeByService[service] = rateType;
                }
              }
              // Defaults if not provided
              _serviceRateControllers[service] = ctrl;
              _serviceRateTypeByService.putIfAbsent(
                  service, () => _defaultRateType);
            }

            _isLoading = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
      if (mounted) {
        Fluttertoast.showToast(
          msg: 'Failed to load pricing information. Please try again.',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveChanges() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('User not logged in');

      // Build servicePricing map
      final Map<String, dynamic> servicePricing = {};
      for (final service in _servicesOffered) {
        final String raw = _serviceRateControllers[service]?.text.trim() ?? '';
        if (raw.isEmpty) {
          throw Exception('Please enter a price for $service');
        }
        double parsed;
        try {
          parsed = double.parse(raw);
        } catch (e) {
          throw Exception('Invalid price for $service');
        }
        if (parsed <= 0) {
          throw Exception('Price for $service must be greater than zero');
        }
        servicePricing[service] = {
          'baseRate': parsed,
          'rateType': _serviceRateTypeByService[service] ?? _defaultRateType,
        };
      }

      // Update both servicePricing and legacy priceRate for backward compatibility
      final updateData = {
        'servicePricing': servicePricing,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      // Also update legacy priceRate with the first service's data for backward compatibility
      if (servicePricing.isNotEmpty) {
        final firstService = servicePricing.keys.first;
        final firstServiceData = servicePricing[firstService];
        updateData['priceRate'] = {
          'baseRate': firstServiceData['baseRate'],
          'rateType': firstServiceData['rateType'],
        };
      }

      await _firestore
          .collection('service_providers')
          .doc(user.uid)
          .update(updateData);

      if (mounted) {
        Fluttertoast.showToast(
          msg: 'Your pricing information has been updated.',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: Colors.green,
          textColor: Colors.white,
        );
        Get.back(result: true);
      }
    } catch (e) {
      debugPrint('Error saving pricing info: $e');
      if (mounted) {
        Fluttertoast.showToast(
          msg: 'Failed to update pricing. Please try again.',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF1e40af), // #1e40af
                Color(0xFF3b82f6), // #3b82f6
              ],
            ),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.back(),
        ),
        title: Text(
          'Pricing',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
      body: _isLoading
          ? SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    height: 20,
                    color: Colors.grey[200],
                  ),
                  const SizedBox(height: 24),

                  // Per-service skeleton
                  Container(
                    width: 180,
                    height: 22,
                    color: Colors.grey[200],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          height: 16,
                          color: Colors.grey[200],
                        ),
                        const SizedBox(height: 16),
                        Container(
                          width: double.infinity,
                          height: 50,
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey[300]!),
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Save Button skeleton
                  Container(
                    width: double.infinity,
                    height: 56,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ],
              ),
            )
          : Form(
              key: _formKey,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Set pricing for each service you offer',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Per-service pricing section only
                      _buildSectionHeader('Per-Service Pricing'),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: _servicesOffered.isEmpty
                            ? Text(
                                'No services found. Add services in your profile to set per-service prices.',
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  color: Colors.grey[600],
                                ),
                              )
                            : Column(
                                children: _servicesOffered.map((service) {
                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          service,
                                          style: GoogleFonts.poppins(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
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
                                                        BorderRadius.circular(
                                                            12),
                                                  ),
                                                  contentPadding:
                                                      const EdgeInsets
                                                          .symmetric(
                                                    horizontal: 16,
                                                    vertical: 14,
                                                  ),
                                                ),
                                                validator: (value) {
                                                  if (value == null ||
                                                      value.trim().isEmpty) {
                                                    return 'Enter price';
                                                  }
                                                  try {
                                                    final rate =
                                                        double.parse(value);
                                                    if (rate <= 0) {
                                                      return 'Must be > 0';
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
                                              width: 150,
                                              child: DropdownButtonFormField<
                                                  String>(
                                                value:
                                                    _serviceRateTypeByService[
                                                            service] ??
                                                        _defaultRateType,
                                                items: _rateTypes
                                                    .map((type) =>
                                                        DropdownMenuItem<
                                                            String>(
                                                          value: type,
                                                          child: Text(type),
                                                        ))
                                                    .toList(),
                                                onChanged: (val) {
                                                  setState(() {
                                                    _serviceRateTypeByService[
                                                            service] =
                                                        val ?? _defaultRateType;
                                                  });
                                                },
                                                decoration: InputDecoration(
                                                  labelText: 'Rate Type',
                                                  border: OutlineInputBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            12),
                                                  ),
                                                  contentPadding:
                                                      const EdgeInsets
                                                          .symmetric(
                                                    horizontal: 12,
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
                                }).toList(),
                              ),
                      ),

                      const SizedBox(height: 24),

                      // Save Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _isSaving ? null : _saveChanges,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF003B73),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                          child: _isSaving
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white),
                                  ),
                                )
                              : Text(
                                  'Save Changes',
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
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
}
