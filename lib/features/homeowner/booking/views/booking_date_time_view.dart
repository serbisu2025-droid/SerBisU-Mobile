import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:scrollable_clean_calendar/controllers/clean_calendar_controller.dart';
import 'package:scrollable_clean_calendar/scrollable_clean_calendar.dart';
import 'package:scrollable_clean_calendar/utils/enums.dart';
import 'booking_address_view.dart';
import '../widgets/booking_timeline.dart';

class BookingDateTimeScreen extends StatefulWidget {
  final Map<String, dynamic> worker;

  const BookingDateTimeScreen({super.key, required this.worker});

  @override
  State<BookingDateTimeScreen> createState() => _BookingDateTimeScreenState();
}

class _BookingDateTimeScreenState extends State<BookingDateTimeScreen> {
  DateTime _selectedDate = DateTime.now();
  String? _selectedTime;
  String? _selectedService;
  final TextEditingController _notesController = TextEditingController();
  late CleanCalendarController _calendarController;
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

  List<String> _workerServices = [];
  bool _loadingServices = true;

  Map<String, dynamic>? _selectedPriceRate; // { baseRate, rateType }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _calendarController = CleanCalendarController(
      minDate: now,
      maxDate: now.add(const Duration(days: 90)),
      rangeMode: false,
      initialDateSelected: _selectedDate,
      initialFocusDate: _selectedDate, // scroll to this month when opened
      onDayTapped: (date) {
        setState(() {
          _selectedDate = DateTime(date.year, date.month, date.day);
        });
      },
      weekdayStart: DateTime.monday,
    );
    _ensureServicePricing().then((_) => _loadWorkerServices());
  }

  @override
  void dispose() {
    _calendarController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _ensureServicePricing() async {
    try {
      final hasPricing = widget.worker.containsKey('servicePricing') &&
          widget.worker['servicePricing'] is Map<String, dynamic>;
      final String? workerId = widget.worker['uid']?.toString();
      if (!hasPricing && workerId != null && workerId.isNotEmpty) {
        final doc = await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(workerId)
            .get();
        if (doc.exists) {
          final data = doc.data() ?? {};
          // Merge back into worker map so subsequent logic can use it
          widget.worker['servicePricing'] = data['servicePricing'] ?? {};
          widget.worker['priceRate'] =
              widget.worker['priceRate'] ?? data['priceRate'];
          // Also merge services for better selection
          widget.worker['services'] =
              widget.worker['services'] ?? data['services'];
          widget.worker['serviceInfo'] =
              widget.worker['serviceInfo'] ?? data['serviceInfo'];
          widget.worker['serviceType'] =
              widget.worker['serviceType'] ?? data['serviceType'];
        }
      }
    } catch (_) {}
  }

  Map<String, dynamic>? _resolvePriceRateForService(String? serviceName) {
    if (serviceName == null || serviceName.trim().isEmpty) return null;
    try {
      final dynamic sp = widget.worker['servicePricing'];
      if (sp is Map<String, dynamic>) {
        final dynamic entry = sp[serviceName];
        if (entry is Map<String, dynamic>) {
          final dynamic baseAny = entry['baseRate'];
          double? base;
          if (baseAny is num) base = baseAny.toDouble();
          if (baseAny is String) base = double.tryParse(baseAny);
          final String rateType = (entry['rateType'] as String?) ??
              (widget.worker['priceRate']?['rateType'] as String? ??
                  'Per Hour');
          if (base != null) {
            return {'baseRate': base, 'rateType': rateType};
          }
        }
      }
    } catch (_) {}

    // Fallback to global priceRate
    final dynamic fallback = widget.worker['priceRate'];
    if (fallback is Map<String, dynamic>) {
      final dynamic baseAny = fallback['baseRate'];
      double? base;
      if (baseAny is num) base = baseAny.toDouble();
      if (baseAny is String) base = double.tryParse(baseAny);
      final String rateType = (fallback['rateType'] as String?) ?? 'Per Hour';
      if (base != null) {
        return {'baseRate': base, 'rateType': rateType};
      }
    }

    return null;
  }

  Future<void> _loadWorkerServices() async {
    final Set<String> names = {};
    final List<String> potentialIds = [];

    // Gather from worker['services'] which may be IDs, names, or maps
    try {
      final dynamic raw = widget.worker['services'];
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
        widget.worker['serviceInfo']?['serviceType']?.toString();
    final String? primaryB = widget.worker['serviceType']?.toString();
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
      _workerServices = result;
      if (_workerServices.isNotEmpty) {
        _selectedService = _workerServices.first;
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
        backgroundColor: const Color(0xFF003B73),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _selectedService ??
              (widget.worker['serviceType']?.toString() ?? 'Select Service'),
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
                      if (_loadingServices || _workerServices.isNotEmpty) ...[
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16.0,
                            ),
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
                              children: _workerServices.map((svc) {
                                final isSelected = _selectedService == svc;
                                return InkWell(
                                  onTap: () {
                                    setState(() {
                                      _selectedService = svc;
                                      _selectedPriceRate =
                                          _resolvePriceRateForService(
                                        _selectedService,
                                      );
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
                        child: SizedBox(
                          height: 1100, // Sufficient height for 3-4 months vertically
                          child: ScrollConfiguration(
                            behavior:
                                ScrollConfiguration.of(context).copyWith(
                              physics: const NeverScrollableScrollPhysics(),
                            ),
                            child: ScrollableCleanCalendar(
                              calendarController: _calendarController,
                              layout: Layout.BEAUTY,
                              daySelectedBackgroundColor:
                                  const Color(0xFF003B73),
                              dayBackgroundColor: Colors.white,
                              dayRadius: 8,
                              monthTextStyle: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF003B73),
                              ),
                              weekdayTextStyle: GoogleFonts.poppins(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey[700],
                              ),
                              dayTextStyle: GoogleFonts.poppins(
                                fontSize: 14,
                                color: Colors.black87,
                              ),
                            ),
                          ),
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
                          'Notes for Skilled Worker',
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
                              final Map<String, dynamic> workerWithPrice = {
                                ...widget.worker,
                                'priceRate': _selectedPriceRate,
                              };
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => BookingAddressScreen(
                                    worker: workerWithPrice,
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
                          horizontal: 24,
                          vertical: 0,
                        ),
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
