import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:shimmer/shimmer.dart';
import 'package:fluttertoast/fluttertoast.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  String _selectedFilter =
      'Upcoming'; // Changed default from 'All' to 'Upcoming'
  List<Map<String, dynamic>> _schedules = [];
  bool _isLoading = true;
  bool _showCalendarView = false;
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  Map<DateTime, List<Map<String, dynamic>>> _events = {};

  @override
  void initState() {
    super.initState();
    _loadSchedules();
  }

  Future<void> _loadSchedules() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;

      // Query bookings collection for bookings that belong to the current user
      final baseQuery = FirebaseFirestore.instance
          .collection('bookings')
          .where('homeownerId', isEqualTo: userId);

      // Apply filters based on selected filter
      Query filteredQuery;
      switch (_selectedFilter) {
        case 'Upcoming':
          filteredQuery = baseQuery.where('status',
              whereIn: ['Pending', 'Confirmed', 'Completion Requested']);
          break;
        case 'Completed':
          filteredQuery = baseQuery.where('status', isEqualTo: 'Completed');
          break;
        case 'Cancelled':
          filteredQuery =
              baseQuery.where('status', whereIn: ['Cancelled', 'Declined']);
          break;
        default:
          // Default to Upcoming if filter is not recognized
          filteredQuery = baseQuery.where('status',
              whereIn: ['Pending', 'Confirmed', 'Completion Requested']);
      }

      final snapshot = await filteredQuery.get();

      final schedules = snapshot.docs
          .map((doc) {
            final data = doc.data() as Map<String, dynamic>;

            // Get the hiddenSections array (if it exists)
            final hiddenSections = data['hiddenSections'] as List<dynamic>?;

            // Skip documents that are hidden in the current section
            if (hiddenSections != null &&
                hiddenSections.contains(_selectedFilter)) {
              return null;
            }

            // Also handle legacy documents that used the old isHiddenByHomeowner flag
            if (data['isHiddenByHomeowner'] == true) {
              return null;
            }

            return {
              'id': doc.id,
              'jobType': data['jobType'] ?? 'Service',
              'workerName': data['worker']?['name'] ?? 'Worker',
              'workerImage': data['worker']?['profileImage'] ?? '',
              'workerId': data['workerId'],
              'address': data['address'] ?? 'No address provided',
              'date': data['date'] ?? 'No date specified',
              'price': data['price'] ?? 'P0',
              'status': data['status'] ?? 'Pending',
              'notes': data['notes'] ?? '',
              'createdAt': data['createdAt'] as Timestamp?,
              'bookingDetails': data['bookingDetails'],
              'referenceNumber': data['referenceNumber'] ?? 'HM-00000000',
            };
          })
          .where(
              (item) => item != null) // Filter out null items (hidden bookings)
          .cast<Map<String, dynamic>>() // Cast to the correct type
          .toList();

      // Sort by date (most recent first)
      schedules.sort((a, b) {
        final aTime = a['createdAt'] as Timestamp?;
        final bTime = b['createdAt'] as Timestamp?;
        if (aTime == null || bTime == null) return 0;
        return bTime.compareTo(aTime);
      });

      // Process events for calendar
      final eventsMap = <DateTime, List<Map<String, dynamic>>>{};
      for (final schedule in schedules) {
        if ((schedule['status'] == 'Confirmed' ||
                schedule['status'] == 'Completion Requested') &&
            schedule['bookingDetails'] != null) {
          final bookingDetails =
              schedule['bookingDetails'] as Map<String, dynamic>?;
          if (bookingDetails != null && bookingDetails['date'] != null) {
            // Try to extract date from bookingDetails
            DateTime? eventDate;
            try {
              if (bookingDetails['date'] is Timestamp) {
                eventDate = (bookingDetails['date'] as Timestamp).toDate();
              } else if (schedule['date'] is String) {
                // Try to parse from string date format
                final dateStr = schedule['date'] as String;
                final parts = dateStr.split(',');
                if (parts.isNotEmpty) {
                  final datePart = parts[0].trim();
                  eventDate = DateFormat('MMMM d, y').parse(datePart);
                }
              }
            } catch (e) {
              // If parsing fails, skip this event
              continue;
            }

            if (eventDate != null) {
              // Normalize date to remove time component
              final normalizedDate =
                  DateTime(eventDate.year, eventDate.month, eventDate.day);

              if (eventsMap[normalizedDate] == null) {
                eventsMap[normalizedDate] = [];
              }
              eventsMap[normalizedDate]!.add(schedule);
            }
          }
        }
      }

      setState(() {
        _schedules = schedules;
        _events = eventsMap;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading schedules: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteSchedule(String scheduleId) async {
    try {
      // Get the booking status to determine which section to hide it from
      final bookingDoc = await FirebaseFirestore.instance
          .collection('bookings')
          .doc(scheduleId)
          .get();

      if (!bookingDoc.exists) {
        throw Exception('Booking not found');
      }

      // Update the document to hide from current section
      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(scheduleId)
          .update({
        'hiddenSections': FieldValue.arrayUnion([_selectedFilter]),
        'hiddenAt': FieldValue.serverTimestamp(),
      });

      Fluttertoast.showToast(
        msg: 'Removed from ${_selectedFilter.toLowerCase()} section',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.green,
        textColor: Colors.white,
      );

      // Refresh the schedules list
      _loadSchedules();
    } catch (e) {
      debugPrint('Error hiding booking: $e');
      Fluttertoast.showToast(
        msg: 'Failed to remove from view. Please try again.',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
  }

  void _showDeleteConfirmation(String scheduleId) {
    // Get current section name for the dialog message
    String sectionName = _selectedFilter.toLowerCase();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Icon(
              Icons.visibility_off_outlined,
              color: Colors.orange[700],
              size: 24,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                'Hide from $sectionName',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 18,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'This will remove the booking from the $sectionName section only, while preserving all ratings and reviews. You will still be able to see it in other sections if applicable. Continue?',
          style: GoogleFonts.poppins(
            fontSize: 14,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              foregroundColor: Colors.grey[600],
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _deleteSchedule(scheduleId);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange[700],
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Hide',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _getEventsForDay(DateTime day) {
    final normalizedDate = DateTime(day.year, day.month, day.day);
    return _events[normalizedDate] ?? [];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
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
        title: Text(
          'Bookings',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 22,
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            child: IconButton(
              icon: Icon(
                _showCalendarView ? Icons.view_list : Icons.calendar_month,
                color: const Color.fromARGB(255, 255, 255, 255),
                size: 26,
              ),
              tooltip: _showCalendarView
                  ? "Switch to List View"
                  : "Switch to Calendar View",
              onPressed: () {
                setState(() {
                  _showCalendarView = !_showCalendarView;
                });
              },
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter tabs with improved design
          Container(
            color: Colors.white,
            child: Column(
              children: [
                Container(
                  height: 1,
                  color: Colors.grey[200],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildTabButton(
                          'Upcoming', _selectedFilter == 'Upcoming'),
                      const SizedBox(width: 16),
                      _buildTabButton(
                          'Completed', _selectedFilter == 'Completed'),
                      const SizedBox(width: 16),
                      _buildTabButton(
                          'Cancelled', _selectedFilter == 'Cancelled'),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Divider
          Container(
            height: 4,
            color: Colors.grey[100],
          ),

          // Calendar or list view
          Expanded(
            child: _isLoading
                ? _buildLoadingIndicator()
                : _showCalendarView
                    ? _buildCalendarView()
                    : _schedules.isEmpty
                        ? _buildEmptyState()
                        : _buildScheduleList(),
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton(String title, bool isSelected) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedFilter = title;
          });
          _loadSchedules();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color:
                    isSelected ? const Color(0xFF003B73) : Colors.transparent,
                width: 3,
              ),
            ),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
              color: isSelected ? const Color(0xFF003B73) : Colors.grey[600],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ),
    );
  }

  Widget _buildCalendarView() {
    return Column(
      children: [
        // Calendar widget
        Container(
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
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
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.event_available,
                      size: 20,
                      color: const Color(0xFF003B73),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Confirmed Appointments',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF003B73),
                      ),
                    ),
                  ],
                ),
              ),
              TableCalendar(
                firstDay: DateTime.now().subtract(const Duration(days: 365)),
                lastDay: DateTime.now().add(const Duration(days: 365)),
                focusedDay: _focusedDay,
                calendarFormat: _calendarFormat,
                eventLoader: _getEventsForDay,
                selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
                onDaySelected: (selectedDay, focusedDay) {
                  setState(() {
                    _selectedDay = selectedDay;
                    _focusedDay = focusedDay;
                  });
                },
                onFormatChanged: (format) {
                  setState(() {
                    _calendarFormat = format;
                  });
                },
                onPageChanged: (focusedDay) {
                  _focusedDay = focusedDay;
                },
                calendarStyle: CalendarStyle(
                  outsideDaysVisible: false,
                  weekendTextStyle: GoogleFonts.poppins(color: Colors.red[300]),
                  holidayTextStyle: GoogleFonts.poppins(color: Colors.red[300]),
                  markerDecoration: const BoxDecoration(
                    color: Color(0xFF003B73),
                    shape: BoxShape.circle,
                  ),
                  markersMaxCount: 3,
                  markerSize: 6,
                  markerMargin: const EdgeInsets.symmetric(horizontal: 0.5),
                  selectedDecoration: const BoxDecoration(
                    color: Color(0xFF003B73),
                    shape: BoxShape.circle,
                  ),
                  todayDecoration: BoxDecoration(
                    color: const Color(0xFF003B73).withValues(alpha: 0.5),
                    shape: BoxShape.circle,
                  ),
                  defaultTextStyle: GoogleFonts.poppins(),
                  selectedTextStyle: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                  todayTextStyle: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                headerStyle: HeaderStyle(
                  formatButtonVisible: true,
                  titleCentered: true,
                  formatButtonDecoration: BoxDecoration(
                    color: const Color(0xFF003B73).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  formatButtonTextStyle: GoogleFonts.poppins(
                    color: const Color(0xFF003B73),
                    fontWeight: FontWeight.w500,
                  ),
                  titleTextStyle: GoogleFonts.poppins(
                    color: const Color(0xFF003B73),
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                  leftChevronIcon: Icon(
                    Icons.chevron_left,
                    color: const Color(0xFF003B73),
                  ),
                  rightChevronIcon: Icon(
                    Icons.chevron_right,
                    color: const Color(0xFF003B73),
                  ),
                ),
                daysOfWeekStyle: DaysOfWeekStyle(
                  weekdayStyle: GoogleFonts.poppins(
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                  ),
                  weekendStyle: GoogleFonts.poppins(
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                    color: Colors.red[300],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Selected day header
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          decoration: BoxDecoration(
            color: const Color(0xFF003B73),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                Icons.today,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'Appointments for ${DateFormat('MMMM d, y').format(_selectedDay)}',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),

        // Events for selected day
        Expanded(
          child: _buildSelectedDayEvents(),
        ),
      ],
    );
  }

  Widget _buildSelectedDayEvents() {
    final events = _getEventsForDay(_selectedDay);

    if (events.isEmpty) {
      return SingleChildScrollView(
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            margin: const EdgeInsets.all(16),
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
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.event_busy,
                  size: 40,
                  color: Colors.grey[400],
                ),
                const SizedBox(height: 12),
                Text(
                  'No Appointments',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF003B73),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'There are no appointments scheduled for this day',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: events.length,
      itemBuilder: (context, index) {
        return _buildBookingCard(events[index]);
      },
    );
  }

  Widget _buildLoadingIndicator() {
    return _showCalendarView ? _buildCalendarSkeleton() : _buildListSkeleton();
  }

  Widget _buildCalendarSkeleton() {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Calendar header skeleton
          Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Container(
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Calendar grid skeleton
          Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Container(
              height: 220,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Events for selected day skeleton
          Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 180,
                  height: 20,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 12),
                for (int i = 0; i < 2; i++) ...[
                  Container(
                    height: 70,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListSkeleton() {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Shimmer.fromColors(
        baseColor: Colors.grey[300]!,
        highlightColor: Colors.grey[100]!,
        child: ListView.builder(
          itemCount: 6,
          itemBuilder: (context, index) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 16.0),
              child: Container(
                height: 160,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    // Custom messages based on the current filter
    String title = 'No Bookings Yet';
    String description =
        'Your service bookings will appear here once Skilled Workers accept your booking requests';
    String tipMessage =
        'Book a service to get started with your home maintenance needs';
    IconData emptyIcon = Icons.bookmark_border_rounded;
    bool useCustomImage = false;
    String imagePath = '';

    // Customize the message based on the selected filter
    if (_selectedFilter == 'Cancelled') {
      title = 'No Cancelled Bookings';
      description = 'You don\'t have any cancelled bookings';
      tipMessage = 'All your cancelled or declined bookings will appear here';
      useCustomImage = true;
      imagePath = 'assets/cancel.png';
    } else if (_selectedFilter == 'Completed') {
      title = 'No Completed Bookings';
      description = 'You don\'t have any completed bookings yet';
      tipMessage = 'Your completed service bookings will appear here';
      emptyIcon = Icons.task_alt;
    } else if (_selectedFilter == 'Upcoming') {
      title = 'No Upcoming Bookings';
      description = 'You don\'t have any upcoming bookings scheduled';
      tipMessage = 'Book a service to schedule your next home maintenance';
      emptyIcon = Icons.event_available;
    }

    return Center(
      child: Container(
        padding: const EdgeInsets.all(24),
        margin: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 15,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            useCustomImage
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      imagePath,
                      width: 150,
                      height: 150,
                      fit: BoxFit.cover,
                    ),
                  )
                : Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: const Color(0xFF003B73).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      emptyIcon,
                      size: 48,
                      color: Color(0xFF003B73),
                    ),
                  ),
            const SizedBox(height: 24),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF003B73),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              description,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[600],
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 16,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFF5F9FC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF003B73).withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.tips_and_updates,
                    size: 24,
                    color: const Color(0xFF003B73),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      tipMessage,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: const Color(0xFF003B73),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScheduleList() {
    return RefreshIndicator(
      onRefresh: _loadSchedules,
      color: const Color(0xFF003B73),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _schedules.length,
        itemBuilder: (context, index) {
          final schedule = _schedules[index];
          return _buildBookingCard(schedule);
        },
      ),
    );
  }

  Widget _buildBookingCard(Map<String, dynamic> schedule) {
    Color statusColor;

    // Determine status color and icon
    switch (schedule['status']) {
      case 'Confirmed':
        statusColor = Colors.green;
        break;
      case 'Pending':
        statusColor = Colors.orange;
        break;
      case 'Completion Requested':
        statusColor = Colors.amber;
        break;
      case 'Completed':
        statusColor = Colors.blue;
        break;
      case 'Cancelled':
      case 'Declined':
        statusColor = Colors.red;
        break;
      default:
        statusColor = Colors.grey;
    }

    // Get a shorter version of the job type if needed
    String jobType = schedule['jobType'];
    if (jobType.length > 20) {
      jobType = '${jobType.substring(0, 18)}...';
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () {
            // Show appointment details modal when tapped
            _showAppointmentDetails(schedule);
          },
          onLongPress: () => _showDeleteConfirmation(schedule['id']),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top row with worker image, name, job type, and price
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Worker avatar in colored circle
                    Container(
                      width: 60,
                      height: 60,
                      decoration: BoxDecoration(
                        color: _getAvatarColor(schedule['jobType']),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: schedule['workerImage'] != null &&
                              schedule['workerImage'].toString().isNotEmpty
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.network(
                                schedule['workerImage'],
                                fit: BoxFit.cover,
                                width: 60,
                                height: 60,
                                errorBuilder: (context, error, stackTrace) {
                                  return Center(
                                    child: Text(
                                      schedule['workerName'].isNotEmpty
                                          ? schedule['workerName'][0]
                                              .toUpperCase()
                                          : '?',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 24,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            )
                          : Center(
                              child: Text(
                                schedule['workerName'].isNotEmpty
                                    ? schedule['workerName'][0].toUpperCase()
                                    : '?',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 24,
                                ),
                              ),
                            ),
                    ),
                    const SizedBox(width: 12),

                    // Worker name and job type
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            schedule['workerName'],
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            jobType,
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: Colors.grey[600],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),

                    // Status pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFF003B73).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _getTimeAgo(schedule),
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFF003B73),
                        ),
                      ),
                    ),
                  ],
                ),

                // Status indicator
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      schedule['status'],
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: statusColor,
                      ),
                    ),
                  ),
                ),

                // Expand/collapse icon at bottom
                Align(
                  alignment: Alignment.center,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Icon(
                      Icons.keyboard_arrow_down,
                      color: Colors.grey[400],
                      size: 24,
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

  // Helper function to get avatar background color based on job type
  Color _getAvatarColor(String jobType) {
    // Generate a consistent color based on the job type string
    final int hash = jobType.hashCode;

    // List of pastel colors for avatars
    final List<Color> colors = [
      const Color(0xFFFFA69E), // Pastel red
      const Color(0xFFB8D8D8), // Pastel teal
      const Color(0xFFFFE6A7), // Pastel yellow
      const Color(0xFFCBB3BF), // Pastel purple
      const Color(0xFFAFD5AA), // Pastel green
      const Color(0xFFFFC5BF), // Pastel pink
      const Color(0xFFBBDEFB), // Pastel blue
    ];

    return colors[hash.abs() % colors.length];
  }

  // Get a user-friendly display text for the status

  // Function to handle marking a job as complete by homeowner
  Future<void> _markJobAsComplete(String jobId, String workerId) async {
    try {
      // Set job status to "Completion Requested"
      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(jobId)
          .update({
        'status': 'Completion Requested',
        'updatedAt': FieldValue.serverTimestamp(),
        'completionRequestedAt': FieldValue.serverTimestamp(),
      });

      // Create notification for the Skilled Worker
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        final userDoc = await FirebaseFirestore.instance
            .collection('homeowners')
            .doc(currentUser.uid)
            .get();

        if (userDoc.exists) {
          final userData = userDoc.data() as Map<String, dynamic>;
          final firstName = userData['firstName'] ?? '';
          final lastName = userData['lastName'] ?? '';
          final homeownerName = '$firstName $lastName'.trim();

          // Get booking details
          final bookingDoc = await FirebaseFirestore.instance
              .collection('bookings')
              .doc(jobId)
              .get();

          if (bookingDoc.exists) {
            final bookingData = bookingDoc.data() as Map<String, dynamic>;
            final jobType = bookingData['jobType'] ?? 'service';

            // Only send completion verification notification (no redundant notifications)
            await FirebaseFirestore.instance.collection('notifications').add({
              'userId': workerId,
              'title': 'Completion Verification',
              'message':
                  '$homeownerName has marked their $jobType booking as complete. Please verify to complete the job.',
              'type': 'completion_verification',
              'timestamp': FieldValue.serverTimestamp(),
              'isRead': false,
              'actionData': {
                'bookingId': jobId,
                'homeownerId': currentUser.uid,
                'requiresVerification': true,
              },
            });

            Fluttertoast.showToast(
              msg: 'The Skilled Worker has been notified to verify completion',
              toastLength: Toast.LENGTH_SHORT,
              gravity: ToastGravity.BOTTOM,
              backgroundColor: Colors.green,
              textColor: Colors.white,
            );

            // Refresh the schedules list
            _loadSchedules();
          }
        }
      }
    } catch (e) {
      debugPrint('Error marking job as complete: $e');
      Fluttertoast.showToast(
        msg: 'Failed to mark as complete. Please try again.',
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.BOTTOM,
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
  }

  // Show complete confirmation dialog
  void _showCompleteConfirmation(String jobId, String workerId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Icon(
              Icons.check_circle_outline,
              color: Colors.green,
              size: 24,
            ),
            const SizedBox(width: 10),
            Text(
              'Mark as Complete',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure this service has been completed? This will notify the Skilled Worker to verify completion before the job is finalized.',
          style: GoogleFonts.poppins(
            fontSize: 14,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(
              foregroundColor: Colors.grey[600],
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _markJobAsComplete(jobId, workerId);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Confirm',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Show appointment details modal
  void _showAppointmentDetails(Map<String, dynamic> schedule) {
    // Determine status color
    Color statusColor;
    switch (schedule['status']) {
      case 'Confirmed':
        statusColor = Colors.green;
        break;
      case 'Pending':
        statusColor = Colors.orange;
        break;
      case 'Completion Requested':
        statusColor = Colors.amber;
        break;
      case 'Completed':
        statusColor = Colors.blue;
        break;
      case 'Cancelled':
      case 'Declined':
        statusColor = Colors.red;
        break;
      default:
        statusColor = Colors.grey;
    }

    // Get avatar color for worker
    final avatarColor = _getAvatarColor(schedule['jobType']);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        child: Column(
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
            ),

            // Header with worker info
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: Row(
                children: [
                  // Worker avatar
                  Container(
                    width: 70,
                    height: 70,
                    decoration: BoxDecoration(
                      color: avatarColor,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: schedule['workerImage'] != null &&
                            schedule['workerImage'].toString().isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.network(
                              schedule['workerImage'],
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Center(
                                  child: Text(
                                    schedule['workerName'].isNotEmpty
                                        ? schedule['workerName'][0]
                                            .toUpperCase()
                                        : '?',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 28,
                                    ),
                                  ),
                                );
                              },
                            ),
                          )
                        : Center(
                            child: Text(
                              schedule['workerName'].isNotEmpty
                                  ? schedule['workerName'][0].toUpperCase()
                                  : '?',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 28,
                              ),
                            ),
                          ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          schedule['workerName'],
                          style: GoogleFonts.poppins(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          schedule['jobType'],
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            schedule['status'],
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            Divider(height: 1, thickness: 1, color: Colors.grey[200]),

            // Booking details
            Expanded(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Section title
                    Text(
                      'Booking Details',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF003B73),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Details cards
                    _buildDetailCard(
                      title: 'Address',
                      content: schedule['address'],
                      icon: Icons.location_on_outlined,
                      iconColor: const Color(0xFF003B73),
                    ),

                    _buildDetailCard(
                      title: 'Date & Time',
                      content: schedule['date'],
                      icon: Icons.event_outlined,
                      iconColor: const Color(0xFF003B73),
                    ),

                    _buildDetailCard(
                      title: 'Price',
                      content: schedule['price'],
                      icon: Icons.attach_money,
                      iconColor: const Color(0xFF003B73),
                    ),

                    _buildDetailCard(
                      title: 'Reference Number',
                      content: schedule['referenceNumber'],
                      icon: Icons.confirmation_number_outlined,
                      iconColor: const Color(0xFF003B73),
                    ),

                    if (schedule['notes'] != null &&
                        schedule['notes'].toString().isNotEmpty)
                      _buildDetailCard(
                        title: 'Notes',
                        content: schedule['notes'].toString(),
                        icon: Icons.note_alt_outlined,
                        iconColor: const Color(0xFF003B73),
                      ),

                    const SizedBox(height: 24),

                    // Action buttons based on status
                    if (schedule['status'] == 'Confirmed') ...[
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () => {
                            Navigator.of(context).pop(),
                            _showCompleteConfirmation(
                                schedule['id'], schedule['workerId'])
                          },
                          icon: const Icon(Icons.check_circle_outline),
                          label: Text(
                            'Mark as Complete',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF003B73),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          'Close',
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
          ],
        ),
      ),
    );
  }

  // Helper method to build detail cards
  Widget _buildDetailCard({
    required String title,
    required String content,
    required IconData icon,
    required Color iconColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icon,
              size: 20,
              color: iconColor,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  content,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Helper methods for status colors and icons

  // Helper method to get time ago text
  String _getTimeAgo(Map<String, dynamic> schedule) {
    try {
      // Try to get the createdAt timestamp
      final createdAt = schedule['createdAt'] as Timestamp?;

      if (createdAt == null) {
        return 'New';
      }

      final now = DateTime.now();
      final createdDate = createdAt.toDate();
      final difference = now.difference(createdDate);

      if (difference.inDays > 0) {
        return '${difference.inDays}d';
      } else if (difference.inHours > 0) {
        return '${difference.inHours}h';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes}m';
      } else {
        return 'Now';
      }
    } catch (e) {
      return 'New';
    }
  }
}
