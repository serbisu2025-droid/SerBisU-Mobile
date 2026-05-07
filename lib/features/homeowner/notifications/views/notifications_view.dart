import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:unicons/unicons.dart';
import 'package:shimmer/shimmer.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:convert';
import 'dart:async';
import 'package:lottie/lottie.dart';
import '../../booking/widgets/booking_rating_dialog_helper.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _notifications = [];
  StreamSubscription<QuerySnapshot>? _notificationsSubscription;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
    _setupNotificationsListener();
  }

  @override
  void dispose() {
    _notificationsSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Mark all notifications as read when the screen is displayed
    _markAllNotificationsAsRead();
  }

  void _setupNotificationsListener() {
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;

      debugPrint('Setting up notifications listener for user: $userId');

      _notificationsSubscription = FirebaseFirestore.instance
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .orderBy('timestamp', descending: true)
          .snapshots()
          .listen((snapshot) {
        debugPrint(
            'Notifications updated: received ${snapshot.docs.length} notifications');

        // Debug all notification documents
        for (int i = 0; i < snapshot.docs.length; i++) {
          final doc = snapshot.docs[i];
          final data = doc.data();
          debugPrint('=== Notification #$i ===');
          debugPrint('ID: ${doc.id}');
          debugPrint('Type: ${data['type']}');
          debugPrint('Title: ${data['title']}');
          debugPrint('Message: ${data['message']}');
          debugPrint('Is Read: ${data['isRead']}');
          debugPrint('Action Data: ${data['actionData']}');
          if (data['actionData'] != null) {
            debugPrint('Action Data Type: ${data['actionData'].runtimeType}');
          }
          debugPrint('====================');
        }

        // Check if there are any rating requests
        if (snapshot.docs.isNotEmpty) {
          final hasRatingRequests = snapshot.docs.any((doc) {
            final data = doc.data();
            final type = data['type'];
            return type == 'rating_request';
          });

          debugPrint('Has rating requests: $hasRatingRequests');
        }

        // Only update if mounted to avoid setState after dispose
        if (mounted) {
          setState(() {
            _notifications = snapshot.docs.map((doc) {
              final data = doc.data();
              final actionData = data['actionData'];
              if (data['type'] == 'rating_request') {
                debugPrint('Rating request data: ${data.toString()}');
                if (actionData != null) {
                  debugPrint('Action data: $actionData');
                  debugPrint('Action data type: ${actionData.runtimeType}');
                }
              }

              try {
                return {
                  'id': doc.id,
                  'type': data['type'] ?? 'general',
                  'title': data['title'] ?? '',
                  'message': data['message'] ?? '',
                  'timestamp':
                      data['timestamp'] as Timestamp? ?? Timestamp.now(),
                  'isRead': data['isRead'] ?? false,
                  'actionData': actionData,
                };
              } catch (e) {
                debugPrint('Error processing notification data: $e');
                // Return a default notification if there's an error processing the data
                return {
                  'id': doc.id,
                  'type': 'general',
                  'title': 'Notification',
                  'message': 'You have a new notification',
                  'timestamp': Timestamp.now(),
                  'isRead': false,
                  'actionData': null,
                };
              }
            }).toList();
            _isLoading = false;
          });
        }
      }, onError: (error) {
        debugPrint('Error in notification listener: $error');
      });
    } catch (e) {
      debugPrint('Error setting up notifications listener: $e');
    }
  }

  Future<void> _loadNotifications() async {
    setState(() => _isLoading = true);
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;

      debugPrint('Loading notifications for user: $userId');

      final snapshot = await FirebaseFirestore.instance
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .orderBy('timestamp', descending: true)
          .get();

      debugPrint('Loaded ${snapshot.docs.length} notifications');

      // Debug all notification documents
      for (int i = 0; i < snapshot.docs.length; i++) {
        final doc = snapshot.docs[i];
        final data = doc.data();
        debugPrint('=== LOAD Notification #$i ===');
        debugPrint('ID: ${doc.id}');
        debugPrint('Type: ${data['type']}');
        debugPrint('Title: ${data['title']}');
        debugPrint('Message: ${data['message']}');
        debugPrint('Is Read: ${data['isRead']}');
        debugPrint('Action Data: ${data['actionData']}');
        if (data['actionData'] != null) {
          debugPrint('Action Data Type: ${data['actionData'].runtimeType}');
        }
        debugPrint('====================');
      }

      if (mounted) {
        setState(() {
          _notifications = snapshot.docs.map((doc) {
            final data = doc.data();
            return {
              'id': doc.id,
              'type': data['type'] ?? 'general',
              'title': data['title'] ?? '',
              'message': data['message'] ?? '',
              'timestamp': data['timestamp'] as Timestamp,
              'isRead': data['isRead'] ?? false,
              'actionData': data['actionData'],
            };
          }).toList();
        });
      }
    } catch (e) {
      debugPrint('Error loading notifications: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _markAllNotificationsAsRead() async {
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;

      // Get all unread notifications for the user
      final snapshot = await FirebaseFirestore.instance
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .where('isRead', isEqualTo: false)
          .get();

      debugPrint('Marking ${snapshot.docs.length} notifications as read');

      if (snapshot.docs.isEmpty) return;

      // Create a batch update to mark all as read
      final batch = FirebaseFirestore.instance.batch();
      for (final doc in snapshot.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      await batch.commit();

      // Update local state
      if (mounted) {
        setState(() {
          for (final notification in _notifications) {
            notification['isRead'] = true;
          }
        });
      }
    } catch (e) {
      debugPrint('Error marking all notifications as read: $e');
    }
  }

  Future<void> _markAsRead(String notificationId) async {
    try {
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(notificationId)
          .update({'isRead': true});

      if (mounted) {
        setState(() {
          final index =
              _notifications.indexWhere((n) => n['id'] == notificationId);
          if (index != -1) {
            _notifications[index]['isRead'] = true;
          }
        });
      }
    } catch (e) {
      debugPrint('Error marking notification as read: $e');
    }
  }

  Future<void> _deleteNotification(String notificationId) async {
    try {
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(notificationId)
          .delete();

      if (mounted) {
        setState(() {
          _notifications.removeWhere((n) => n['id'] == notificationId);
        });

        Fluttertoast.showToast(
          msg: 'Notification removed',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: const Color(0xFF003B73),
          textColor: Colors.white,
        );
      }
    } catch (e) {
      debugPrint('Error deleting notification: $e');
    }
  }

  Future<void> _clearAllNotifications() async {
    final currentContext = context;
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) return;

      // Get all notifications for this user
      final snapshot = await FirebaseFirestore.instance
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .get();

      // Delete each notification
      final batch = FirebaseFirestore.instance.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();

      setState(() {
        _notifications.clear();
      });

      if (mounted && currentContext.mounted) {
        Navigator.pop(currentContext); // Close dialog
        Fluttertoast.showToast(
          msg: 'All notifications cleared',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.BOTTOM,
          backgroundColor: Colors.green,
          textColor: Colors.white,
        );
      }
    } catch (e) {
      debugPrint('Error clearing notifications: $e');
      if (mounted && currentContext.mounted) {
        Navigator.pop(currentContext); // Close dialog
        // Clear notifications error handled silently
      }
    }
  }

  IconData _getNotificationIcon(String type) {
    switch (type) {
      case 'booking':
        return UniconsLine.calendar_alt;
      case 'message':
        return UniconsLine.comment_dots;
      case 'service':
        return UniconsLine.wrench;
      case 'payment':
        return UniconsLine.money_bill;
      case 'rating_request':
        return UniconsLine.star;
      default:
        return UniconsLine.bell;
    }
  }

  Color _getNotificationColor(String type) {
    switch (type) {
      case 'booking':
        return Colors.blue;
      case 'message':
        return Colors.green;
      case 'service':
        return Colors.orange;
      case 'payment':
        return Colors.purple;
      case 'rating_request':
        return Colors.amber;
      default:
        return Colors.grey;
    }
  }

  void _handleNotificationTap(Map<String, dynamic> notification) async {
    debugPrint('Notification tapped: ${notification['type']}');
    // Mark as read first
    await _markAsRead(notification['id']);

    if (!mounted) return;

    // Handle the notification based on its type
    final type = notification['type'];
    final actionData = notification['actionData'];

    debugPrint(
        'Notification type: $type, Action data: $actionData (${actionData.runtimeType})');

    if (type == 'rating_request' && actionData != null) {
      Map<String, dynamic> actionDataMap;

      // Handle different types of actionData (Map or String)
      if (actionData is Map) {
        debugPrint('ActionData is a Map');
        actionDataMap = Map<String, dynamic>.from(actionData);
      } else if (actionData is String) {
        debugPrint('ActionData is a String, trying to parse');
        // Try to parse string to map if needed
        try {
          actionDataMap =
              Map<String, dynamic>.from(json.decode(actionData) as Map);
        } catch (e) {
          debugPrint('Failed to parse actionData string: $e');
          return;
        }
      } else {
        debugPrint('Unsupported actionData type: ${actionData.runtimeType}');
        // Try to handle even if not the expected type
        actionDataMap = {
          'bookingId': notification['id'],
          'requiresRating': true
        };
      }

      // Log all keys and values in actionDataMap
      actionDataMap.forEach((key, value) {
        debugPrint('ActionData[$key] = $value (${value.runtimeType})');
      });

      final requiresRating = actionDataMap['requiresRating'];
      final bookingId = actionDataMap['bookingId'];

      debugPrint(
          'Requires rating: $requiresRating (${requiresRating.runtimeType}), Booking ID: $bookingId');

      // Handle both boolean and string 'true'
      final shouldRate = requiresRating == true || requiresRating == 'true';

      if (shouldRate && bookingId != null) {
        debugPrint('Showing rating dialog for booking: $bookingId');
        BookingRatingDialogHelper.showRatingDialog(context, bookingId as String,
            onSuccess: () async {
          // Refresh list
          _loadNotifications();

          // Delete the notification
          try {
            await FirebaseFirestore.instance
                .collection('notifications')
                .doc(notification['id'])
                .delete();
            debugPrint('Deleted notification ${notification['id']}');
          } catch (e) {
            debugPrint('Error deleting notification: $e');
          }
        });
      } else {
        debugPrint('Rating not required or bookingId is null');
      }
    } else if (type == 'booking' && actionData != null) {
      // Handle booking notifications if needed
      debugPrint('Booking notification tapped');
    }
    // Handle other notification types as needed
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFF003B73),
        elevation: 0,
        title: Text(
          'Notifications',
          style: GoogleFonts.poppins(
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontSize: 22,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadNotifications,
        color: const Color(0xFF003B73),
        child: _isLoading
            ? _buildLoadingShimmer()
            : _notifications.isEmpty
                ? _buildEmptyState()
                : Column(
                    children: [
                      // Header with count and date grouping
                      Container(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '${_notifications.length} Notification${_notifications.length != 1 ? 's' : ''}',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey[700],
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  UniconsLine.sort,
                                  size: 16,
                                  color: const Color(0xFF003B73),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Latest first',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: const Color(0xFF003B73),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      // Notifications list - using Expanded with ListView for better scrolling
                      Expanded(
                        child: ListView.builder(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.only(bottom: 20),
                          itemCount: _notifications.length,
                          itemBuilder: (context, index) {
                            final notification = _notifications[index];

                            // Add date headers
                            final bool showHeader = index == 0 ||
                                !_isSameDay(
                                    _notifications[index]['timestamp'].toDate(),
                                    _notifications[index - 1]['timestamp']
                                        .toDate());

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (showHeader)
                                  Padding(
                                    padding:
                                        const EdgeInsets.fromLTRB(8, 16, 8, 8),
                                    child: Text(
                                      _formatDateHeader(_notifications[index]
                                              ['timestamp']
                                          .toDate()),
                                      style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF003B73),
                                      ),
                                    ),
                                  ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 4),
                                  child: _buildNotificationCard(notification),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }

  // Helper method to check if two dates are the same day
  bool _isSameDay(DateTime date1, DateTime date2) {
    return date1.year == date2.year &&
        date1.month == date2.month &&
        date1.day == date2.day;
  }

  // Format date header
  String _formatDateHeader(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final dateToCheck = DateTime(date.year, date.month, date.day);

    if (dateToCheck == today) {
      return 'Today';
    } else if (dateToCheck == yesterday) {
      return 'Yesterday';
    } else if (now.difference(date).inDays < 7) {
      // Return day name for dates within the last week
      final List<String> weekdays = [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday'
      ];
      return weekdays[date.weekday - 1]; // weekday is 1-7, array is 0-6
    } else {
      // Format date for older notifications
      return '${date.day} ${_getMonthName(date.month)} ${date.year != now.year ? date.year : ''}';
    }
  }

  // Get month name
  String _getMonthName(int month) {
    const List<String> months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December'
    ];
    return months[month - 1]; // month is 1-12, array is 0-11
  }

  Widget _buildNotificationCard(Map<String, dynamic> notification) {
    final color = _getNotificationColor(notification['type']);
    final icon = _getNotificationIcon(notification['type']);
    final timestamp = notification['timestamp'] as Timestamp;
    final timeAgo = timeago.format(timestamp.toDate());
    final isRead = notification['isRead'] as bool;
    final type = notification['type'] as String;

    // Special styling for rating requests
    final isRatingRequest = type == 'rating_request';

    return Dismissible(
      key: Key(notification['id']),
      background: Container(
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        decoration: BoxDecoration(
          color: Colors.red.shade50,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.red.shade200, width: 1),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              UniconsLine.trash_alt,
              color: Colors.black,
              size: 24,
            ),
            const SizedBox(height: 4),
            Text(
              'Delete',
              style: GoogleFonts.poppins(
                color: Colors.black,
                fontWeight: FontWeight.w500,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
      direction: DismissDirection.endToStart,
      onDismissed: (direction) {
        _deleteNotification(notification['id']);
      },
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 1),
            ),
          ],
          border: isRatingRequest
              ? Border.all(color: Colors.amber, width: isRead ? 1 : 2)
              : !isRead
                  ? Border.all(
                      color: const Color(0xFF003B73).withValues(alpha: 0.3),
                      width: 1)
                  : null,
        ),
        child: Material(
          color: isRead ? Colors.white : const Color(0xFFF0F8FF),
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            onTap: () => _handleNotificationTap(notification),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Icon with animated container
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: isRead ? 0.1 : 0.15),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: color.withValues(alpha: isRead ? 0.3 : 0.5),
                        width: isRead ? 1 : 1.5,
                      ),
                      boxShadow: isRead
                          ? []
                          : [
                              BoxShadow(
                                color: color.withValues(alpha: 0.2),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              ),
                            ],
                    ),
                    child: Icon(
                      icon,
                      color: color,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Title row with badges - fixed overflow issue
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                notification['title'],
                                style: GoogleFonts.poppins(
                                  fontSize: 14,
                                  fontWeight: isRead
                                      ? FontWeight.w500
                                      : FontWeight.w600,
                                  color: isRead
                                      ? Colors.black87
                                      : const Color(0xFF003B73),
                                ),
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (isRatingRequest)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.amber,
                                  borderRadius: BorderRadius.circular(8),
                                  boxShadow: [
                                    BoxShadow(
                                      color:
                                          Colors.amber.withValues(alpha: 0.3),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      UniconsLine.star,
                                      color: Colors.white,
                                      size: 8,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      'RATE',
                                      style: GoogleFonts.poppins(
                                        fontSize: 8,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                        letterSpacing: 0.3,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else if (!isRead)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF003B73),
                                  borderRadius: BorderRadius.circular(8),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF003B73)
                                          .withValues(alpha: 0.2),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  'NEW',
                                  style: GoogleFonts.poppins(
                                    fontSize: 8,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        // Message with better styling and overflow protection
                        Text(
                          notification['message'],
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            height: 1.4,
                            color: isRead ? Colors.grey[700] : Colors.black87,
                            fontWeight:
                                isRead ? FontWeight.normal : FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 2,
                        ),
                        const SizedBox(height: 8),
                        // Time ago with better styling
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 8,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  UniconsLine.clock,
                                  size: 14,
                                  color: Colors.grey[500],
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  timeAgo,
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    color: Colors.grey[500],
                                  ),
                                ),
                              ],
                            ),
                            // Action hint
                            if (!isRead)
                              Text(
                                'Tap to view',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: const Color(0xFF003B73),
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
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(24),
        margin: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 20,
              offset: const Offset(0, 5),
              spreadRadius: 1,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Lottie.asset(
              'assets/lottie/No Item Found.json',
              width: 250,
              height: 250,
              fit: BoxFit.contain,
            ),
            const SizedBox(height: 28),
           Text(
                  'No Notifications',
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF003B73),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'There are no notifications for this day',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: Colors.grey[600],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingShimmer() {
    return Column(
      children: [
        // Header shimmer
        Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 120,
                  height: 16,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                Container(
                  width: 80,
                  height: 16,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ],
            ),
          ),
        ),

        // Notifications list shimmer
        Expanded(
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 20),
            itemCount: 5,
            itemBuilder: (context, index) {
              return Shimmer.fromColors(
                baseColor: Colors.grey[300]!,
                highlightColor: Colors.grey[100]!,
                child: Container(
                  margin:
                      const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  width: 150,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                Container(
                                  width: 60,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              height: 14,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              width: 200,
                              height: 14,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: 100,
                              height: 12,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
