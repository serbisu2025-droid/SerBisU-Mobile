// ignore_for_file: unused_field

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_fonts/google_fonts.dart';
import 'skilled_worker_bio_screen.dart';
import '../utils/registration_progress.dart';

class ServiceWorkingHoursScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const ServiceWorkingHoursScreen({
    super.key,
    required this.userData,
  });

  @override
  State<ServiceWorkingHoursScreen> createState() =>
      _ServiceWorkingHoursScreenState();
}

class _ServiceWorkingHoursScreenState extends State<ServiceWorkingHoursScreen> {
  // Time selection variables
  int _fromHour = 9;
  int _toHour = 17;
  bool _fromIsAm = true;
  bool _toIsAm = false;
  bool _fromFixIt = false;

  // Days of the week
  final List<String> _daysOfWeek = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday'
  ];

  // Selected working days
  final Set<String> _selectedDays = {
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday'
  };

  // Format time to include AM/PM
  String _formatTimeWithAmPm(int hour, bool isAm) {
    final formattedHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    final period = isAm ? 'AM' : 'PM';
    return '$formattedHour:00 $period';
  }

  void _showTimePickerDialog(BuildContext context, bool isFromTime) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext context) {
        // Local variables for selection (to avoid changing state until confirmed)
        int selectedHour = isFromTime ? _fromHour : _toHour;
        bool selectedIsAm = isFromTime ? _fromIsAm : _toIsAm;

        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Container(
              padding: const EdgeInsets.all(20),
              height: 300,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isFromTime ? 'Select Start Time' : 'Select End Time',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF003B73),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Hour picker
                      SizedBox(
                        width: 70,
                        height: 120,
                        child: CupertinoPicker(
                          itemExtent: 40,
                          onSelectedItemChanged: (index) {
                            setModalState(() {
                              selectedHour = index + 1; // Hours 1-12
                            });
                          },
                          scrollController: FixedExtentScrollController(
                            initialItem: (selectedIsAm
                                    ? selectedHour
                                    : (selectedHour % 12)) -
                                1,
                          ),
                          children: List<Widget>.generate(12, (index) {
                            return Center(
                              child: Text(
                                '${index + 1}',
                                style: GoogleFonts.poppins(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        ':00',
                        style: GoogleFonts.poppins(
                          fontSize: 22,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 24),
                      // AM/PM picker
                      SizedBox(
                        width: 70,
                        height: 120,
                        child: CupertinoPicker(
                          itemExtent: 40,
                          onSelectedItemChanged: (index) {
                            setModalState(() {
                              selectedIsAm = index == 0;
                            });
                          },
                          scrollController: FixedExtentScrollController(
                            initialItem: selectedIsAm ? 0 : 1,
                          ),
                          children: const [
                            Center(child: Text('AM')),
                            Center(child: Text('PM')),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          'Cancel',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            color: Colors.grey[700],
                          ),
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          setState(() {
                            if (isFromTime) {
                              _fromHour = selectedHour;
                              _fromIsAm = selectedIsAm;
                              // Convert to 24-hour format for internal use
                              _fromHour = selectedIsAm
                                  ? (selectedHour == 12 ? 0 : selectedHour)
                                  : (selectedHour == 12
                                      ? 12
                                      : selectedHour + 12);
                            } else {
                              _toHour = selectedHour;
                              _toIsAm = selectedIsAm;
                              // Convert to 24-hour format for internal use
                              _toHour = selectedIsAm
                                  ? (selectedHour == 12 ? 0 : selectedHour)
                                  : (selectedHour == 12
                                      ? 12
                                      : selectedHour + 12);
                            }
                          });
                          Navigator.pop(context);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF003B73),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          'Confirm',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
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
                SkilledWorkerRegistrationScreen.workingHours,
                isFreelancer: widget.userData['serviceInfo']?['workerType'] ==
                    'Freelancer',
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Service Working Hours',
                        style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1E1E1E),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Set your availability and working hours',
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Time Selection Section
                      Text(
                        'Working Hours',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Simple time range display with arrow
                      Container(
                        padding: const EdgeInsets.symmetric(
                            vertical: 16, horizontal: 20),
                        decoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[200]!)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            // From time
                            GestureDetector(
                              onTap: () => _showTimePickerDialog(context, true),
                              child: Text(
                                _formatTimeWithAmPm(_fromHour, _fromIsAm),
                                style: GoogleFonts.poppins(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF003B73),
                                ),
                              ),
                            ),
                            // Arrow
                            Icon(
                              Icons.arrow_forward,
                              color: Colors.grey[400],
                              size: 24,
                            ),
                            // To time
                            GestureDetector(
                              onTap: () =>
                                  _showTimePickerDialog(context, false),
                              child: Text(
                                _formatTimeWithAmPm(_toHour, _toIsAm),
                                style: GoogleFonts.poppins(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF003B73),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Set All Day button
                      Align(
                        alignment: Alignment.center,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: TextButton(
                            onPressed: () {
                              setState(() {
                                _fromHour = 9;
                                _fromIsAm = true;
                                _toHour = 18;
                                _toIsAm = false;
                              });
                            },
                            style: TextButton.styleFrom(
                              foregroundColor: const Color(0xFF003B73),
                            ),
                            child: Text(
                              'Set All Day',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Working Days Section
                      const SizedBox(height: 32),
                      Text(
                        'Working Days',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Select the days you are available to work',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          color: Colors.grey[600],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 12,
                        children: _daysOfWeek.map((day) {
                          final isSelected = _selectedDays.contains(day);
                          return FilterChip(
                            selected: isSelected,
                            label: Text(day),
                            onSelected: (selected) {
                              setState(() {
                                if (selected) {
                                  _selectedDays.add(day);
                                } else {
                                  _selectedDays.remove(day);
                                }
                              });
                            },
                            backgroundColor: Colors.grey[100],
                            selectedColor: const Color(0xFF003B73),
                            checkmarkColor: Colors.white,
                            labelStyle: GoogleFonts.poppins(
                              color: isSelected ? Colors.white : Colors.black87,
                              fontSize: 14,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          );
                        }).toList(),
                      ),

                      // Order Preference Section
                      const SizedBox(height: 32),
                      Text(
                        'Order Preference',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildOrderPreferenceButton(
                        'From SerBisU', // Fix: Missing closing parenthesis
                        _fromFixIt,
                        () => setState(() {
                          _fromFixIt = !_fromFixIt;
                        }),
                      ),
                      const SizedBox(height: 24),
                      ElevatedButton(
                        onPressed: (_fromFixIt && _selectedDays.isNotEmpty)
                            ? () {
                                // Get data from previous screens
                                final userData = {
                                  ...widget.userData,
                                  'serviceInfo': {
                                    ...widget.userData['serviceInfo'] ?? {},
                                    'workingHours': {
                                      'from': _formatTimeWithAmPm(
                                          _fromHour, _fromIsAm),
                                      'to':
                                          _formatTimeWithAmPm(_toHour, _toIsAm),
                                    },
                                    'fromFixIt': _fromFixIt,
                                  },
                                  'availability': {
                                    ...widget.userData['availability'] ?? {},
                                    'workingDays': _selectedDays.toList(),
                                  },
                                  // Ensure verificationData is preserved
                                  'verificationData':
                                      widget.userData['verificationData'] ?? {},
                                };

                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        SkilledWorkerBioScreen(
                                      userData: userData,
                                    ),
                                  ),
                                );
                              }
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF003B73),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: 0,
                          minimumSize: const Size(double.infinity, 50),
                        ),
                        child: Text(
                          'Next',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderPreferenceButton(
      String text, bool isSelected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? const Color(0xFF003B73) : Colors.grey,
          ),
          color: isSelected ? const Color(0xFFE6F0F7) : Colors.white,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              text,
              style: GoogleFonts.poppins(
                fontSize: 16,
                color: isSelected ? const Color(0xFF003B73) : Colors.black87,
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check,
                color: Color(0xFF003B73),
              ),
          ],
        ),
      ),
    );
  }
}
