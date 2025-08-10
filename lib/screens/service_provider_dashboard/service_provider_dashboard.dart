import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../widgets/service_provider_nav_bar.dart';
import 'sp_jobs_screen.dart';
import 'sp_messages_screen.dart';
import 'sp_profile_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'working_hours_screen.dart';
import 'pricing_screen.dart';
import 'performance_stats_screen.dart';
import 'package:shimmer/shimmer.dart';
import 'dart:async';
import '../../services/notification_service.dart';
import '../../utils/ui_mode_service.dart';
import '../../utils/back_button_handler.dart';

class ServiceProviderDashboard extends StatefulWidget {
  const ServiceProviderDashboard({super.key});

  @override
  State<ServiceProviderDashboard> createState() =>
      _ServiceProviderDashboardState();
}

class _ServiceProviderDashboardState extends State<ServiceProviderDashboard> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  final PageController _pageController = PageController();
  StreamSubscription<QuerySnapshot>? _bookingsSubscription;
  bool _hasNewBookings = false;

  // Initialize _screens directly
  final List<Widget> _screens = [
    const SPHomeScreen(),
    const SPJobsScreen(),
    const SPMessagesScreen(),
    const SPProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _checkForNewBookings();
    WidgetsBinding.instance.addObserver(this);
    
    // Ensure fullscreen mode is set
    UIModeService().setFullScreenMode();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Ensure fullscreen mode is maintained when dependencies change
    UIModeService().setFullScreenMode();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed) {
      // Ensure fullscreen mode when app is resumed
      UIModeService().setFullScreenMode();
    }
  }

  void _checkForNewBookings() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    _bookingsSubscription = FirebaseFirestore.instance
        .collection('bookings')
        .where('providerId', isEqualTo: currentUser.uid)
        .where('status', isEqualTo: 'Pending')
        .where('notificationSent', isEqualTo: false)
        .snapshots()
        .listen((snapshot) {
          if (snapshot.docs.isNotEmpty) {
            setState(() {
              _hasNewBookings = true;
            });
            
            // Mark the newest booking with notification sent
            if (snapshot.docs.isNotEmpty) {
              // Get the most recent booking
              final latestDoc = snapshot.docs.first;
              
              // Send a local notification
              NotificationService().sendLocalNotification(
                title: 'New Booking Request',
                body: 'You have a new ${latestDoc['jobType']} booking request from ${latestDoc['customerName']}',
                data: {
                  'type': 'booking_request',
                  'bookingId': latestDoc.id,
                },
              );
              
              // Mark notification as sent
              FirebaseFirestore.instance
                .collection('bookings')
                .doc(latestDoc.id)
                .update({'notificationSent': true});
            }
          }
        });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _bookingsSubscription?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Ensure fullscreen mode is set when building the widget
    UIModeService().setFullScreenMode();
    
    return BackButtonHandler(
      child: Scaffold(
        backgroundColor: Colors.grey[50],
        body: PageView.builder(
          controller: _pageController,
          itemCount: _screens.length,
          onPageChanged: (index) {
            setState(() {
              _selectedIndex = index;
              if (index == 1) { // Jobs screen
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
                    alignment:
                        value >= 0 ? Alignment.centerRight : Alignment.centerLeft,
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
        bottomNavigationBar: ServiceProviderNavBar(
          selectedIndex: _selectedIndex,
          onItemSelected: (index) {
            setState(() {
              _selectedIndex = index;
              if (index == 1) { // Jobs screen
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

// Home Screen for Service Providers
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

  @override
  void initState() {
    super.initState();
    _loadUpcomingJobs();
    _checkNewBookings();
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
          .where('providerId', isEqualTo: currentUser.uid)
          .where('status', isEqualTo: 'Pending')
          .where('bookingDetails.date', isGreaterThanOrEqualTo: today)
          .where('bookingDetails.date', isLessThan: tomorrow)
          .get();

      setState(() {
        _todayJobsCount = todayJobsSnapshot.docs.length;
      });

      // Get pending bookings
      final bookingsSnapshot = await FirebaseFirestore.instance
          .collection('bookings')
          .where('providerId', isEqualTo: currentUser.uid)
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
          'price': data['price']?.toString().replaceAll('₱', '').replaceAll('P', '') ?? '0.00',
          'status': data['status'] ?? 'Pending',
          'notes': data['notes'],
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

  void _checkNewBookings() {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;
    
    // Listen for new bookings that haven't been shown yet
    FirebaseFirestore.instance
        .collection('bookings')
        .where('providerId', isEqualTo: currentUser.uid)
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

  Future<void> _updateJobStatus(String jobId, String status, {String? reason}) async {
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
      final providerId = jobData['providerId'];
      final customerName = jobData['customerName'];
      final jobType = jobData['jobType'] ?? 'Service';

      // Update job status
      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(jobId)
          .update({
            'status': status,
            if (reason != null) 'reason': reason,
            'updatedAt': FieldValue.serverTimestamp(),
          });
      
      // Create notification for the homeowner
      // Get provider details for the notification
      final providerDoc = await FirebaseFirestore.instance
          .collection('service_providers')
          .doc(currentUser.uid)
          .get();
      
      if (providerDoc.exists) {
        final providerData = providerDoc.data() as Map<String, dynamic>;
        final personalInfo = providerData['personalInfo'] as Map<String, dynamic>?;
        final providerName = personalInfo?['fullName'] ?? 'Service Provider';
        
        // Create notification title and message based on status
        String notificationTitle;
        String notificationMessage;
        String notificationType = 'booking';
        
        if (status == 'Confirmed') {
          notificationTitle = 'Booking Confirmed';
          notificationMessage = '$providerName has accepted your $jobType booking request.';
        } else if (status == 'Cancelled' || status == 'Declined') {
          notificationTitle = 'Booking Declined';
          notificationMessage = '$providerName has declined your $jobType booking request.';
          if (reason != null && reason.isNotEmpty) {
            notificationMessage += ' Reason: $reason';
          }
        } else {
          notificationTitle = 'Booking Update';
          notificationMessage = 'Your $jobType booking status has been updated to $status.';
        }
        
        // Add notification to Firestore
        await FirebaseFirestore.instance.collection('notifications').add({
          'userId': customerId,
          'title': notificationTitle,
          'message': notificationMessage,
          'type': notificationType,
          'timestamp': FieldValue.serverTimestamp(),
          'isRead': false,
          'actionData': {
            'bookingId': jobId,
            'status': status,
          },
        });
      }
      
      // If job is accepted, increment the orders count
      if (status == 'Confirmed') {
        // Get provider reference
        final providerRef = FirebaseFirestore.instance
            .collection('service_providers')
            .doc(currentUser.uid);
            
        // Get current orders count
        final providerDoc = await providerRef.get();
        final currentOrders = (providerDoc.data()?['orders'] as num?)?.toInt() ?? 0;
        
        // Increment orders count
        await providerRef.update({
          'orders': currentOrders + 1,
        });
      }
      
      // Create chat room if job is accepted
      if (status == 'Confirmed') {
        // Check if chat room already exists
        final chatRoomQuery = await FirebaseFirestore.instance
            .collection('chat_rooms')
            .where('jobId', isEqualTo: jobId)
            .get();

        if (chatRoomQuery.docs.isEmpty) {
          // Get provider details
          final providerDoc = await FirebaseFirestore.instance
              .collection('service_providers')
              .doc(currentUser.uid)
              .get();
          
          if (!providerDoc.exists) {
            setState(() {
              _processingJobId = null;
            });
            return;
          }

          final providerData = providerDoc.data() as Map<String, dynamic>;
          
          // Get fullName from personalInfo object
          final personalInfo = providerData['personalInfo'] as Map<String, dynamic>?;
          if (personalInfo == null || !personalInfo.containsKey('fullName') || personalInfo['fullName'] == null || personalInfo['fullName'].toString().isEmpty) {
            setState(() {
              _processingJobId = null;
            });
            return;
          }

          final providerName = personalInfo['fullName'];
          final providerProfilePic = providerData['profileImage'];

          // Get customer details
          final customerDoc = await FirebaseFirestore.instance
              .collection('homeowners')
              .doc(customerId)
              .get();
          
          final customerData = customerDoc.data() as Map<String, dynamic>;
          final customerProfilePic = customerData['profileImage'];
          
          // Create new chat room
          await FirebaseFirestore.instance
              .collection('chat_rooms')
              .add({
                'jobId': jobId,
                'customerId': customerId,
                'providerId': providerId,
                'createdAt': FieldValue.serverTimestamp(),
                'lastMessage': 'Chat room created',
                'lastMessageTime': FieldValue.serverTimestamp(),
                'customerName': customerName,
                'customerProfilePic': customerProfilePic,
                'providerName': providerName,
                'providerProfilePic': providerProfilePic,
              });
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        title: Row(
          children: [
            Image.asset('assets/fixit_logo.png', height: 28),
            const SizedBox(width: 12),
            Text(
              'Dashboard',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF003B73),
              ),
            ),
            const Spacer(),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadUpcomingJobs,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // New Booking Requests Banner (if there are any)
              if (_newBookingsCount > 0)
                GestureDetector(
                  onTap: () {
                    if (mounted && context.mounted) {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const SPJobsScreen(),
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
                          const Color(0xFF003B73).withOpacity(0.05),
                          const Color(0xFF003B73).withOpacity(0.1),
                        ],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFF003B73).withOpacity(0.1),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF003B73).withOpacity(0.1),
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
                child: Text(
                  'Upcoming Jobs',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ),

              if (_isLoading)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: List.generate(3, (index) => 
                      Shimmer.fromColors(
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
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Container(
                                          width: 80,
                                          height: 24,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(20),
                                          ),
                                        ),
                                        Container(
                                          width: 60,
                                          height: 20,
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(6),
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
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              width: 60,
                                              height: 12,
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Container(
                                              width: 120,
                                              height: 16,
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius: BorderRadius.circular(4),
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
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Container(
                                              width: 60,
                                              height: 12,
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Container(
                                              width: 200,
                                              height: 16,
                                              decoration: BoxDecoration(
                                                color: Colors.white,
                                                borderRadius: BorderRadius.circular(4),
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
                                            borderRadius: BorderRadius.circular(4),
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
                                            borderRadius: BorderRadius.circular(4),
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
                                builder: (context) => const WorkingHoursScreen(),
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
                                builder: (context) => const PerformanceStatsScreen(),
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
                        const Color(0xFF003B73).withOpacity(0.05),
                        const Color(0xFF003B73).withOpacity(0.02),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF003B73).withOpacity(0.1),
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
                              color: const Color(0xFF003B73).withOpacity(0.1),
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
                              // Navigate to tips screen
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
                Icon(icon, color: color.withOpacity(0.8), size: 20),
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

  Widget _buildJobCard(Map<String, dynamic> job) {
    Color statusColor = Colors.orange;
    final bool isProcessing = _processingJobId == job['id'];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.schedule,
                            size: 14,
                            color: statusColor,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Pending',
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Text(
                      'P${job['price']}',
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF003B73),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  job['jobType'],
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 12),
                _buildInfoRow(
                  Icons.person_outline,
                  job['customerName'] ?? 'Unknown Customer',
                ),
                const SizedBox(height: 8),
                _buildInfoRow(
                  Icons.location_on_outlined,
                  job['address'],
                  maxLines: 1,
                ),
                const SizedBox(height: 8),
                _buildInfoRow(
                  Icons.access_time_outlined,
                  job['date'],
                ),
                if (job['notes'] != null && job['notes'].toString().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _buildInfoRow(
                    Icons.note_alt_outlined,
                    job['notes'].toString(),
                  ),
                ],
              ],
            ),
          ),
          const Divider(height: 1),
          if (isProcessing)
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(12),
                  bottomRight: Radius.circular(12),
                ),
              ),
              child: Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(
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
          else
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () {
                      _updateJobStatus(job['id'], 'Cancelled', reason: 'Service provider declined');
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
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
                  color: Colors.grey[200],
                ),
                Expanded(
                  child: TextButton(
                    onPressed: () {
                      _updateJobStatus(job['id'], 'Confirmed');
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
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
            color: const Color(0xFF003B73).withOpacity(0.1),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF003B73).withOpacity(0.1),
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
