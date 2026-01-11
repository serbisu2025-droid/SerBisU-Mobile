import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:table_calendar/table_calendar.dart';
import 'booking_address_screen.dart';
import 'widgets/booking_timeline.dart';
import 'package:get/get.dart';

class BookingDateTimeScreen extends StatefulWidget {
  final Map<String, dynamic> provider;

  const BookingDateTimeScreen({
    super.key,
    required this.provider,
  });

  @override
  State<BookingDateTimeScreen> createState() => _BookingDateTimeScreenState();
}

class _BookingDateTimeScreenState extends State<BookingDateTimeScreen> {
  DateTime _selectedDate = DateTime.now();
  String? _selectedTime;
  String? _selectedService;
  final TextEditingController _notesController = TextEditingController();
  final List<String> _timeSlots = [
    '9:00 AM',
    '10:00 AM',
    '11:00 AM',
    '12:00 PM',
    '1:00 PM',
    '2:00 PM',
    '3:00 PM',
    '4:00 PM',
    '5:00 PM',
    '6:00 PM',
    '7:00 PM',
    '8:00 PM',
  ];

  List<String> _providerServices = [];
  bool _loadingServices = true;

  Map<String, dynamic>? _selectedPriceRate; // { baseRate, rateType }

  @override
  void initState() {
    super.initState();
    _ensureServicePricing().then((_) => _loadProviderServices());
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _ensureServicePricing() async {
    try {
      final hasPricing = widget.provider.containsKey('servicePricing') &&
          widget.provider['servicePricing'] is Map<String, dynamic>;
      final String? providerId = widget.provider['uid']?.toString();
      if (!hasPricing && providerId != null && providerId.isNotEmpty) {
        final doc = await FirebaseFirestore.instance
            .collection('service_providers')
            .doc(providerId)
            .get();
        if (doc.exists) {
          final data = doc.data() ?? {};
          // Merge back into provider map so subsequent logic can use it
          widget.provider['servicePricing'] = data['servicePricing'] ?? {};
          widget.provider['priceRate'] =
              widget.provider['priceRate'] ?? data['priceRate'];
          // Also merge services for better selection
          widget.provider['services'] =
              widget.provider['services'] ?? data['services'];
          widget.provider['serviceInfo'] =
              widget.provider['serviceInfo'] ?? data['serviceInfo'];
          widget.provider['serviceType'] =
              widget.provider['serviceType'] ?? data['serviceType'];
        }
      }
    } catch (_) {}
  }

  Map<String, dynamic>? _resolvePriceRateForService(String? serviceName) {
    if (serviceName == null || serviceName.trim().isEmpty) return null;
    try {
      final dynamic sp = widget.provider['servicePricing'];
      if (sp is Map<String, dynamic>) {
        final dynamic entry = sp[serviceName];
        if (entry is Map<String, dynamic>) {
          final dynamic baseAny = entry['baseRate'];
          double? base;
          if (baseAny is num) base = baseAny.toDouble();
          if (baseAny is String) base = double.tryParse(baseAny);
          final String rateType = (entry['rateType'] as String?) ??
              (widget.provider['priceRate']?['rateType'] as String? ??
                  'Per Hour');
          if (base != null) {
            return {
              'baseRate': base,
              'rateType': rateType,
            };
          }
        }
      }
    } catch (_) {}

    // Fallback to global priceRate
    final dynamic fallback = widget.provider['priceRate'];
    if (fallback is Map<String, dynamic>) {
      final dynamic baseAny = fallback['baseRate'];
      double? base;
      if (baseAny is num) base = baseAny.toDouble();
      if (baseAny is String) base = double.tryParse(baseAny);
      final String rateType = (fallback['rateType'] as String?) ?? 'Per Hour';
      if (base != null) {
        return {
          'baseRate': base,
          'rateType': rateType,
        };
      }
    }

    return null;
  }

  Future<void> _loadProviderServices() async {
    final Set<String> names = {};
    final List<String> potentialIds = [];

    // Gather from provider['services'] which may be IDs, names, or maps
    try {
      final dynamic raw = widget.provider['services'];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map) {
            final String? name = item['name']?.toString();
            final String? id = (item['id'] ?? item['serviceId'])?.toString();
            if (name != null && name.isNotEmpty) names.add(name);
            if (id != null && id.isNotEmpty) potentialIds.add(id);
          } else if (item is String) {
            // Could be an ID or a direct name. Try to resolve via doc fetch later.
            if (item.isNotEmpty) potentialIds.add(item);
          }
        }
      }
    } catch (_) {}

    // Add primary/fallback service type fields
    final String? primaryA =
        widget.provider['serviceInfo']?['serviceType']?.toString();
    final String? primaryB = widget.provider['serviceType']?.toString();
    for (final p in [primaryA, primaryB]) {
      if (p != null && p.isNotEmpty) names.add(p);
    }

    // Resolve potentialIds against services collection (chunked whereIn by documentId)
    try {
      if (potentialIds.isNotEmpty) {
        final List<String> uniqueIds = potentialIds.toSet().toList();
        const int chunkSize = 10; // Firestore whereIn limit
        for (int i = 0; i < uniqueIds.length; i += chunkSize) {
          final List<String> chunk = uniqueIds.sublist(
            i,
            i + chunkSize > uniqueIds.length ? uniqueIds.length : i + chunkSize,
          );
          final QuerySnapshot<Map<String, dynamic>> qs = await FirebaseFirestore
              .instance
              .collection('services')
              .where(FieldPath.documentId, whereIn: chunk)
              .get();
          for (final doc in qs.docs) {
            final data = doc.data();
            final String? n = data['name']?.toString();
            if (n != null && n.isNotEmpty) names.add(n);
          }
        }

        // Any IDs that didn't resolve to a doc name: treat them as names
        // (avoids losing entries if they were actually names)
        for (final id in uniqueIds) {
          // If already resolved to a different name via doc, skip adding raw id
          // Otherwise, add as-is
          if (!names.contains(id)) {
            names.add(id);
          }
        }
      }
    } catch (_) {
      // On any failure, at least surface the raw entries
      for (final id in potentialIds) {
        if (id.isNotEmpty) names.add(id);
      }
    }

    final List<String> result = names.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    setState(() {
      _providerServices = result;
      if (_providerServices.isNotEmpty) {
        _selectedService = _providerServices.first;
        _selectedPriceRate = _resolvePriceRateForService(_selectedService);
      }
      _loadingServices = false;
    });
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
          _selectedService ??
              (widget.provider['serviceType']?.toString() ?? 'Select Service'),
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: Stack(
        children: [
          Column(
            children: [
              const BookingTimeline(currentStep: 1),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_loadingServices || _providerServices.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Text(
                            'Select Service',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF1A1A1A),
                            ),
                          ),
                        ),
                        if (_loadingServices) ...[
                          Padding(
                            padding:
                                const EdgeInsets.symmetric(horizontal: 16.0),
                            child: LinearProgressIndicator(
                              minHeight: 2,
                              color: const Color(0xFF003B73),
                              backgroundColor: Colors.grey[200],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ] else ...[
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 16),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _providerServices.map((svc) {
                                final isSelected = _selectedService == svc;
                                return InkWell(
                                  onTap: () {
                                    setState(() {
                                      _selectedService = svc;
                                      _selectedPriceRate =
                                          _resolvePriceRateForService(
                                              _selectedService);
                                    });
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? const Color(0xFF003B73)
                                          : Colors.white,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: isSelected
                                            ? const Color(0xFF003B73)
                                            : Colors.grey[300]!,
                                      ),
                                    ),
                                    child: Text(
                                      svc,
                                      style: GoogleFonts.poppins(
                                        color: isSelected
                                            ? Colors.white
                                            : Colors.grey[800],
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          // Removed inline price display under service chips
                          const SizedBox(height: 16),
                        ],
                      ],
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text(
                          'Select Date',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1A1A1A),
                          ),
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[200]!),
                        ),
                        child: TableCalendar(
                          firstDay: DateTime.now(),
                          lastDay: DateTime.now().add(const Duration(days: 90)),
                          focusedDay: _selectedDate,
                          selectedDayPredicate: (day) =>
                              isSameDay(_selectedDate, day),
                          calendarFormat: CalendarFormat.month,
                          headerStyle: HeaderStyle(
                            titleTextStyle: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                            formatButtonVisible: false,
                          ),
                          calendarStyle: CalendarStyle(
                            selectedDecoration: const BoxDecoration(
                              color: Color(0xFF003B73),
                              shape: BoxShape.circle,
                            ),
                            todayDecoration: BoxDecoration(
                              color: const Color(0xFF003B73)
                                  .withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                            ),
                          ),
                          onDaySelected: (selectedDay, focusedDay) {
                            setState(() {
                              _selectedDate = selectedDay;
                            });
                          },
                        ),
                      ),
                      const SizedBox(height: 24),
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text(
                          'Select Hours',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1A1A1A),
                          ),
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _timeSlots.map((time) {
                            final isSelected = _selectedTime == time;
                            return InkWell(
                              onTap: () {
                                setState(() {
                                  _selectedTime = time;
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFF003B73)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: isSelected
                                        ? const Color(0xFF003B73)
                                        : Colors.grey[300]!,
                                  ),
                                ),
                                child: Text(
                                  time,
                                  style: GoogleFonts.poppins(
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.grey[700],
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text(
                          'Notes for Service Provider',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1A1A1A),
                          ),
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[200]!),
                        ),
                        child: TextField(
                          controller: _notesController,
                          maxLines: 3,
                          decoration: InputDecoration(
                            hintText:
                                'Add any special instructions or details...',
                            hintStyle: GoogleFonts.poppins(
                              fontSize: 14,
                              color: Colors.grey[400],
                            ),
                            contentPadding: const EdgeInsets.all(16),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      // Add padding at the bottom for the button
                      const SizedBox(height: 100),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Sticky price bar with Next button
          Positioned(
            bottom: 20,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
                border: Border.all(color: Colors.grey[200]!),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Price',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _selectedPriceRate != null &&
                                    _selectedPriceRate!['baseRate'] != null
                                ? 'P${(_selectedPriceRate!['baseRate'] as num).toStringAsFixed(2)}'
                                : '—',
                            style: GoogleFonts.poppins(
                              fontSize: 22,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF003B73),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _selectedPriceRate != null &&
                                    _selectedPriceRate!['rateType'] != null
                                ? (_selectedPriceRate!['rateType'] as String)
                                : '',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: Colors.grey[700],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      onPressed: _selectedTime == null ||
                              _selectedService == null ||
                              _selectedPriceRate == null
                          ? null
                          : () {
                              final Map<String, dynamic> providerWithPrice = {
                                ...widget.provider,
                                'priceRate': _selectedPriceRate,
                              };
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => BookingAddressScreen(
                                    provider: providerWithPrice,
                                    selectedDate: _selectedDate,
                                    selectedTime: _selectedTime!,
                                    selectedService: _selectedService!,
                                    notes: _notesController.text,
                                  ),
                                ),
                              );
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF003B73),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 24, vertical: 0),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        'Next',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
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
    );
  }
}
