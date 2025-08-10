import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:awesome_snackbar_content/awesome_snackbar_content.dart';

class WorkingHoursScreen extends StatefulWidget {
  const WorkingHoursScreen({super.key});

  @override
  State<WorkingHoursScreen> createState() => _WorkingHoursScreenState();
}

class _WorkingHoursScreenState extends State<WorkingHoursScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _isLoading = true;
  bool _isSaving = false;
  Map<String, dynamic> _userData = {};
  
  TimeOfDay? _fromTime;
  TimeOfDay? _toTime;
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
  Set<String> _selectedDays = {
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday'
  };

  @override
  void initState() {
    super.initState();
    _loadUserData();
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
            _userData = data;
            
            // Load working hours
            if (data['serviceInfo'] != null && 
                data['serviceInfo']['workingHours'] != null) {
              final workingHours = data['serviceInfo']['workingHours'];
              
              // Parse time strings to TimeOfDay
              if (workingHours['from'] != null) {
                _fromTime = _parseTimeString(workingHours['from']);
              }
              
              if (workingHours['to'] != null) {
                _toTime = _parseTimeString(workingHours['to']);
              }
            }
            
            // Load from FixIt preference
            if (data['serviceInfo'] != null && 
                data['serviceInfo']['fromFixIt'] != null) {
              _fromFixIt = data['serviceInfo']['fromFixIt'];
            }
            
            // Load selected days if available
            if (data['availability'] != null && 
                data['availability']['workingDays'] != null) {
              _selectedDays = Set<String>.from(data['availability']['workingDays']);
            }
            
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Error',
              message: 'Failed to load working hours. Please try again.',
              contentType: ContentType.failure,
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
  
  // Helper to parse time string like "5:10 PM" to TimeOfDay
  TimeOfDay? _parseTimeString(String timeStr) {
    try {
      final parts = timeStr.split(' ');
      if (parts.length != 2) return null;
      
      final timeParts = parts[0].split(':');
      if (timeParts.length != 2) return null;
      
      int hour = int.parse(timeParts[0]);
      final int minute = int.parse(timeParts[1]);
      final String period = parts[1].toUpperCase();
      
      // Convert to 24-hour format
      if (period == 'PM' && hour < 12) {
        hour += 12;
      } else if (period == 'AM' && hour == 12) {
        hour = 0;
      }
      
      return TimeOfDay(hour: hour, minute: minute);
    } catch (e) {
      debugPrint('Error parsing time: $e');
      return null;
    }
  }

  void _selectTime(BuildContext context, bool isFromTime) async {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext context) {
        // Local variables for time selection
        TimeOfDay initialTime = isFromTime 
          ? _fromTime ?? const TimeOfDay(hour: 9, minute: 0) 
          : _toTime ?? const TimeOfDay(hour: 17, minute: 0);
        
        int selectedHour = initialTime.hourOfPeriod == 0 ? 12 : initialTime.hourOfPeriod;
        int selectedMinute = initialTime.minute;
        bool selectedIsAm = initialTime.period == DayPeriod.am;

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
                            initialItem: selectedHour - 1,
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
                        ':',
                        style: GoogleFonts.poppins(
                          fontSize: 22,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 10),
                      // Minute picker
                      SizedBox(
                        width: 70,
                        height: 120,
                        child: CupertinoPicker(
                          itemExtent: 40,
                          onSelectedItemChanged: (index) {
                            setModalState(() {
                              selectedMinute = index * 5; // 0, 5, 10, ..., 55
                            });
                          },
                          scrollController: FixedExtentScrollController(
                            initialItem: selectedMinute ~/ 5,
                          ),
                          children: List<Widget>.generate(12, (index) {
                            return Center(
                              child: Text(
                                (index * 5).toString().padLeft(2, '0'),
                                style: GoogleFonts.poppins(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          }),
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
                          // Convert to 24-hour format
                          int hour = selectedIsAm 
                              ? (selectedHour == 12 ? 0 : selectedHour)
                              : (selectedHour == 12 ? 12 : selectedHour + 12);
                          
                          final TimeOfDay time = TimeOfDay(hour: hour, minute: selectedMinute);
                          
                          setState(() {
                            if (isFromTime) {
                              _fromTime = time;
                            } else {
                              _toTime = time;
                            }
                          });
                          Navigator.pop(context);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF003B73),
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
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

  // Format time to include AM/PM
  String _formatTimeWithAmPm(TimeOfDay time) {
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.period == DayPeriod.am ? 'AM' : 'PM';
    return '$hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Working Hours',
          style: GoogleFonts.poppins(
            color: const Color(0xFF003B73),
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: _isLoading
          ? // Loading skeleton
            SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    height: 18,
                    color: Colors.grey[200],
                  ),
                  
                  // Other skeleton parts...
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 16),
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
                    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey[200]!)
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // From time
                        GestureDetector(
                          onTap: () => _selectTime(context, true),
                          child: Text(
                            _fromTime != null 
                                ? _formatTimeWithAmPm(_fromTime!) 
                                : 'Select time',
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
                          onTap: () => _selectTime(context, false),
                          child: Text(
                            _toTime != null 
                                ? _formatTimeWithAmPm(_toTime!) 
                                : 'Select time',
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
                            _fromTime = const TimeOfDay(hour: 9, minute: 0);
                            _toTime = const TimeOfDay(hour: 18, minute: 0);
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
                  InkWell(
                    onTap: () {
                      setState(() {
                        _fromFixIt = !_fromFixIt;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _fromFixIt ? const Color(0xFF003B73) : Colors.grey,
                        ),
                        color: _fromFixIt ? const Color(0xFFE6F0F7) : Colors.white,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'From FixUp',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              color: _fromFixIt ? const Color(0xFF003B73) : Colors.black87,
                            ),
                          ),
                          if (_fromFixIt)
                            const Icon(
                              Icons.check,
                              color: Color(0xFF003B73),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: (_fromTime != null && _toTime != null && _selectedDays.isNotEmpty)
                        ? _saveChanges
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
                    child: _isSaving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : Text(
                            'Save Changes',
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
    );
  }

  Future<void> _saveChanges() async {
    if (_fromTime == null || _toTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Warning',
            message: 'Please select working hours.',
            contentType: ContentType.warning,
          ),
        ),
      );
      return;
    }

    if (_selectedDays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          elevation: 0,
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.transparent,
          content: AwesomeSnackbarContent(
            title: 'Warning',
            message: 'Please select at least one working day.',
            contentType: ContentType.warning,
          ),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final user = _auth.currentUser;
      if (user == null) throw Exception('User not logged in');

      await _firestore.collection('service_providers').doc(user.uid).update({
        'serviceInfo': {
          ..._userData['serviceInfo'] ?? {},
          'workingHours': {
            'from': _formatTimeWithAmPm(_fromTime!),
            'to': _formatTimeWithAmPm(_toTime!),
          },
          'fromFixIt': _fromFixIt,
        },
        'availability': {
          ..._userData['availability'] ?? {},
          'workingDays': _selectedDays.toList(),
        },
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Success',
              message: 'Your working hours have been updated.',
              contentType: ContentType.success,
            ),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      debugPrint('Error saving changes: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            backgroundColor: Colors.transparent,
            content: AwesomeSnackbarContent(
              title: 'Error',
              message: 'Failed to update working hours. Please try again.',
              contentType: ContentType.failure,
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }
} 