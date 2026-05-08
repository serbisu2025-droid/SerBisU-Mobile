import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:serbisu/core/services/notification_service.dart';
import 'package:serbisu/core/utils/ui_mode_service.dart';
import 'package:serbisu/features/skilled_worker/dashboard/views/tips_view.dart';
import 'package:serbisu/features/skilled_worker/registration/controllers/registration_controller.dart';
import 'package:serbisu/core/widgets/location_picker_screen.dart';
import 'package:serbisu/core/widgets/skilled_worker_nav_bar.dart';
import 'package:serbisu/features/skilled_worker/jobs/views/sw_jobs_view.dart';
import 'package:serbisu/features/skilled_worker/messages/views/sw_messages_view.dart';
import 'package:serbisu/features/skilled_worker/profile/views/sw_profile_view.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:serbisu/features/skilled_worker/services/views/working_hours_view.dart';
import 'package:serbisu/features/skilled_worker/services/views/pricing_view.dart';
import 'performance_stats_view.dart';
import 'package:shimmer/shimmer.dart';
import 'dart:async';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:fluttertoast/fluttertoast.dart';

class SkilledWorkerDashboard extends StatefulWidget {
  const SkilledWorkerDashboard({super.key});

  @override
  State<SkilledWorkerDashboard> createState() => _SkilledWorkerDashboardState();
}

