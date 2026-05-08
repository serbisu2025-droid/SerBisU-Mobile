import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shimmer/shimmer.dart';
import 'package:unicons/unicons.dart';
import 'package:intl/intl.dart';
import 'package:lottie/lottie.dart';

class SWJobsScreen extends StatefulWidget {
  const SWJobsScreen({super.key});

  @override
  State<SWJobsScreen> createState() => _SWJobsScreenState();
}

class _SWJobsScreenState extends State<SWJobsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = true;
  bool _isVerified = true;
  List<Map<String, dynamic>> _upcomingJobs = [];
  List<Map<String, dynamic>> _completedJobs = [];
  List<Map<String, dynamic>> _cancelledJobs = [];
  final formatter =
      NumberFormat.currency(locale: 'en_PH', symbol: 'P', decimalDigits: 2);
  final Map<String, Map<String, dynamic>> _serviceIcons = {};

  // Date filter state
  DateTime? _filterStartDate;
  DateTime? _filterEndDate;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      // Force a rebuild when tab changes
      if (!_tabController.indexIsChanging) {
        setState(() {});
      }
    });
    _loadServiceIcons();
    _loadJobs();
    _checkVerificationStatus();
  }

  Future<void> _loadServiceIcons() async {
    try {
      final servicesSnapshot =
          await FirebaseFirestore.instance.collection('services').get();

      for (var doc in servicesSnapshot.docs) {
        final data = doc.data();
        _serviceIcons[doc.id] = {
          'icon': data['icon'],
          'iconBgColor': data['iconBgColor'],
        };
      }
    } catch (e) {
      debugPrint('Error loading service icons: $e');
    }
  }

  void _checkVerificationStatus() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    FirebaseFirestore.instance
        .collection('skilled_workers')
        .doc(currentUser.uid)
        .snapshots()
        .listen((workerSnap) {
      final status =
          (workerSnap.data()?['status'] ?? '').toString().toLowerCase();
      if (mounted) {
        setState(() {
          _isVerified = status == 'verified';
        });
      }
    });
  }

  Future<void> _loadJobs() async {
    // Prevent setState calls if the widget is disposed
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        return;
      }

      // Get all jobs for the current worker
      final jobsSnapshot = await FirebaseFirestore.instance
          .collection('bookings')
          .where('workerId', isEqualTo: currentUser.uid)
          .orderBy('createdAt', descending: true)
          .get();

      final jobs = jobsSnapshot.docs.map((doc) {
        final data = doc.data();
        // Format price properly
        String priceStr =
            data['price']?.toString().replaceAll('₱', '').replaceAll('P', '') ??
                '0.00';
        double price = double.tryParse(priceStr) ?? 0.0;

        return {
          'id': doc.id,
          'customerName': data['customerName'] ?? 'Customer',
          'customerId': data['customerId'],
          'customerImage': data['customerImage'],
          'jobType': data['jobType'] ?? 'Service',
          'address': data['address'] ?? 'No address provided',
          'date': data['date'] ?? 'No date specified',
          'price': price,
          'status': data['status'] ?? 'Pending',
          'rating': data['rating'],
          'reason': data['reason'],
          'notes': data['notes'],
          'mapSnapshotUrl': data['mapSnapshotUrl'], // Include map snapshot URL
          'createdAt': data['createdAt'] as Timestamp?,
          'updatedAt': data['updatedAt'] as Timestamp?,
          'referenceNumber': data['referenceNumber'] ?? 'HM-00000000',
        };
      }).toList();

      // Check mounted again after async operation
      if (!mounted) return;

      setState(() {
        // Upcoming jobs include both Confirmed and Completion Requested statuses
        _upcomingJobs = _sortAndFilterJobs(jobs
            .where((job) =>
                job['status'] == 'Confirmed' ||
                job['status'] == 'Completion Requested')
            .toList());

        _completedJobs = _sortAndFilterJobs(
            jobs.where((job) => job['status'] == 'Completed').toList());

        _cancelledJobs = _sortAndFilterJobs(
            jobs.where((job) => job['status'] == 'Cancelled').toList());

        _isLoading = false;
      });
    } catch (e) {
      // Check mounted before setting state
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });
    }
  }

  // Sort jobs chronologically (newest first) and apply date filter
  List<Map<String, dynamic>> _sortAndFilterJobs(
      List<Map<String, dynamic>> jobs) {
    // First, filter by date if a filter is active
    List<Map<String, dynamic>> filteredJobs = jobs;

    if (_filterStartDate != null && _filterEndDate != null) {
      filteredJobs = jobs.where((job) {
        final jobDate = _parseJobDate(job['date']);
        if (jobDate == null) return false;

        // Normalize dates to compare only date parts (ignore time)
        final normalizedJobDate =
            DateTime(jobDate.year, jobDate.month, jobDate.day);
        final normalizedStartDate = DateTime(_filterStartDate!.year,
            _filterStartDate!.month, _filterStartDate!.day);
        final normalizedEndDate = DateTime(
            _filterEndDate!.year, _filterEndDate!.month, _filterEndDate!.day);

        return (normalizedJobDate.isAtSameMomentAs(normalizedStartDate) ||
                normalizedJobDate.isAfter(normalizedStartDate)) &&
            (normalizedJobDate.isAtSameMomentAs(normalizedEndDate) ||
                normalizedJobDate.isBefore(normalizedEndDate));
      }).toList();
    }

    // Then sort chronologically (newest first)
    filteredJobs.sort((a, b) {
      final dateA = _parseJobDate(a['date']);
      final dateB = _parseJobDate(b['date']);

      // Handle null dates - put them at the end
      if (dateA == null && dateB == null) return 0;
      if (dateA == null) return 1;
      if (dateB == null) return -1;

      // Sort descending (newest first)
      return dateB.compareTo(dateA);
    });

    return filteredJobs;
  }

  // Parse job date string to DateTime
  DateTime? _parseJobDate(String dateString) {
    try {
      // Try different date formats
      final formats = [
        'MMMM d, y', // December 25, 2024
        'yyyy-MM-dd', // 2024-12-25
        'MM/dd/yyyy', // 12/25/2024
        'd/M/yyyy', // 25/12/2024
      ];

      for (final format in formats) {
        try {
          return DateFormat(format).parse(dateString);
        } catch (e) {
          continue;
        }
      }

      return null;
    } catch (e) {
      return null;
    }
  }

  // Show date range picker dialog
  Future<void> _showDateFilterDialog() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: _filterStartDate != null && _filterEndDate != null
          ? DateTimeRange(start: _filterStartDate!, end: _filterEndDate!)
          : null,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFF003B73),
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _filterStartDate = picked.start;
        _filterEndDate = picked.end;
      });
      _loadJobs();
    }
  }

  // Clear date filter
  void _clearDateFilter() {
    setState(() {
      _filterStartDate = null;
      _filterEndDate = null;
    });
    _loadJobs();
  }

  // Utility function to get customer ID from booking data
  String? _getCustomerId(Map<String, dynamic> data) {
    // Try all possible field names for the customer ID
    return data['customerId'] ??
        data['homeownerId'] ??
        data['userId'] ??
        data['customerUid'] ??
        data['customerID'];
  }

  Future<void> _deleteJob(String jobId) async {
    // Store context in a local variable before async operation
    final currentContext = context;

    try {
      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(jobId)
          .delete();

      // Check if this was an active job and set worker status to Available if so
      // We'll need to fetch the job status before deleting it if we want to be precise,
      // but usually delete is for cancelled/completed jobs.
      // For safety, we can just check if the worker has any other active jobs.
      // But since we are deleting it now, we can just check if it was 'Confirmed'.
      // Actually, it's safer to just let the cancellation logic handle it if they use a cancel button.
      // If they just delete from history, it shouldn't affect current status.

      // Show success feedback
      if (mounted && currentContext.mounted) {
        ScaffoldMessenger.of(currentContext).showSnackBar(
          SnackBar(
            content: Text(
              'Job deleted successfully',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            margin: const EdgeInsets.all(10),
          ),
        );
      }

      // Refresh the jobs list
      _loadJobs();
    } catch (e) {
      if (mounted && currentContext.mounted) {
        ScaffoldMessenger.of(currentContext).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to delete job. Please try again.',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            margin: const EdgeInsets.all(10),
          ),
        );
      }
    }
  }

  void _showDeleteConfirmation(String jobId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Icon(
              UniconsLine.trash_alt,
              color: Colors.red,
              size: 24,
            ),
            const SizedBox(width: 10),
            Text(
              'Delete Job',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to delete this job? This action cannot be undone and the job will be permanently removed from your records.',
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
              _deleteJob(jobId);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Delete',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(String dateString) {
    try {
      // Try to parse and format the date for better readability
      if (dateString.contains(',')) {
        return dateString; // Already formatted
      }

      // Try to parse with different formats
      DateTime? date;

      try {
        date = DateFormat('MMMM d, y').parse(dateString);
      } catch (e) {
        try {
          date = DateFormat('yyyy-MM-dd').parse(dateString);
        } catch (e) {
          return dateString; // Return original if parsing fails
        }
      }

      return DateFormat('MMMM d, y').format(date);
    } catch (e) {
      return dateString;
    }
  }

  // Verify completion requested by homeowner
  Future<void> _verifyCompletion(String jobId) async {
    // Store context in a local variable before async operation
    final currentContext = context;

    try {
      // Update job status to "Completed"
      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(jobId)
          .update({
        'status': 'Completed',
        'completedAt': FieldValue.serverTimestamp(),
      });

      // Update worker status to Available
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(currentUser.uid)
            .update({
          'workStatus': 'Available',
        });
      }

      // Get booking details to create notification for homeowner
      final booking = await FirebaseFirestore.instance
          .collection('bookings')
          .doc(jobId)
          .get();

      if (booking.exists) {
        final data = booking.data() as Map<String, dynamic>;
        final customerId = _getCustomerId(data);
        final jobType = data['jobType'] ?? 'service';

        if (customerId != null) {
          // Get Skilled Worker information
          final currentUser = FirebaseAuth.instance.currentUser;
          if (currentUser != null) {
            final workerDoc = await FirebaseFirestore.instance
                .collection('skilled_workers')
                .doc(currentUser.uid)
                .get();

            if (workerDoc.exists) {
              final workerData = workerDoc.data() as Map<String, dynamic>;
              final personalInfo =
                  workerData['personalInfo'] as Map<String, dynamic>?;
              final workerName = personalInfo?['fullName'] ?? 'Skilled Worker';

              // Create rating request notification for homeowner
              await FirebaseFirestore.instance.collection('notifications').add({
                'userId': customerId,
                'title': 'Service Completed',
                'message':
                    'Your $jobType service with $workerName has been completed. Please rate your experience.',
                'type': 'rating_request',
                'timestamp': FieldValue.serverTimestamp(),
                'isRead': false,
                'actionData': {
                  'bookingId': jobId,
                  'workerId': currentUser.uid,
                  'requiresRating': true,
                },
              });
            }
          }
        }
      }

      // Show success message
      if (mounted && currentContext.mounted) {
        ScaffoldMessenger.of(currentContext).showSnackBar(
          SnackBar(
            content: Text(
              'Job marked as completed. Homeowner has been asked to provide a rating.',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            margin: const EdgeInsets.all(10),
          ),
        );
      }

      // Refresh jobs list
      _loadJobs();
    } catch (e) {
      debugPrint('Error verifying completion: $e');
      if (mounted && currentContext.mounted) {
        ScaffoldMessenger.of(currentContext).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to verify completion. Please try again.',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            margin: const EdgeInsets.all(10),
          ),
        );
      }
    }
  }

  void _showVerifyCompletionDialog(String jobId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: Row(
          children: [
            Icon(
              UniconsLine.check_circle,
              color: Colors.green,
              size: 24,
            ),
            const SizedBox(width: 10),
            Text(
              'Verify Completion',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Text(
          'The homeowner has marked this job as complete. By verifying, you confirm that the service has been successfully completed. This will finalize the job and request a rating from the homeowner.',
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
              _verifyCompletion(jobId);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Verify',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Get service icon data from Firestore
  Map<String, dynamic> _getServiceIconData(String jobType) {
    // Try exact match first
    for (var entry in _serviceIcons.entries) {
      if (entry.key.toLowerCase() == jobType.toLowerCase()) {
        return entry.value;
      }
    }

    // Try partial match
    for (var entry in _serviceIcons.entries) {
      if (entry.key.toLowerCase().contains(jobType.toLowerCase()) ||
          jobType.toLowerCase().contains(entry.key.toLowerCase())) {
        return entry.value;
      }
    }

    // Default fallback
    return {
      'icon': null,
      'iconBgColor': '#003B73',
    };
  }

  // Parse hex color string to Color
  Color _parseColor(String colorString) {
    try {
      String hexColor = colorString.replaceAll('#', '');
      if (hexColor.length == 6) {
        hexColor = 'FF$hexColor'; // Add alpha if not present
      }
      return Color(int.parse(hexColor, radix: 16));
    } catch (e) {
      return const Color(0xFF003B73); // Default color
    }
  }

  // Build service icon widget
  Widget _buildServiceIcon(String jobType,
      {double size = 48, double iconSize = 24}) {
    final iconData = _getServiceIconData(jobType);
    final iconUrl = iconData['icon'] as String?;
    final bgColor =
        _parseColor(iconData['iconBgColor'] as String? ?? '#003B73');

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bgColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(
        child: iconUrl != null && iconUrl.isNotEmpty
            ? ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  iconUrl,
                  width: iconSize,
                  height: iconSize,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return Icon(
                      UniconsLine.books,
                      color: bgColor,
                      size: iconSize,
                    );
                  },
                ),
              )
            : Icon(
                UniconsLine.books,
                color: bgColor,
                size: iconSize,
              ),
      ),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: const Color(0xFF003B73),
        elevation: 0,
        title: Text(
          'My Jobs',
          style: GoogleFonts.poppins(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        actions: [
          // Filter button with indicator
          Stack(
            children: [
              IconButton(
                onPressed: _showDateFilterDialog,
                icon: const Icon(
                  UniconsLine.calendar_alt,
                  color: Colors.white,
                ),
                tooltip: 'Filter by Date',
              ),
              if (_filterStartDate != null && _filterEndDate != null)
                Positioned(
                  right: 8,
                  top: 8,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.amber,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1),
                    ),
                  ),
                ),
            ],
          ),
          // Clear filter button (only show when filter is active)
          if (_filterStartDate != null && _filterEndDate != null)
            IconButton(
              onPressed: _clearDateFilter,
              icon: const Icon(
                UniconsLine.times_circle,
                color: Colors.white,
              ),
              tooltip: 'Clear Filter',
            ),
          IconButton(
            onPressed: _loadJobs,
            icon: const Icon(
              UniconsLine.sync,
              color: Colors.white,
            ),
            tooltip: 'Refresh',
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: TabBar(
              controller: _tabController,
              labelColor: const Color(0xFF003B73),
              unselectedLabelColor: Colors.grey,
              indicatorColor: const Color(0xFF003B73),
              indicatorWeight: 3,
              labelStyle: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
              unselectedLabelStyle: GoogleFonts.poppins(
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
              tabs: [
                _buildTab(
                  icon: UniconsLine.calendar_alt,
                  text: 'Accepted',
                  count: _upcomingJobs.length,
                  color: const Color(0xFF003B73),
                ),
                _buildTab(
                  icon: UniconsLine.check_circle,
                  text: 'Completed',
                  count: _completedJobs.length,
                  color: Colors.green,
                ),
                _buildTab(
                  icon: UniconsLine.times_circle,
                  text: 'Cancelled',
                  count: _cancelledJobs.length,
                  color: Colors.red,
                ),
              ],
            ),
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadJobs,
        color: const Color(0xFF003B73),
        child: Column(
          children: [
            // Show verification notice for unverified users
            if (!_isVerified)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: Colors.orange.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Colors.orange[700],
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'You will not receive new bookings until your account is verified.',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.orange[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            // Active filter indicator
            if (_filterStartDate != null && _filterEndDate != null)
              Container(
                width: double.infinity,
                margin: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: _isVerified ? 16 : 0,
                  bottom: 8,
                ),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF003B73).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFF003B73).withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      UniconsLine.calendar_alt,
                      color: const Color(0xFF003B73),
                      size: 16,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Filtered: ${DateFormat('MMM d, y').format(_filterStartDate!)} - ${DateFormat('MMM d, y').format(_filterEndDate!)}',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: const Color(0xFF003B73),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: _clearDateFilter,
                      child: Icon(
                        UniconsLine.times,
                        color: const Color(0xFF003B73),
                        size: 16,
                      ),
                    ),
                  ],
                ),
              ),
            // TabBarView
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // Upcoming Jobs Tab
                  _buildJobsList(_upcomingJobs, isUpcoming: true),

                  // Completed Jobs Tab
                  _buildJobsList(_completedJobs, isCompleted: true),

                  // Cancelled Jobs Tab
                  _buildJobsList(_cancelledJobs, isCancelled: true),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJobsList(
    List<Map<String, dynamic>> jobs, {
    bool isUpcoming = false,
    bool isCompleted = false,
    bool isCancelled = false,
  }) {
    if (_isLoading) {
      return _buildLoadingShimmer();
    }

    return jobs.isEmpty
        ? _buildEmptyState(
            isUpcoming: isUpcoming,
            isCompleted: isCompleted,
            isCancelled: isCancelled,
          )
        : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: jobs.length,
            itemBuilder: (context, index) {
              final job = jobs[index];
              return _buildJobCard(
                job,
                isUpcoming: isUpcoming,
                isCompleted: isCompleted,
                isCancelled: isCancelled,
              );
            },
          );
  }

  Widget _buildLoadingShimmer() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Shimmer.fromColors(
        baseColor: Colors.grey[300]!,
        highlightColor: Colors.grey[100]!,
        child: ListView.builder(
          itemCount: 4,
          itemBuilder: (_, __) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Container(
              height: 200,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    bool isUpcoming = false,
    bool isCompleted = false,
    bool isCancelled = false,
  }) {
    String message;
    String subMessage;
    String lottieAsset;

    if (isUpcoming) {
      message = 'No Accepted Jobs';
      subMessage = 'Jobs that have been accepted will appear here';
      lottieAsset = 'assets/lottie/Empty List.json';
    } else if (isCompleted) {
      message = 'No Completed Jobs';
      subMessage = 'Jobs that you have completed will appear here';
      lottieAsset = 'assets/lottie/Empty box.json';
    } else {
      message = 'No Cancelled Jobs';
      subMessage = 'Jobs that have been cancelled will appear here';
      lottieAsset = 'assets/lottie/Empty Notifications.json';
    }

    return Center(
      child: Container(
        padding: const EdgeInsets.all(32),
        margin: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 20,
              offset: const Offset(0, 8),
              spreadRadius: 0,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 150,
              height: 150,
              child: Lottie.asset(
                lottieAsset,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              message,
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF1E1E1E),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              subMessage,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 16,
                color: Colors.grey[600],
                height: 1.6,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJobCard(
    Map<String, dynamic> job, {
    bool isUpcoming = false,
    bool isCompleted = false,
    bool isCancelled = false,
  }) {
    // Determine status color and icon
    Color statusColor;
    IconData statusIcon;

    switch (job['status']) {
      case 'Confirmed':
        statusColor = Colors.green;
        statusIcon = UniconsLine.check_circle;
        break;
      case 'Pending':
        statusColor = Colors.orange;
        statusIcon = UniconsLine.clock;
        break;
      case 'Completed':
        statusColor = Colors.blue;
        statusIcon = UniconsLine.check;
        break;
      case 'Completion Requested':
        statusColor = Colors.amber;
        statusIcon = UniconsLine.envelope_check;
        break;
      case 'Cancelled':
        statusColor = Colors.red;
        statusIcon = UniconsLine.times_circle;
        break;
      default:
        statusColor = Colors.grey;
        statusIcon = UniconsLine.question_circle;
    }

    // Format date and price
    String formattedDate = _formatDate(job['date']);
    String formattedPrice = formatter.format(job['price']);

    return Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 12,
              offset: const Offset(0, 4),
              spreadRadius: 0,
            ),
          ],
        ),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onLongPress: () => _showDeleteConfirmation(job['id']),
            child: Column(
              children: [
                // Status header
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 12, horizontal: 20),
                  decoration: BoxDecoration(
                    color: statusColor,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(statusIcon, color: Colors.white, size: 16),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          job['status'],
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          formattedPrice,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Content
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Service type and customer info
                      Row(
                        children: [
                          // Service icon
                          _buildServiceIcon(job['jobType'],
                              size: 56, iconSize: 28),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  job['jobType'],
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF1E1E1E),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Icon(
                                      UniconsLine.user,
                                      size: 14,
                                      color: Colors.grey[600],
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      job['customerName'],
                                      style: GoogleFonts.poppins(
                                        fontSize: 14,
                                        color: Colors.grey[700],
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Location info
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[200]!),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF003B73)
                                    .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                UniconsLine.location_point,
                                size: 16,
                                color: const Color(0xFF003B73),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                job['address'],
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  color: Colors.grey[800],
                                  fontWeight: FontWeight.w500,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Map snapshot display
                      if (job['mapSnapshotUrl'] != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          height: 120,
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[200]!),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(
                              job['mapSnapshotUrl'],
                              fit: BoxFit.cover,
                              width: double.infinity,
                              height: 120,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  color: Colors.grey[100],
                                  child: Center(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          UniconsLine.map,
                                          color: Colors.grey[400],
                                          size: 28,
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          'Map not available',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            color: Colors.grey[500],
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),

                      // Date and reference info
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[200]!),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF003B73)
                                    .withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                UniconsLine.schedule,
                                size: 16,
                                color: const Color(0xFF003B73),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    formattedDate,
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      color: Colors.grey[800],
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    "Booking #${job['referenceNumber']}",
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Rating badge for completed jobs
                      if (isCompleted &&
                          job.containsKey('rating') &&
                          job['rating'] != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: Colors.amber[50],
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.amber[200]!),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                UniconsLine.star,
                                size: 16,
                                color: Colors.amber[700],
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${job['rating']}/5',
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.amber[800],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Action buttons
                if (job['status'] == 'Completion Requested') ...[
                  Container(
                    margin: const EdgeInsets.all(20),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => _showVerifyCompletionDialog(job['id']),
                        icon: const Icon(
                          UniconsLine.check_circle,
                          color: Colors.white,
                          size: 18,
                        ),
                        label: Text(
                          'Verify Completion',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 2,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ));
  }

  // Simplified info row builder

  // Helper method to build tab with badge
  Widget _buildTab({
    required IconData icon,
    required String text,
    required int count,
    required Color color,
  }) {
    return Tab(
      height: 46,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (count > 0) ...[
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                count.toString(),
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
