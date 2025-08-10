import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:unicons/unicons.dart';
import 'package:shimmer/shimmer.dart';
import 'dart:convert';
import 'dart:async';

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
        debugPrint('Notifications updated: received ${snapshot.docs.length} notifications');
        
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
                  'timestamp': data['timestamp'] as Timestamp? ?? Timestamp.now(),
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
          final index = _notifications.indexWhere((n) => n['id'] == notificationId);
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
    final currentContext = context;
    try {
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(notificationId)
          .delete();

      if (mounted) {
        setState(() {
          _notifications.removeWhere((n) => n['id'] == notificationId);
        });
        
        if (currentContext.mounted) {
          ScaffoldMessenger.of(currentContext).showSnackBar(
            SnackBar(
              content: Text(
                'Notification removed',
                style: GoogleFonts.poppins(),
              ),
              backgroundColor: const Color(0xFF003B73),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              margin: const EdgeInsets.all(10),
              duration: const Duration(seconds: 2),
            ),
          );
        }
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
        ScaffoldMessenger.of(currentContext).showSnackBar(
          SnackBar(
            content: Text(
              'All notifications cleared',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(10),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error clearing notifications: $e');
      if (mounted && currentContext.mounted) {
        Navigator.pop(currentContext); // Close dialog
        ScaffoldMessenger.of(currentContext).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to clear notifications',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(10),
            duration: const Duration(seconds: 2),
          ),
        );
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
    
    debugPrint('Notification type: $type, Action data: $actionData (${actionData.runtimeType})');
    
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
          actionDataMap = Map<String, dynamic>.from(
            json.decode(actionData) as Map
          );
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
      
      debugPrint('Requires rating: $requiresRating (${requiresRating.runtimeType}), Booking ID: $bookingId');
      
      // Handle both boolean and string 'true'
      final shouldRate = requiresRating == true || requiresRating == 'true';
      
      if (shouldRate && bookingId != null) {
        debugPrint('Showing rating dialog for booking: $bookingId');
        _showRatingDialog(bookingId as String);
      } else {
        debugPrint('Rating not required or bookingId is null');
      }
    } else if (type == 'booking' && actionData != null) {
      // Handle booking notifications if needed
      debugPrint('Booking notification tapped');
    }
    // Handle other notification types as needed
  }
  
  void _showRatingDialog(String bookingId) async {
    final currentContext = context;
    // Get booking data first to display details
    try {
      debugPrint('Fetching booking data for ID: $bookingId');
      final bookingDoc = await FirebaseFirestore.instance
          .collection('bookings')
          .doc(bookingId)
          .get();
            
      if (!bookingDoc.exists) {
        debugPrint('Booking not found: $bookingId');
        if (mounted && currentContext.mounted) {
          ScaffoldMessenger.of(currentContext).showSnackBar(
            SnackBar(
              content: Text(
                'Booking information not found',
                style: GoogleFonts.poppins(),
              ),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.all(10),
              duration: const Duration(seconds: 2),
            ),
          );
        }
        return;
      }
      
      if (!mounted || !currentContext.mounted) return;
      
      final bookingData = bookingDoc.data() as Map<String, dynamic>;
      final providerId = bookingData['providerId'] ?? 'unknown-provider';
      final jobType = bookingData['jobType'] ?? 'Service';
      
      // Try to get provider name, but use default if not available
      String providerName = 'Service Provider';
      String providerImage = '';
      try {
        if (providerId != 'test-provider-id') {
          final providerDoc = await FirebaseFirestore.instance
              .collection('service_providers')
              .doc(providerId)
              .get();
              
          if (providerDoc.exists) {
            final providerData = providerDoc.data();
            final personalInfo = providerData?['personalInfo'] as Map<String, dynamic>?;
            if (personalInfo != null && personalInfo.containsKey('fullName')) {
              providerName = personalInfo['fullName'];
            }
            providerImage = providerData?['profileImage'] ?? '';
          }
        }
      } catch (e) {
        debugPrint('Error getting provider details: $e');
      }
      
      debugPrint('Showing rating dialog for $jobType by $providerName');
      
      double rating = 5.0; // Default rating
      String comment = ''; // Optional comment
      
      if (!mounted || !currentContext.mounted) return;
      
      // Calculate proper sizing
      final screenWidth = MediaQuery.of(currentContext).size.width;
      final dialogWidth = screenWidth > 500 ? 500.0 : screenWidth * 0.9;
      
      showDialog(
        context: currentContext,
        barrierDismissible: false,
        builder: (context) => StatefulBuilder(
          builder: (context, setState) => Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            child: Container(
              width: dialogWidth,
              padding: const EdgeInsets.all(0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    decoration: const BoxDecoration(
                      color: Color(0xFF003B73),
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(24),
                        topRight: Radius.circular(24),
                      ),
                    ),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(
                            UniconsLine.star,
                            color: Colors.amber,
                            size: 40,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Rate Your Experience',
                            style: GoogleFonts.poppins(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                  
                  // Make the content scrollable
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          // Provider info
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                            ),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 30,
                                  backgroundColor: Colors.grey[300],
                                  backgroundImage: providerImage.isNotEmpty
                                      ? NetworkImage(providerImage)
                                      : null,
                                  child: providerImage.isEmpty
                                      ? Icon(UniconsLine.user, size: 30, color: Colors.grey[600])
                                      : null,
                                ),
                                const SizedBox(width: 15),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        providerName,
                                        style: GoogleFonts.poppins(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.black87,
                                        ),
                                      ),
                                      Text(
                                        jobType,
                                        style: GoogleFonts.poppins(
                                          fontSize: 14,
                                          color: Colors.grey[700],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          
                          // Rating content
                          Container(
                            padding: const EdgeInsets.all(20),
                            color: Colors.white,
                            child: Column(
                              children: [
                                // Description
                                Text(
                                  'How was your experience?',
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.black87,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 20),
                                
                                // Stars with correct constraints - use Layout Builder for responsive sizing
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    // Calculate appropriate star size based on available width
                                    final availableWidth = constraints.maxWidth;
                                    final starSize = (availableWidth / 7).clamp(24.0, 36.0);
                                    final padding = (availableWidth / 25).clamp(2.0, 6.0);
                                  
                                    return Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        for (int i = 1; i <= 5; i++)
                                          Padding(
                                            padding: EdgeInsets.symmetric(horizontal: padding),
                                            child: GestureDetector(
                                              onTap: () {
                                                setState(() {
                                                  rating = i.toDouble();
                                                });
                                              },
                                              child: Icon(
                                                i <= rating ? Icons.star : Icons.star_border,
                                                color: Colors.amber,
                                                size: starSize,
                                              ),
                                            ),
                                          ),
                                      ],
                                    );
                                  }
                                ),
                                
                                const SizedBox(height: 12),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 20),
                                  decoration: BoxDecoration(
                                    color: _getRatingColor(rating).withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    _getRatingText(rating),
                                    style: GoogleFonts.poppins(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                      color: _getRatingColor(rating),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 24),
                                
                                // Comment field
                                Container(
                                  decoration: BoxDecoration(
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.grey.withValues(alpha: 0.1),
                                        blurRadius: 10,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: TextField(
                                    onChanged: (value) {
                                      comment = value;
                                    },
                                    maxLines: 3,
                                    decoration: InputDecoration(
                                      hintText: 'Share your experience with this service...',
                                      hintStyle: GoogleFonts.poppins(
                                        fontSize: 14,
                                        color: Colors.grey[400],
                                      ),
                                      fillColor: Colors.white,
                                      filled: true,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: BorderSide(color: Colors.grey[300]!),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        borderSide: const BorderSide(color: Color(0xFF003B73), width: 2),
                                      ),
                                      contentPadding: const EdgeInsets.all(16),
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
                  
                  // Action buttons
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: const BorderRadius.only(
                        bottomLeft: Radius.circular(24),
                        bottomRight: Radius.circular(24),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withValues(alpha: 0.1),
                          blurRadius: 5,
                          offset: const Offset(0, -1),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.grey[700],
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          child: Text(
                            'Later',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w500,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: () async {
                            final dialogContext = context;
                            // Submit rating
                            await _submitRating(bookingId, providerId, rating, comment);
                            // Close dialog
                            if (mounted && dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF003B73),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            elevation: 2,
                          ),
                          child: Text(
                            'Submit Rating',
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w500,
                              fontSize: 15,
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
      );
    } catch (e) {
      debugPrint('Error showing rating dialog: $e');
      if (mounted && currentContext.mounted) {
        ScaffoldMessenger.of(currentContext).showSnackBar(
          SnackBar(
            content: Text(
              'Error showing rating dialog: $e',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(10),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }
  
  // Returns color based on rating
  Color _getRatingColor(double rating) {
    if (rating >= 4.5) return Colors.green;
    if (rating >= 3.5) return Colors.lightGreen;
    if (rating >= 2.5) return Colors.amber;
    if (rating >= 1.5) return Colors.orange;
    return Colors.red;
  }
  
  String _getRatingText(double rating) {
    if (rating >= 5) return 'Excellent!';
    if (rating >= 4) return 'Very Good';
    if (rating >= 3) return 'Good';
    if (rating >= 2) return 'Fair';
    return 'Poor';
  }
  
  Future<void> _submitRating(String bookingId, String providerId, double rating, String comment) async {
    final currentContext = context;
    try {
      debugPrint('Submitting rating: $rating for booking $bookingId, provider $providerId');
      
      // Update the booking with the rating
      await FirebaseFirestore.instance
          .collection('bookings')
          .doc(bookingId)
          .update({
            'rating': rating,
            'ratingComment': comment,
            'ratedAt': FieldValue.serverTimestamp(),
          });
      
      // Add debug info
      debugPrint('Rating submission - Booking ID: $bookingId, Rating: $rating');
      
      // Skip provider rating update for test providers
      if (providerId == 'test-provider-id' || providerId == 'unknown-provider') {
        debugPrint('Skipping provider rating update for test provider');
      } else {
        // Also update the service provider's ratings
        final providerDoc = await FirebaseFirestore.instance
            .collection('service_providers')
            .doc(providerId)
            .get();
        
        if (providerDoc.exists) {
          final providerData = providerDoc.data() as Map<String, dynamic>;
          
          // Get current rating value (safely handle different types)
          double currentRating = 0.0;
          if (providerData.containsKey('rating')) {
            final ratingValue = providerData['rating'];
            if (ratingValue is double) {
              currentRating = ratingValue;
            } else if (ratingValue is int) {
              currentRating = ratingValue.toDouble();
            } else if (ratingValue is String) {
              currentRating = double.tryParse(ratingValue) ?? 0.0;
            }
            // Debug type of rating
            debugPrint('Current provider rating: $currentRating (original type: ${ratingValue.runtimeType})');
          } else {
            debugPrint('Provider has no existing rating');
          }
          
          // Get total ratings value (safely handle different types)
          int totalRatings = 0;
          if (providerData.containsKey('totalRatings')) {
            final totalRatingsValue = providerData['totalRatings'];
            if (totalRatingsValue is int) {
              totalRatings = totalRatingsValue;
            } else if (totalRatingsValue is String) {
              totalRatings = int.tryParse(totalRatingsValue) ?? 0;
            } else if (totalRatingsValue is double) {
              totalRatings = totalRatingsValue.toInt();
            }
            // Debug type of totalRatings
            debugPrint('Current total ratings: $totalRatings (original type: ${totalRatingsValue.runtimeType})');
          } else {
            debugPrint('Provider has no existing totalRatings');
          }
          
          // Calculate new average rating
          final newTotalRatings = totalRatings + 1;
          final newRating = ((currentRating * totalRatings) + rating) / newTotalRatings;
          
          debugPrint('New calculated rating: $newRating, New total: $newTotalRatings');
          
          // Update provider's rating - store as double to avoid type issues
          await FirebaseFirestore.instance
              .collection('service_providers')
              .doc(providerId)
              .update({
                'rating': newRating,
                'totalRatings': newTotalRatings,
              });
          
          debugPrint('Provider rating updated successfully');
        } else {
          debugPrint('Provider not found, skipping rating update');
        }
      }
      
      // Delete the notification after successful rating
      try {
        // Find the notification with this bookingId
        final notificationsSnapshot = await FirebaseFirestore.instance
            .collection('notifications')
            .where('actionData.bookingId', isEqualTo: bookingId)
            .where('type', isEqualTo: 'rating_request')
            .get();
        
        // Delete each matching notification
        for (final doc in notificationsSnapshot.docs) {
          await doc.reference.delete();
          debugPrint('Deleted notification ${doc.id} after successful rating');
        }
      } catch (e) {
        debugPrint('Error deleting rating notification: $e');
      }
      
      if (mounted && currentContext.mounted) {
        ScaffoldMessenger.of(currentContext).showSnackBar(
          SnackBar(
            content: Text(
              'Thank you for your rating!',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(10),
            duration: const Duration(seconds: 2),
          ),
        );
        
        // Refresh notifications after successful rating
        _loadNotifications();
      }
    } catch (e) {
      debugPrint('Error submitting rating: $e');
      if (mounted && currentContext.mounted) {
        ScaffoldMessenger.of(currentContext).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to submit rating. Please try again.',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(10),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    }
  }

  // Add test function to send a push notification
  Future<void> _sendTestPushNotification() async {
    final currentContext = context;
    try {
      final userId = FirebaseAuth.instance.currentUser?.uid;
      if (userId == null) {
        debugPrint('❌ Cannot send test notification: No user logged in');
        return;
      }
      
      debugPrint('Attempting to send test notification for user: $userId');
      
      // First verify the user has a valid FCM token
      final userDoc = await FirebaseFirestore.instance
          .collection('homeowners')
          .doc(userId)
          .get();
          
      if (!userDoc.exists) {
        debugPrint('❌ User document not found');
        return;
      }
      
      final fcmToken = userDoc.data()?['fcmToken'];
      if (fcmToken == null) {
        debugPrint('❌ No FCM token found for user');
        return;
      }
      
      debugPrint('✅ Found valid FCM token: ${fcmToken.substring(0, 20)}...');
      
      // Create a notification in Firestore to simulate the notification
      final notificationRef = await FirebaseFirestore.instance
          .collection('notifications')
          .add({
        'userId': userId,
        'title': 'Test Notification',
        'message': 'This is a test push notification from HomeMaster',
        'type': 'general',
        'timestamp': FieldValue.serverTimestamp(),
        'isRead': false,
        'actionData': {
          'test': true,
          'timestamp': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      });
      
      debugPrint('✅ Test notification created with ID: ${notificationRef.id}');
      
      // Show success message
      if (mounted && currentContext.mounted) {
        ScaffoldMessenger.of(currentContext).showSnackBar(
          SnackBar(
            content: Text(
              'Test notification sent! Check your device notifications.',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(10),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Error sending test notification: $e');
      if (mounted && currentContext.mounted) {
        ScaffoldMessenger.of(currentContext).showSnackBar(
          SnackBar(
            content: Text(
              'Error sending test notification: $e',
              style: GoogleFonts.poppins(),
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(10),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          'Notifications',
          style: GoogleFonts.poppins(
            color: const Color(0xFF003B73),
            fontWeight: FontWeight.w600,
            fontSize: 22,
          ),
        ),
        actions: [
          // Add test notification button
          IconButton(
            icon: const Icon(UniconsLine.bell, color: Color(0xFF003B73)),
            tooltip: "Send Test Notification",
            onPressed: _sendTestPushNotification,
          ),
          Container(
            margin: const EdgeInsets.only(right: 16),
            decoration: BoxDecoration(
              color: _notifications.isEmpty 
                  ? Colors.grey[200] 
                  : Colors.black.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: IconButton(
              icon: Icon(
                UniconsLine.trash_alt, 
                color: _notifications.isEmpty 
                    ? Colors.grey[400] 
                    : Colors.black,
              ),
              tooltip: "Clear All Notifications",
              onPressed: _notifications.isEmpty 
                  ? null 
                  : () {
                      // Show confirmation dialog
                      showDialog(
                        context: context,
                        builder: (context) => AlertDialog(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          title: Row(
                            children: [
                              Icon(
                                UniconsLine.exclamation_triangle,
                                color: Colors.red,
                                size: 24,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Clear All Notifications',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 18,
                                ),
                              ),
                            ],
                          ),
                          content: Text(
                            'Are you sure you want to clear all notifications? This action cannot be undone.',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              height: 1.5,
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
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
                              onPressed: _clearAllNotifications,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              child: Text(
                                'Clear All',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
            ),
          ),
        ],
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
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                      // Notifications list
                      Expanded(
                        child: ListView.builder(
                          itemCount: _notifications.length,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemBuilder: (context, index) {
                            final notification = _notifications[index];
                            
                            // Add date headers
                            final bool showHeader = index == 0 || 
                                !_isSameDay(
                                  _notifications[index]['timestamp'].toDate(),
                                  _notifications[index - 1]['timestamp'].toDate()
                                );
                            
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (showHeader)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
                                    child: Text(
                                      _formatDateHeader(_notifications[index]['timestamp'].toDate()),
                                      style: GoogleFonts.poppins(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFF003B73),
                                      ),
                                    ),
                                  ),
                                _buildNotificationCard(notification),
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
    return date1.year == date2.year && date1.month == date2.month && date1.day == date2.day;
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
      final List<String> weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
      return weekdays[date.weekday - 1]; // weekday is 1-7, array is 0-6
    } else {
      // Format date for older notifications
      return '${date.day} ${_getMonthName(date.month)} ${date.year != now.year ? date.year : ''}';
    }
  }
  
  // Get month name
  String _getMonthName(int month) {
    const List<String> months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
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
        margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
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
          border: isRatingRequest 
              ? Border.all(color: Colors.amber, width: isRead ? 1 : 2)
              : !isRead 
                ? Border.all(color: const Color(0xFF003B73).withValues(alpha: 0.3), width: 1)
                : null,
        ),
        child: Material(
          color: isRead ? Colors.white : const Color(0xFFF0F8FF),
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: () => _handleNotificationTap(notification),
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Icon with animated container
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: isRead ? 0.1 : 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: color.withValues(alpha: isRead ? 0.3 : 0.5),
                        width: isRead ? 1 : 1.5,
                      ),
                      boxShadow: isRead ? [] : [
                        BoxShadow(
                          color: color.withValues(alpha: 0.2),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(
                      icon,
                      color: color,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Title row with badges
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                notification['title'],
                                style: GoogleFonts.poppins(
                                  fontSize: 15,
                                  fontWeight: isRead
                                      ? FontWeight.w500
                                      : FontWeight.w600,
                                  color: isRead
                                      ? Colors.black87
                                      : const Color(0xFF003B73),
                                ),
                              ),
                            ),
                            if (isRatingRequest)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.amber,
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.amber.withValues(alpha: 0.3),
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
                                      size: 12,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'RATE NOW',
                                      style: GoogleFonts.poppins(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else if (!isRead)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF003B73),
                                  borderRadius: BorderRadius.circular(12),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF003B73).withValues(alpha: 0.2),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Text(
                                  'NEW',
                                  style: GoogleFonts.poppins(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // Message with better styling
                        Text(
                          notification['message'],
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            height: 1.5,
                            color: isRead ? Colors.grey[700] : Colors.black87,
                            fontWeight: isRead ? FontWeight.normal : FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Time ago with better styling
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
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
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset(
                'assets/notify.png',
                width: 180,
                height: 180,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'No Notifications',
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.w600,
                color: const Color(0xFF003B73),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'You\'ll see notifications about your bookings, messages, and service updates here',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 15,
                color: Colors.grey[600],
                height: 1.5,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _loadNotifications,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF003B73),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 2,
              ),
              icon: const Icon(UniconsLine.redo, color: Colors.white),
              label: Text(
                'Refresh',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w500,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingShimmer() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Header shimmer
        Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 16),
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
        
        // Date header shimmer
        Shimmer.fromColors(
          baseColor: Colors.grey[300]!,
          highlightColor: Colors.grey[100]!,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 8),
            child: Container(
              width: 80,
              height: 16,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ),
        
        // Notification items shimmer
        for (int i = 0; i < 5; i++)
          Shimmer.fromColors(
            baseColor: Colors.grey[300]!,
            highlightColor: Colors.grey[100]!,
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  const SizedBox(width: 16),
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
          ),
      ],
    );
  }
} 