class _SkilledWorkerDashboardState extends State<SkilledWorkerDashboard>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;
  final PageController _pageController = PageController();
  StreamSubscription<QuerySnapshot>? _bookingsSubscription;
  bool _hasNewBookings = false;
  bool _isInResubmitProcess = false;

  // Initialize _screens directly
  final List<Widget> _screens = [
    const SPHomeScreen(),
    const SWJobsScreen(),
    const SWMessagesScreen(),
    const SWProfileScreen(),
  ];

  // Track app idle time
  DateTime? _lastActiveTime;
  DateTime? _appBackgroundTime;

  @override
  void initState() {
    super.initState();
    _checkForNewBookings();
    WidgetsBinding.instance.addObserver(this);

    // Initialize last active time
    _lastActiveTime = DateTime.now();

    // Ensure fullscreen mode is set
    UIModeService().setFullScreenMode();
    _watchVerificationStatus();
    _checkResubmitStatus();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Check if user returned from resubmit process
    _checkResubmitStatus();
  }

  @override
  void didUpdateWidget(SkilledWorkerDashboard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Check resubmit status when widget updates
    _checkResubmitStatus();
  }

  void _watchVerificationStatus() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;
    FirebaseFirestore.instance
        .collection('skilled_workers')
        .doc(currentUser.uid)
        .snapshots()
        .listen((workerSnap) {
      final status =
          (workerSnap.data()?['status'] ?? '').toString().toLowerCase();

      // If status changed to verified and we were in resubmit process, clear the flag
      if (status == 'verified' && _isInResubmitProcess) {
        _clearResubmitFlag();
      }

      if (mounted) {
        setState(() {});
      }
    });
  }

  void _checkResubmitStatus() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    FirebaseFirestore.instance
        .collection('skilled_workers')
        .doc(currentUser.uid)
        .get()
        .then((workerDoc) {
      if (workerDoc.exists && mounted) {
        final data = workerDoc.data() as Map<String, dynamic>;
        final isResubmit = data['reapplyStarted'] == true;
        debugPrint('Resubmit status check: isResubmit = $isResubmit');
        setState(() {
          _isInResubmitProcess = isResubmit;
        });
      }
    });
  }

  // Method to clear resubmit flag when user successfully completes resubmission
  Future<void> _clearResubmitFlag() async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(currentUser.uid)
            .update({
          'reapplyStarted': false,
          'reapplyCompletedAt': FieldValue.serverTimestamp(),
        });

        if (mounted) {
          setState(() {
            _isInResubmitProcess = false;
          });
        }
      }
    } catch (e) {
      debugPrint('Error clearing resubmit flag: $e');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    final currentUser = FirebaseAuth.instance.currentUser;
    final now = DateTime.now();

    if (state == AppLifecycleState.resumed) {
      // App is resumed from background
      // Ensure fullscreen mode when app is resumed
      UIModeService().setFullScreenMode();

      // Calculate idle time if we have background timestamp
      if (_appBackgroundTime != null && currentUser != null) {
        final idleDuration = now.difference(_appBackgroundTime!);

        // Only log if idle time was significant (more than 1 minute)
        if (idleDuration.inSeconds > 60) {
          _logSkilledWorkerIdleTime(idleDuration);
        }
      }

      // Reset active time
      _lastActiveTime = now;
      _appBackgroundTime = null;
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      // App is going to background
      _appBackgroundTime = now;

      // Calculate active session duration
      if (_lastActiveTime != null && currentUser != null) {
        final activeDuration = now.difference(_lastActiveTime!);

        // Only log if active session was significant (more than 1 minute)
        if (activeDuration.inSeconds > 60) {
          _logSkilledWorkerActiveSession(activeDuration);
        }
      }
    }
  }

  // Log Skilled Worker idle time
  Future<void> _logSkilledWorkerIdleTime(Duration idleDuration) async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) return;

      // Get device info
      final deviceInfoPlugin = DeviceInfoPlugin();
      String deviceId = 'unknown';
      String deviceModel = 'unknown';

      if (Platform.isAndroid) {
        final androidInfo = await deviceInfoPlugin.androidInfo;
        deviceId = androidInfo.id;
        deviceModel = '${androidInfo.manufacturer} ${androidInfo.model}';
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfoPlugin.iosInfo;
        deviceId = iosInfo.identifierForVendor != null
            ? iosInfo.identifierForVendor!
            : 'unknown';
        deviceModel = iosInfo.model;
      }

      // Get worker details
      final workerDoc = await FirebaseFirestore.instance
          .collection('skilled_workers')
          .doc(currentUser.uid)
          .get();

      String workerName = 'Unknown Worker';
      if (workerDoc.exists) {
        final workerData = workerDoc.data() as Map<String, dynamic>;
        final personalInfo =
            workerData['personalInfo'] as Map<String, dynamic>?;
        workerName = personalInfo?['fullName'] ?? 'Unknown Worker';
      }

      // Format duration for display
      String formattedDuration = '';
      if (idleDuration.inHours > 0) {
        formattedDuration =
            '${idleDuration.inHours}h ${idleDuration.inMinutes.remainder(60)}m';
      } else if (idleDuration.inMinutes > 0) {
        formattedDuration =
            '${idleDuration.inMinutes}m ${idleDuration.inSeconds.remainder(60)}s';
      } else {
        formattedDuration = '${idleDuration.inSeconds}s';
      }

      // Prepare log entry
      final logEntry = {
        'userId': currentUser.uid,
        'event': 'Skilled Worker Idle Time',
        'level': 'INFO',
        'category': 'User Activity',
        'source': 'Skilled Worker App',
        'timestamp': FieldValue.serverTimestamp(),
        'deviceId': deviceId,
        'userAgent': 'SerBisU Skilled Worker App',
        'details': {
          'workerName': workerName,
          'workerId': currentUser.uid,
          'idleDurationSeconds': idleDuration.inSeconds,
          'idleDurationFormatted': formattedDuration,
          'returnTime': DateTime.now().toString(),
          'deviceInfo': deviceModel,
          'platform': Platform.isAndroid
              ? 'Android'
              : Platform.isIOS
                  ? 'iOS'
                  : 'Unknown',
        }
      };

      // Add log entry to Firestore
      await FirebaseFirestore.instance.collection('logs').add(logEntry);

      debugPrint('Skilled Worker idle time logged: $formattedDuration');
    } catch (e) {
      debugPrint('Error logging Skilled Worker idle time: $e');
    }
  }

  // Log Skilled Worker active session
  Future<void> _logSkilledWorkerActiveSession(Duration activeDuration) async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) return;

      // Format duration for display
      String formattedDuration = '';
      if (activeDuration.inHours > 0) {
        formattedDuration =
            '${activeDuration.inHours}h ${activeDuration.inMinutes.remainder(60)}m';
      } else if (activeDuration.inMinutes > 0) {
        formattedDuration =
            '${activeDuration.inMinutes}m ${activeDuration.inSeconds.remainder(60)}s';
      } else {
        formattedDuration = '${activeDuration.inSeconds}s';
      }

      // Prepare log entry
      final logEntry = {
        'userId': currentUser.uid,
        'event': 'Skilled Worker Active Session',
        'level': 'INFO',
        'category': 'User Activity',
        'source': 'Skilled Worker App',
        'timestamp': FieldValue.serverTimestamp(),
        'details': {
          'workerId': currentUser.uid,
          'activeDurationSeconds': activeDuration.inSeconds,
          'activeDurationFormatted': formattedDuration,
          'sessionEndTime': DateTime.now().toString(),
        }
      };

      // Add log entry to Firestore
      await FirebaseFirestore.instance.collection('logs').add(logEntry);

      debugPrint('Skilled Worker active session logged: $formattedDuration');
    } catch (e) {
      debugPrint('Error logging Skilled Worker active session: $e');
    }
  }

  void _checkForNewBookings() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    // Only listen for bookings if worker is verified
    FirebaseFirestore.instance
        .collection('skilled_workers')
        .doc(currentUser.uid)
        .snapshots()
        .listen((workerSnap) {
      final status =
          (workerSnap.data()?['status'] ?? '').toString().toLowerCase();
      if (status != 'verified') {
        _bookingsSubscription?.cancel();
        setState(() {
          _hasNewBookings = false;
        });
        return;
      }

      _bookingsSubscription?.cancel();
      _bookingsSubscription = FirebaseFirestore.instance
          .collection('bookings')
          .where('workerId', isEqualTo: currentUser.uid)
          .where('status', isEqualTo: 'Pending')
          .where('notificationSent', isEqualTo: false)
          .snapshots()
          .listen((snapshot) {
        if (snapshot.docs.isNotEmpty) {
          setState(() {
            _hasNewBookings = true;
          });
          // Mark the newest booking with notification sent
          final latestDoc = snapshot.docs.first;
          NotificationService().sendLocalNotification(
            title: 'New Booking Request',
            body:
                'You have a new ${latestDoc['jobType']} booking request from ${latestDoc['customerName']}',
            data: {
              'type': 'booking_request',
              'bookingId': latestDoc.id,
            },
          );
          FirebaseFirestore.instance
              .collection('bookings')
              .doc(latestDoc.id)
              .update({'notificationSent': true});
        } else {
          setState(() {
            _hasNewBookings = false;
          });
        }
      });
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _bookingsSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Show exit confirmation dialog
  void _showExitConfirmationDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(
                Icons.exit_to_app,
                color: const Color(0xFF003B73),
                size: 24,
              ),
              const SizedBox(width: 12),
              Text(
                'Exit App',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF003B73),
                  fontSize: 18,
                ),
              ),
            ],
          ),
          content: Text(
            'Are you sure you want to exit the app?',
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.grey[800],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              style: TextButton.styleFrom(
                foregroundColor: Colors.grey[700],
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              ),
              child: Text(
                'Cancel',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w500,
                  fontSize: 14,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.of(dialogContext).pop();

                // Prepare for exit by restoring normal UI mode
                await UIModeService().prepareForExit();

                // Try multiple exit methods
                try {
                  SystemNavigator.pop();
                } catch (e) {
                  debugPrint('SystemNavigator.pop() failed: $e');
                  try {
                    exit(0);
                  } catch (e2) {
                    debugPrint('exit(0) failed: $e2');
                    // Last resort - try to pop to root and then exit
                    // ignore: use_build_context_synchronously
                    Navigator.of(context).popUntil((route) => route.isFirst);
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF003B73),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                elevation: 0,
              ),
              child: Text(
                'Exit',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop) {
          if (_isInResubmitProcess) {
            // If in resubmit process, just pop back to dashboard
            debugPrint(
                'Back button pressed during resubmit process - returning to dashboard');
            Navigator.of(context).pop();
          } else {
            // For dashboard, show exit confirmation dialog
            debugPrint(
                'Back button pressed in dashboard - showing exit confirmation');
            _showExitConfirmationDialog();
          }
        }
      },
      child: Scaffold(
        backgroundColor: Colors.grey[50],
        body: PageView.builder(
          controller: _pageController,
          itemCount: _screens.length,
          onPageChanged: (index) {
            setState(() {
              _selectedIndex = index;
              if (index == 1) {
                // Jobs screen
                _hasNewBookings = false;
              }
            });
          },
          physics: const CustomPageViewScrollPhysics(),
          itemBuilder: (context, index) {
            return AnimatedBuilder(
              animation: _pageController,
              builder: (context, child) {
                double value = 1.0;
                if (_pageController.position.haveDimensions) {
                  value = _pageController.page! - index;
                  value = (1 - (value.abs() * 0.5)).clamp(0.0, 1.0);
                }
                return Transform.scale(
                  scale: Curves.easeOut.transform(value),
                  child: Transform(
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.001)
                      ..rotateY(value - 1),
                    alignment: value >= 0
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Opacity(
                      opacity: value,
                      child: child,
                    ),
                  ),
                );
              },
              child: _screens[index],
            );
          },
        ),
        bottomNavigationBar: SkilledWorkerNavBar(
          selectedIndex: _selectedIndex,
          onItemSelected: (index) {
            setState(() {
              _selectedIndex = index;
              if (index == 1) {
                // Jobs screen
                _hasNewBookings = false;
              }
            });
          },
          pageController: _pageController,
          showJobsBadge: _hasNewBookings,
        ),
      ),
    );
  }
}

// Add this custom scroll physics for smoother swipes
class CustomPageViewScrollPhysics extends ScrollPhysics {
  const CustomPageViewScrollPhysics({super.parent});

  @override
  CustomPageViewScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return CustomPageViewScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  SpringDescription get spring => const SpringDescription(
        mass: 80,
        stiffness: 100,
        damping: 1,
      );
}

// Home Screen for Skilled Workers
class SPHomeScreen extends StatefulWidget {
  const SPHomeScreen({super.key});

  @override
  State<SPHomeScreen> createState() => _SPHomeScreenState();
}

class _SPHomeScreenState extends State<SPHomeScreen> {
  List<Map<String, dynamic>> _upcomingJobs = [];
  bool _isLoading = true;
  int _todayJobsCount = 0;
  String? _processingJobId; // Track which job is currently being processed
  int _newBookingsCount = 0;
  bool _isVerified = true;
  bool _isRejected = false;
  String? _rejectionReason;
  bool _promptedReapply = false;
  bool _isAvailable = true;
  bool _isUpdatingAvailability = false;

  // Add user data variables
  String _userName = '';
  String _userAddress = '';
  String _profileImageUrl = '';
  String _workStatus = 'Available'; // Add work status tracking

  @override
  void initState() {
    super.initState();
    _loadUpcomingJobs();
    _checkNewBookings();
    _loadUserData();
    _watchVerificationStatus();
    _loadAvailabilityStatus();
  }

  Future<void> _loadUpcomingJobs() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        return;
      }

      // Get today's date at midnight
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final tomorrow = today.add(const Duration(days: 1));

      // Get today's jobs
      final todayJobsSnapshot = await FirebaseFirestore.instance
          .collection('bookings')
          .where('workerId', isEqualTo: currentUser.uid)
          .where('status', whereIn: ['Pending', 'Confirmed'])
          .where('bookingDetails.date', isGreaterThanOrEqualTo: today)
          .where('bookingDetails.date', isLessThan: tomorrow)
          .get();

      setState(() {
        _todayJobsCount = todayJobsSnapshot.docs.length;
      });

      // Get pending bookings
      final bookingsSnapshot = await FirebaseFirestore.instance
          .collection('bookings')
          .where('workerId', isEqualTo: currentUser.uid)
          .where('status', isEqualTo: 'Pending')
          .orderBy('createdAt', descending: true)
          .get();

      final jobs = bookingsSnapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'customerName': data['customerName'],
          'jobType': data['jobType'] ?? 'Service',
          'address': data['address'] ?? 'No address provided',
          'date': data['date'] ?? 'No date specified',
          'price': data['price']
                  ?.toString()
                  .replaceAll('₱', '')
                  .replaceAll('P', '') ??
              '0.00',
          'status': data['status'] ?? 'Pending',
          'notes': data['notes'],
          'mapSnapshotUrl': data['mapSnapshotUrl'], // Include map snapshot URL
        };
      }).toList();

      setState(() {
        _upcomingJobs = jobs;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _watchVerificationStatus() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;
    FirebaseFirestore.instance
        .collection('skilled_workers')
        .doc(currentUser.uid)
        .snapshots()
        .listen((workerSnap) {
      final status =
          (workerSnap.data()?['status'] ?? '').toString().toLowerCase();
      final reason = (workerSnap.data()?['rejectionReason'] ?? '').toString();
      final isAvailable = workerSnap.data()?['isAvailable'] ?? true;
      final workStatus = workerSnap.data()?['workStatus'] ?? 'Available';
      if (mounted) {
        setState(() {
          _isVerified = status == 'verified';
          _isRejected = status == 'rejected';
          _rejectionReason = reason.isNotEmpty ? reason : null;
          _isAvailable = isAvailable;
          _workStatus = workStatus;
        });
      }
      if (status == 'rejected' && !_promptedReapply && mounted) {
        _promptedReapply = true;
        _showRejectedDialog();
      }
    });
  }

  void _showRejectedDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return AlertDialog(
          title: Text(
            'Application Rejected',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
          ),
          content: Text(
            _rejectionReason != null && _rejectionReason!.isNotEmpty
                ? 'Reason: ${_rejectionReason!}\n\nYou need to re-apply to receive bookings.'
                : 'Your application was rejected. You need to re-apply to receive bookings.',
            style: GoogleFonts.poppins(),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
              },
              child: Text('Later', style: GoogleFonts.poppins()),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                _startReapplication();
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF003B73)),
              child: Text('Re-apply Now',
                  style: GoogleFonts.poppins(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _startReapplication() async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(currentUser.uid)
            .update({
          // Keep status as 'rejected' until resubmission is completed
          // Set a lightweight marker to know the reapply flow was started
          'reapplyStarted': true,
          'reapplyAt': FieldValue.serverTimestamp(),
        });
      }

      // Reset registration controller for fresh start
      try {
        final regController = Get.find()<RegistrationController>();
        regController.resetData();
      } catch (_) {
        // Controller not found, it will be initialized by the route binding
      }

      // Navigate to Personal Information screen (step 3 of registration flow)
      // Skip Phone/OTP verification since user is already authenticated
      Get.toNamed('/registration/personal-info');
    } catch (e) {
      debugPrint('Error starting reapplication: $e');
      // Show error to user
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to start re-application. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _checkNewBookings() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    // Listen for new bookings that haven't been shown yet
    FirebaseFirestore.instance
        .collection('bookings')
        .where('workerId', isEqualTo: currentUser.uid)
        .where('status', isEqualTo: 'Pending')
        .snapshots()
        .listen((snapshot) {
      if (mounted) {
        setState(() {
          _newBookingsCount = snapshot.docs.length;
        });
      }
    });
  }

  // Load availability status from Firestore
  Future<void> _loadAvailabilityStatus() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final userData = await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(user.uid)
            .get();

        if (userData.exists && mounted) {
          final data = userData.data();
          if (data != null) {
            setState(() {
              _isAvailable = data['isAvailable'] ?? true;
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading availability status: $e');
    }
  }

  // Toggle availability status
  Future<void> _toggleAvailability() async {
    if (!_isVerified || _isUpdatingAvailability) return;

    setState(() {
      _isUpdatingAvailability = true;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final newAvailability = !_isAvailable;

        await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(user.uid)
            .update({
          'isAvailable': newAvailability,
          'availabilityUpdatedAt': FieldValue.serverTimestamp(),
        });

        if (mounted) {
          setState(() {
            _isAvailable = newAvailability;
          });

          Fluttertoast.showToast(
            msg: newAvailability
                ? 'You are now available for bookings'
                : 'You are now unavailable for bookings',
            toastLength: Toast.LENGTH_SHORT,
            gravity: ToastGravity.BOTTOM,
            backgroundColor: newAvailability ? Colors.green : Colors.orange,
            textColor: Colors.white,
          );
        }
      }
    } catch (e) {
      debugPrint('Error updating availability: $e');
      if (mounted) {
        Fluttertoast.showToast(
          msg: 'Failed to update availability. Please try again.',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isUpdatingAvailability = false;
        });
      }
    }
  }

  // Add method to load user data
  Future<void> _loadUserData() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final userData = await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(user.uid)
            .get();

        if (userData.exists && mounted) {
          final data = userData.data();
          if (data != null) {
            final personalInfo = data['personalInfo'] as Map<String, dynamic>?;
            final fullName = personalInfo?['fullName'] ?? 'Skilled Worker';
            final location = data['location'] as Map<String, dynamic>?;
            final address = location?['address'] ??
                personalInfo?['address'] ??
                'Set your address';
            final profileImageUrl = data['profileImage'] ?? '';

            setState(() {
              _userName = fullName;
              _userAddress = address;
              _profileImageUrl = profileImageUrl;
            });
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading user data: $e');
    }
  }

  void _navigateToChangeLocation() {
    final initialAddress =
        _userAddress.isEmpty || _userAddress == 'Set your address'
            ? null
            : _userAddress;
    Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (context) => LocationPickerScreen(
          initialAddress: initialAddress,
        ),
      ),
    ).then((result) async {
      if (result == null || !mounted) return;
      final address = result['address'] as String?;
      final lat = result['lat'] as double?;
      final lng = result['lng'] as double?;
      if (address == null || lat == null || lng == null) return;
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      try {
        await FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(user.uid)
            .update({
          'coordinates': GeoPoint(lat, lng),
          'location.address': address,
        });
        if (!mounted) return;
        _loadUserData();
        Fluttertoast.showToast(msg: 'Location updated');
      } catch (e) {
        if (mounted) {
          Fluttertoast.showToast(msg: 'Failed to update location');
        }
        debugPrint('Error updating skilled worker location: $e');
      }
    });
  }

  Future<void> _updateJobStatus(String jobId, String status,
      {String? reason}) async {
    // Set the current job as processing
    setState(() {
      _processingJobId = jobId;
    });

    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) return;

      // Store context in a local variable before async operations

      // Get the job details
      final jobDoc = await FirebaseFirestore.instance
          .collection('bookings')
          .doc(jobId)
          .get();

      if (!jobDoc.exists) {
        setState(() {
          _processingJobId = null;
        });
        return;
      }

      final jobData = jobDoc.data() as Map<String, dynamic>;
      final customerId = jobData['homeownerId'];
      final workerId = jobData['workerId'];
      final customerName = jobData['customerName'];
      final jobType = jobData['jobType'] ?? 'Service';
      final referenceNumber = jobData['referenceNumber'] ??
          jobId; // Use reference number if available

      // Check if trying to accept a job while already busy
      if (status == 'Confirmed' && _workStatus == 'Busy') {
        setState(() {
          _processingJobId = null;
        });
        Fluttertoast.showToast(
          msg: 'You already have an active job. Complete it first before accepting another.',
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
        return;
      }

      // Update job status
      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(jobId)
          .update({
        'status': status,
        if (reason != null) 'reason': reason,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // Log this action
      String actionName = '';
      if (status == 'Confirmed') {
        actionName = 'Accept Job';
      } else if (status == 'Cancelled' || status == 'Declined') {
        actionName = 'Decline Job';
      } else if (status == 'Completed') {
        actionName = 'Complete Job';
      } else {
        actionName = 'Update Job Status to $status';
      }

      await _logSkilledWorkerAction(
          actionName,
          {
            'id': jobId,
            'homeownerId': customerId,
            'workerId': workerId,
            'customerName': customerName,
            'jobType': jobType,
            'status': jobData['status'] // Previous status
          },
          reason: reason);

      // Notification is handled by Cloud Functions (sendBookingStatusNotification)

      // If job is accepted, increment the orders count
      if (status == 'Confirmed') {
        // Get worker reference
        final workerRef = FirebaseFirestore.instance
            .collection('skilled_workers')
            .doc(currentUser.uid);

        // Get current orders count
        final workerDoc = await workerRef.get();
        final currentOrders =
            (workerDoc.data()?['orders'] as num?)?.toInt() ?? 0;

        // Increment orders count
        await workerRef.update({
          'orders': currentOrders + 1,
          'workStatus': 'Busy', // Set worker to busy when job is accepted
        });
      } else if (status == 'Cancelled' || status == 'Declined') {
        // Ensure worker is available if they decline/cancel and have no other active jobs
        // In this strict mode, they only have one active job, so if they decline a pending one,
        // it doesn't change their status from Busy if they are already Busy,
        // but if they were Available, they stay Available.
        // However, if they cancel an ACTIVE job (Confirmed), they should become Available.
        if (jobData['status'] == 'Confirmed') {
          await FirebaseFirestore.instance
              .collection('skilled_workers')
              .doc(currentUser.uid)
              .update({
            'workStatus': 'Available',
          });
        }
      }

      // Create chat room if job is accepted
      if (status == 'Confirmed') {
        // First check if a chat room for this specific job already exists
        final jobChatRoomQuery = await FirebaseFirestore.instance
            .collection('chat_rooms')
            .where('jobId', isEqualTo: jobId)
            .get();

        if (jobChatRoomQuery.docs.isNotEmpty) {
          // Chat room for this job already exists, no need to create a new one
          debugPrint('Chat room for job $jobId already exists');
        } else {
          // Then check if there's an existing chat room between this worker and customer
          final existingChatRoomQuery = await FirebaseFirestore.instance
              .collection('chat_rooms')
              .where('customerId', isEqualTo: customerId)
              .where('workerId', isEqualTo: currentUser.uid)
              .get();

          if (existingChatRoomQuery.docs.isNotEmpty) {
            // Update the existing chat room to associate it with this job
            debugPrint(
                'Updating existing chat room for customer $customerId and worker ${currentUser.uid}');
            await FirebaseFirestore.instance
                .collection('chat_rooms')
                .doc(existingChatRoomQuery.docs.first.id)
                .update({
              'jobId': jobId,
              'bookingId': referenceNumber, // Use reference number for display
              'serviceName': jobType, // Add service name
              'lastMessage': 'New booking confirmed',
              'lastMessageTime': FieldValue.serverTimestamp(),
            });

            // Add a system message about the new booking
            await FirebaseFirestore.instance
                .collection('chat_rooms')
                .doc(existingChatRoomQuery.docs.first.id)
                .collection('messages')
                .add({
              'senderId': 'system',
              'text': 'A new booking has been confirmed.',
              'timestamp': FieldValue.serverTimestamp(),
              'type': 'system',
            });
          } else {
            // No existing chat room found, create a new one
            debugPrint('Creating new chat room for job $jobId');
            // Get worker details
            final workerDoc = await FirebaseFirestore.instance
                .collection('skilled_workers')
                .doc(currentUser.uid)
                .get();

            if (!workerDoc.exists) {
              setState(() {
                _processingJobId = null;
              });
              return;
            }

            final workerData = workerDoc.data() as Map<String, dynamic>;

            // Get fullName from personalInfo object
            final personalInfo =
                workerData['personalInfo'] as Map<String, dynamic>?;
            if (personalInfo == null ||
                !personalInfo.containsKey('fullName') ||
                personalInfo['fullName'] == null ||
                personalInfo['fullName'].toString().isEmpty) {
              setState(() {
                _processingJobId = null;
              });
              return;
            }

            final workerName = personalInfo['fullName'];
            final workerProfilePic = workerData['profileImage'];

            // Get customer details
            final customerDoc = await FirebaseFirestore.instance
                .collection('homeowners')
                .doc(customerId)
                .get();

            final customerData = customerDoc.data() as Map<String, dynamic>;
            final customerProfilePic = customerData['profileImage'];

            // Create new chat room
            await FirebaseFirestore.instance.collection('chat_rooms').add({
              'jobId': jobId,
              'customerId': customerId,
              'workerId': workerId,
              'createdAt': FieldValue.serverTimestamp(),
              'lastMessage': 'Chat room created',
              'lastMessageTime': FieldValue.serverTimestamp(),
              'customerName': customerName,
              'customerProfilePic': customerProfilePic,
              'workerName': workerName,
              'workerProfilePic': workerProfilePic,
              'bookingId': referenceNumber, // Use reference number for display
              'serviceName': jobType, // Add service name
            });
          }
        }
      }

      // Clear processing job ID and refresh jobs list
      setState(() {
        _processingJobId = null;
      });

      // Refresh the jobs list
      _loadUpcomingJobs();
    } catch (e) {
      // Clear processing state on error
      setState(() {
        _processingJobId = null;
      });

      if (mounted) {
        final currentContext = context;
        if (currentContext.mounted) {
          ScaffoldMessenger.of(currentContext).showSnackBar(
            SnackBar(
              content: Text(
                'Failed to update job status. Please try again.',
                style: GoogleFonts.poppins(),
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  // Log Skilled Worker actions to Firestore
  Future<void> _logSkilledWorkerAction(
      String action, Map<String, dynamic> jobData,
      {String? reason}) async {
    try {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) return;

      // Get device info
      final deviceInfoPlugin = DeviceInfoPlugin();
      String deviceId = 'unknown';
      String deviceModel = 'unknown';

      if (Platform.isAndroid) {
        final androidInfo = await deviceInfoPlugin.androidInfo;
        deviceId = androidInfo.id;
        deviceModel = '${androidInfo.manufacturer} ${androidInfo.model}';
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfoPlugin.iosInfo;
        deviceId = iosInfo.identifierForVendor != null
            ? iosInfo.identifierForVendor!
            : 'unknown';
        deviceModel = iosInfo.model;
      }

      // Get IP address
      String ipAddress = 'unknown';
      try {
        final response = await http
            .get(Uri.parse('https://api.ipify.org?format=json'))
            .timeout(const Duration(seconds: 3));
        if (response.statusCode == 200) {
          final data = json.decode(response.body);
          ipAddress = data['ip'] ?? 'unknown';
        }
      } catch (e) {
        debugPrint('Error getting IP address: $e');
      }

      // Get worker details
      final workerDoc = await FirebaseFirestore.instance
          .collection('skilled_workers')
          .doc(currentUser.uid)
          .get();

      String workerName = 'Unknown Worker';
      if (workerDoc.exists) {
        final workerData = workerDoc.data() as Map<String, dynamic>;
        final personalInfo =
            workerData['personalInfo'] as Map<String, dynamic>?;
        workerName = personalInfo?['fullName'] ?? 'Unknown Worker';
      }

      // Prepare log entry
      final logEntry = {
        'userId': currentUser.uid,
        'event': action,
        'level': action.toLowerCase().contains('decline') ||
                action.toLowerCase().contains('cancel')
            ? 'WARNING'
            : 'INFO',
        'category': 'Skilled Worker Action',
        'source': 'Skilled Worker App',
        'timestamp': FieldValue.serverTimestamp(),
        'deviceId': deviceId,
        'ipAddress': ipAddress,
        'userAgent': 'SerBisU Skilled Worker App',
        'details': {
          'workerName': workerName,
          'workerId': currentUser.uid,
          'jobId': jobData['id'] ?? '',
          'jobType': jobData['jobType'] ?? 'Unknown Service',
          'customerName': jobData['customerName'] ?? 'Unknown Customer',
          'customerId': jobData['homeownerId'] ?? '',
          'status': jobData['status'] ?? '',
          'newStatus': action.contains('Accept')
              ? 'Confirmed'
              : action.contains('Decline')
                  ? 'Declined'
                  : action.contains('Complete')
                      ? 'Completed'
                      : action.contains('Cancel')
                          ? 'Cancelled'
                          : 'Unknown',
          'actionTime': DateTime.now().toString(),
          if (reason != null) 'reason': reason,
          'deviceInfo': deviceModel,
          'platform': Platform.isAndroid
              ? 'Android'
              : Platform.isIOS
                  ? 'iOS'
                  : 'Unknown',
        }
      };

      // Add log entry to Firestore
      await FirebaseFirestore.instance.collection('logs').add(logEntry);

      debugPrint('Skilled Worker action logged: $action');
    } catch (e) {
      debugPrint('Error logging Skilled Worker action: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: const Color(0xFF003B73),
        elevation: 0,
        title: Row(
          children: [
            // User profile and location info (tappable to change location)
            Expanded(
              child: GestureDetector(
                onTap: _navigateToChangeLocation,
                child: Row(
                  children: [
                    // Profile image
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.3),
                          width: 2,
                        ),
                        color: _profileImageUrl.isEmpty
                            ? Colors.white.withValues(alpha: 0.2)
                            : null,
                      ),
                      child: _profileImageUrl.isNotEmpty
                          ? Center(
                              child: ClipOval(
                                child: SizedBox(
                                  width: 36,
                                  height: 36,
                                  child: Image.network(
                                    _profileImageUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return Icon(
                                        Icons.person,
                                        color: Colors.white,
                                        size: 20,
                                      );
                                    },
                                  ),
                                ),
                              ),
                            )
                          : Center(
                              child: Icon(
                                Icons.person,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                    ),
                    const SizedBox(width: 12),
                    // User name and location
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _userName.isNotEmpty ? _userName : 'Skilled Worker',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: Colors.white.withValues(alpha: 0.9),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  _userAddress,
                                  style: GoogleFonts.poppins(
                                    color: Colors.white.withValues(alpha: 0.9),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w400,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await _loadUpcomingJobs();
          await _loadUserData();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // New Booking Requests Banner (only if verified)
              if (_isVerified && _newBookingsCount > 0)
                GestureDetector(
                  onTap: () {
                    if (mounted && context.mounted) {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const SWJobsScreen(),
                        ),
                      );
                    }
                  },
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          const Color(0xFF003B73).withValues(alpha: 0.05),
                          const Color(0xFF003B73).withValues(alpha: 0.1),
                        ],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF003B73).withValues(alpha: 0.1),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFF003B73).withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.notifications_none_outlined,
                            color: const Color(0xFF003B73),
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '$_newBookingsCount new booking ${_newBookingsCount == 1 ? 'request' : 'requests'} to review',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF003B73),
                            ),
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios,
                          color: const Color(0xFF003B73),
                          size: 14,
                        ),
                      ],
                    ),
                  ),
                ),
              SizedBox(
                height: 12,
              ),

              // Availability Toggle (only for verified workers)
              if (_isVerified)
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                    border: Border.all(
                      color: _isAvailable
                          ? Colors.green.withValues(alpha: 0.2)
                          : Colors.red.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _isAvailable
                              ? Colors.green.withValues(alpha: 0.1)
                              : Colors.red.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          _isAvailable
                              ? Icons.work_outline
                              : Icons.work_off_outlined,
                          color: _isAvailable ? Colors.green : Colors.red,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Availability Status',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF1E1E1E),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _isAvailable
                                  ? 'You are available for new bookings'
                                  : 'You are unavailable for new bookings',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                color: Colors.grey[600],
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _isAvailable,
                        onChanged: _isUpdatingAvailability
                            ? null
                            : (_) => _toggleAvailability(),
                        activeThumbColor: Colors.green,
                        inactiveThumbColor: Colors.red[300],
                        inactiveTrackColor: Colors.red[100],
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ],
                  ),
                ),

              // Rejected account notice
              if (_isRejected)
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  padding: const EdgeInsets.all(12),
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
                    border: Border.all(
                      color: Colors.red.withValues(alpha: 0.2),
                    ),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 6,
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.error_outline,
                                    color: Colors.red,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Application Rejected',
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF7A0000),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _rejectionReason != null &&
                                        _rejectionReason!.isNotEmpty
                                    ? 'Reason: ${_rejectionReason!}'
                                    : 'Please review your information and re-apply.',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: Colors.black87,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: ElevatedButton(
                                  onPressed: _startReapplication,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF003B73),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 8),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    elevation: 0,
                                  ),
                                  child: Text(
                                    'Re-apply Now',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Unverified account notice
              if (!_isVerified)
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  padding: const EdgeInsets.all(12),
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
                    border: Border.all(
                      color: Colors.orange.withValues(alpha: 0.2),
                    ),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 6,
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.info_outline,
                                    color: Colors.orange,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    'Account Not Verified',
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF7A4A00),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'You will not receive bookings until your account is verified. The availability toggle will be enabled once you are verified.',
                                style: GoogleFonts.poppins(
                                  fontSize: 12,
                                  color: Colors.black87,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Stats Summary
              Container(
                margin: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    _buildStatCard(
                      'Today\'s Jobs',
                      _todayJobsCount.toString(),
                      Icons.work_outline,
                      const Color(0xFF003B73),
                    ),
                    const SizedBox(width: 12),
                    _buildStatCard(
                      'Pending',
                      _newBookingsCount.toString(),
                      Icons.pending_outlined,
                      Colors.orange,
                    ),
                  ],
                ),
              ),

              // Upcoming Jobs
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Upcoming Jobs',
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    // Show note for unverified users
                    if (!_isVerified)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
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
                  ],
                ),
              ),

              if (_isLoading)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: List.generate(
                      3,
                      (index) => Shimmer.fromColors(
                        baseColor: Colors.grey[300]!,
                        highlightColor: Colors.grey[100]!,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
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
                              Container(
                                padding: const EdgeInsets.all(20),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          width: 80,
                                          height: 24,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(20),
                                          ),
                                        ),
                                        Container(
                                          width: 60,
                                          height: 20,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 16),
                                    Container(
                                      width: 120,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Container(
                                          width: 36,
                                          height: 36,
                                          decoration: const BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              width: 60,
                                              height: 12,
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Container(
                                              width: 120,
                                              height: 16,
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Container(
                                          width: 36,
                                          height: 36,
                                          decoration: const BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              width: 60,
                                              height: 12,
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Container(
                                              width: 200,
                                              height: 16,
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                height: 1,
                                color: Colors.white,
                              ),
                              SizedBox(
                                height: 48,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Container(
                                        alignment: Alignment.center,
                                        child: Container(
                                          width: 60,
                                          height: 16,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      height: 48,
                                      width: 1,
                                      color: Colors.white,
                                    ),
                                    Expanded(
                                      child: Container(
                                        alignment: Alignment.center,
                                        child: Container(
                                          width: 60,
                                          height: 16,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else if (_upcomingJobs.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.event_busy,
                            size: 64, color: Colors.grey[400]),
                        const SizedBox(height: 16),
                        Text(
                          'No upcoming jobs',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _upcomingJobs.length,
                  padding: const EdgeInsets.all(16),
                  itemBuilder: (context, index) {
                    final job = _upcomingJobs[index];
                    return _buildJobCard(job);
                  },
                ),

              // Quick Actions
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Quick Actions',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.start,
                      children: [
                        _buildQuickAction(
                          'Update\nAvailability',
                          Icons.access_time_outlined,
                          () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const WorkingHoursScreen(),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 12),
                        _buildQuickAction(
                          'Service\nPricing',
                          Icons.payments_outlined,
                          () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const PricingScreen(),
                              ),
                            );
                          },
                        ),
                        const SizedBox(width: 12),
                        _buildQuickAction(
                          'Performance\nStats',
                          Icons.insights_outlined,
                          () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const PerformanceStatsScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Tips & Resources
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF003B73).withValues(alpha: 0.05),
                        const Color(0xFF003B73).withValues(alpha: 0.02),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF003B73).withValues(alpha: 0.1),
                    ),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF003B73)
                                  .withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.tips_and_updates_outlined,
                              color: const Color(0xFF003B73),
                              size: 16,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Pro Tip',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF003B73),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Complete jobs on time to improve your rating and get more clients.',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: Colors.black87,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const WorkerTipsScreen(),
                                ),
                              );
                            },
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'More Tips',
                                  style: GoogleFonts.poppins(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF003B73),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.arrow_forward,
                                  color: Color(0xFF003B73),
                                  size: 14,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatCard(
      String title, String value, IconData icon, Color color) {
    return Expanded(
      child: Container(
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
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color.withValues(alpha: 0.8), size: 20),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF003B73),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDeclineDialog(String jobId) {
    final TextEditingController reasonController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Decline Booking',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            color: const Color(0xFF003B73),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Please provide a reason for declining this booking:',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reasonController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: 'Enter reason here...',
                hintStyle: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey[400],
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Cancel',
              style: GoogleFonts.poppins(
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              final reason = reasonController.text.trim();
              if (reason.isEmpty) {
                Fluttertoast.showToast(
                  msg: 'Please enter a reason',
                  backgroundColor: Colors.red,
                  textColor: Colors.white,
                );
                return;
              }
              Navigator.pop(context);
              _updateJobStatus(jobId, 'Declined', reason: reason);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              'Decline',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildJobCard(Map<String, dynamic> job) {
    final bool isProcessing = _processingJobId == job['id'];

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFFFB300),
          width: 1.8,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFFB300).withValues(alpha: 0.18),
            blurRadius: 12,
            spreadRadius: 0,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Left amber accent bar
              Container(
                width: 5,
                color: const Color(0xFFFFB300),
              ),
              // Card body
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Info section ──────────────────────────────────
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Job type + status badge + price
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  job['jobType'] ?? 'Service',
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF003B73),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color:
                                      Colors.orange.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: Colors.orange
                                        .withValues(alpha: 0.5),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.schedule,
                                        size: 11, color: Colors.orange),
                                    const SizedBox(width: 3),
                                    Text(
                                      'Pending',
                                      style: GoogleFonts.poppins(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.orange[800],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'P${job['price']}',
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF003B73),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _buildInfoRow(
                            Icons.person_outline,
                            job['customerName'] ?? 'Unknown Customer',
                          ),
                          const SizedBox(height: 8),
                          _buildInfoRow(
                            Icons.location_on_outlined,
                            job['address'] ?? '',
                            maxLines: 1,
                          ),
                          const SizedBox(height: 8),
                          // Map snapshot
                          if (job['mapSnapshotUrl'] != null) ...[
                            Container(
                              height: 120,
                              width: double.infinity,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border:
                                    Border.all(color: Colors.grey[200]!),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(
                                  job['mapSnapshotUrl'],
                                  fit: BoxFit.cover,
                                  errorBuilder:
                                      (context, error, stackTrace) =>
                                          Container(
                                    color: Colors.grey[100],
                                    child: Center(
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.map_outlined,
                                              color: Colors.grey[400],
                                              size: 32),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Map not available',
                                            style: GoogleFonts.poppins(
                                              fontSize: 12,
                                              color: Colors.grey[500],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          _buildInfoRow(
                            Icons.access_time_outlined,
                            job['date'] ?? '',
                          ),
                          if (job['notes'] != null &&
                              job['notes'].toString().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            _buildInfoRow(
                              Icons.note_alt_outlined,
                              job['notes'].toString(),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // ── Divider ───────────────────────────────────────
                    const Divider(height: 1),

                    // ── Action buttons ────────────────────────────────
                    if (isProcessing)
                      Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        color: Colors.grey[50],
                        child: Center(
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor:
                                      AlwaysStoppedAnimation<Color>(
                                    const Color(0xFF003B73),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Processing...',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.grey[800],
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    else if (_workStatus == 'Busy')
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            vertical: 12, horizontal: 16),
                        color: Colors.orange.withValues(alpha: 0.08),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.info_outline,
                                color: Colors.orange[800], size: 18),
                            const SizedBox(width: 8),
                            Text(
                              'You have an active job. Complete it first.',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Colors.orange[800],
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () =>
                                  _showDeclineDialog(job['id']),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 12),
                                shape: const RoundedRectangleBorder(
                                  borderRadius: BorderRadius.only(
                                    bottomLeft: Radius.circular(12),
                                  ),
                                ),
                              ),
                              child: Text(
                                'Decline',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.red[700],
                                ),
                              ),
                            ),
                          ),
                          Container(
                              height: 40,
                              width: 1,
                              color: Colors.grey[200]),
                          Expanded(
                            child: TextButton(
                              onPressed: () => _updateJobStatus(
                                  job['id'], 'Confirmed'),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 12),
                                shape: const RoundedRectangleBorder(
                                  borderRadius: BorderRadius.only(
                                    bottomRight: Radius.circular(12),
                                  ),
                                ),
                              ),
                              child: Text(
                                'Accept',
                                style: GoogleFonts.poppins(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.green[700],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text, {int maxLines = 2}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 16,
          color: Colors.grey[600],
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: Colors.black87,
              height: 1.4,
            ),
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickAction(String title, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 96,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFF003B73).withValues(alpha: 0.1),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF003B73).withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: const Color(0xFF003B73),
                size: 20,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
                height: 1.2,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
