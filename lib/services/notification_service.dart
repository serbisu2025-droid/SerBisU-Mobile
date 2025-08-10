import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// Define notification channels
const String _channelId = 'high_importance_channel_v2';
const String _channelName = 'High Importance Notifications';
const String _channelDescription = 'Channel for high importance notifications';

// To handle background/terminated messages
@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  debugPrint('Background message received: ${message.notification?.title}');
}

// Define custom sound paths
const String _notificationSound = 'notification_sound';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  
  // Android notification channel
  final AndroidNotificationChannel _channel = const AndroidNotificationChannel(
    _channelId,
    _channelName,
    description: _channelDescription,
    importance: Importance.high,
    enableVibration: true,
    playSound: true,
  );
  
  // Random ID for notifications
  final Random _random = Random();
  
  // Singleton pattern
  factory NotificationService() {
    return _instance;
  }
  
  NotificationService._internal();
  
  // Initialize the notification service
  Future<void> initialize() async {
    // Request permission for notifications
    await _requestPermissions();
    
    // Set up background message handler
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    
    // Initialize local notifications
    await _initializeLocalNotifications();
    
    // Handle foreground messages
    _setupForegroundNotificationHandlers();
    
    // Handle notification tap
    _setupNotificationTapHandlers();
    
    // Get token and save to Firestore
    await updateTokenInFirestore();
    
    debugPrint('NotificationService initialized successfully');
  }
  
  // Request permissions for notifications
  Future<void> _requestPermissions() async {
    NotificationSettings settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      announcement: false,
      carPlay: false,
      criticalAlert: false,
    );
    
    // Add detailed debug logging
    debugPrint('========= Notification Permissions =========');
    debugPrint('Authorization status: ${settings.authorizationStatus}');
    debugPrint('Alert setting: ${settings.alert}');
    debugPrint('Badge setting: ${settings.badge}');
    debugPrint('Sound setting: ${settings.sound}');
    debugPrint('=========================================');
    
    // For iOS foreground notifications
    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
  }
  
  // Initialize local notifications plugin
  Future<void> _initializeLocalNotifications() async {
    const AndroidInitializationSettings initializationSettingsAndroid = 
      AndroidInitializationSettings('@mipmap/launcher_icon');
    
    DarwinInitializationSettings initializationSettingsIOS = const DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    
    InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );
    
    await _localNotifications.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _onDidReceiveNotificationResponse,
    );
    
    // Create high importance notification channel for Android
    await _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);
  }
  
  // Handle tapping on notification
  void _onDidReceiveNotificationResponse(NotificationResponse response) {
    debugPrint('Notification tapped: ${response.payload}');
    
    if (response.payload != null) {
      try {
        final Map<String, dynamic> data = json.decode(response.payload!);
        _handleNotificationTap(data);
      } catch (e) {
        debugPrint('Error processing notification payload: $e');
      }
    }
  }
  
  // Handle notification tap navigation
  void _handleNotificationTap(Map<String, dynamic> data) {
    debugPrint('Handling notification tap with data: $data');
    
    final notificationType = data['type'];
    
    // Handle different notification types
    if (notificationType == 'booking_request') {
      // Check if this is a service provider notification
      _handleBookingRequestTap(data);
    } else if (notificationType == 'rating_request') {
      // Handle rating requests (existing logic)
    } else if (notificationType == 'booking') {
      // Handle booking notifications (existing logic)
    }
    // Navigation will be handled in the context of the app
    // through a global notification stream that pages can listen to
  }
  
  // Handle booking request notification - navigate to service provider jobs screen
  void _handleBookingRequestTap(Map<String, dynamic> data) {
    debugPrint('Handling booking request notification tap: $data');
    
    // The navigation will happen in the app context since we can't directly
    // navigate from service layer. The booking ID is passed so the app
    // can navigate to the right screen.
    
    // NOTE: You may need to implement a global notification stream that your
    // app listens to, to handle navigation across different screens.
  }
  
  // Set up foreground notification handlers
  void _setupForegroundNotificationHandlers() {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('Foreground message received: ${message.notification?.title}');
      
      RemoteNotification? notification = message.notification;
      
      // Show notification if it has title and body
      if (notification != null && notification.title != null && notification.body != null) {
        // Show local notification for foreground messages
        _showLocalNotification(
          id: _random.nextInt(1000000),
          title: notification.title!,
          body: notification.body!,
          payload: json.encode(message.data),
        );
      }
    });
  }
  
  // Handle notification taps (when app is in background or terminated)
  void _setupNotificationTapHandlers() {
    // Handle when the app is opened from a background state
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('Background app opened by notification: ${message.notification?.title}');
      if (message.data.isNotEmpty) {
        _handleNotificationTap(message.data);
      }
    });
    
    // Check for initial notification (app opened from terminated state)
    _messaging.getInitialMessage().then((RemoteMessage? message) {
      if (message != null) {
        debugPrint('Terminated app opened by notification: ${message.notification?.title}');
        if (message.data.isNotEmpty) {
          _handleNotificationTap(message.data);
        }
      }
    });
  }
  
  // Show a local notification
  Future<void> _showLocalNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
      _channel.id,
      _channel.name,
      channelDescription: _channel.description,
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/launcher_icon',
      playSound: true,
      enableVibration: true,
      sound: RawResourceAndroidNotificationSound(_notificationSound),
      color: const Color(0xFF003B73),
    );
    
    DarwinNotificationDetails iosDetails = const DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: 'notification_sound.wav',
    );
    
    NotificationDetails notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );
    
    await _localNotifications.show(
      id,
      title,
      body,
      notificationDetails,
      payload: payload,
    );
  }
  
  // Send a local notification (for testing or immediate notifications)
  Future<void> sendLocalNotification({
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    // Check if this is a booking request notification - if so, use special handling
    if (data != null && data['type'] == 'booking_request') {
      debugPrint('Detected booking request notification');
      
      // Add special priority for booking requests
      AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        _channel.id,
        _channel.name,
        channelDescription: _channel.description,
        importance: Importance.max,
        priority: Priority.max,
        icon: '@mipmap/launcher_icon',
        playSound: true,
        enableVibration: true,
        sound: RawResourceAndroidNotificationSound(_notificationSound),
        color: Colors.red,
      );
      
      DarwinNotificationDetails iosDetails = const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        sound: 'notification_sound.wav',
        interruptionLevel: InterruptionLevel.timeSensitive,
      );
      
      NotificationDetails notificationDetails = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );
      
      await _localNotifications.show(
        _random.nextInt(1000000),
        title,
        body,
        notificationDetails,
        payload: json.encode(data),
      );
      return;
    }
    
    // Regular notification handling
    await _showLocalNotification(
      id: _random.nextInt(1000000),
      title: title,
      body: body,
      payload: data != null ? json.encode(data) : null,
    );
  }
  
  // Send a local notification for booking requests
  Future<void> sendBookingRequestNotification({
    required String customerName,
    required String jobType,
    required String bookingId,
  }) async {
    final title = 'New Booking Request';
    final body = '$customerName has requested $jobType service';
    
    final data = {
      'type': 'booking_request',
      'bookingId': bookingId,
      'requiresAction': true,
    };
    
    // Use the special handling in sendLocalNotification
    await sendLocalNotification(
      title: title,
      body: body,
      data: data,
    );
  }
  
  // Update FCM token in Firestore
  Future<void> updateTokenInFirestore() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      debugPrint('❌ Cannot update FCM token: No user logged in');
      return;
    }
    
    try {
      // Get token
      final token = await _messaging.getToken();
      if (token == null) {
        debugPrint('❌ FCM token is null');
        return;
      }
      
      debugPrint('✅ FCM Token generated successfully');
      debugPrint('Token: $token');
      
      // Save token to Firestore based on user type
      final homeownerDoc = await FirebaseFirestore.instance
          .collection('homeowners')
          .doc(user.uid)
          .get();
          
      if (homeownerDoc.exists) {
        await FirebaseFirestore.instance
            .collection('homeowners')
            .doc(user.uid)
            .update({
              'fcmToken': token,
              'platform': Platform.isIOS ? 'ios' : 'android',
              'tokenUpdatedAt': FieldValue.serverTimestamp(),
            });
        debugPrint('✅ Token updated for homeowner in Firestore');
      } else {
        // Check if user is a service provider
        final spDoc = await FirebaseFirestore.instance
            .collection('service_providers')
            .doc(user.uid)
            .get();
            
        if (spDoc.exists) {
          await FirebaseFirestore.instance
              .collection('service_providers')
              .doc(user.uid)
              .update({
                'fcmToken': token,
                'platform': Platform.isIOS ? 'ios' : 'android',
                'tokenUpdatedAt': FieldValue.serverTimestamp(),
              });
          debugPrint('✅ Token updated for service provider in Firestore');
        } else {
          debugPrint('❌ User document not found in either collection');
        }
      }
      
      // Listen for token refresh
      _messaging.onTokenRefresh.listen((newToken) {
        debugPrint('✅ FCM token refreshed: $newToken');
        updateTokenInFirestore();
      });
    } catch (e) {
      debugPrint('❌ Error updating FCM token: $e');
    }
  }
  
  // Subscribe to a topic
  Future<void> subscribeToTopic(String topic) async {
    await _messaging.subscribeToTopic(topic);
    debugPrint('Subscribed to topic: $topic');
  }
  
  // Unsubscribe from a topic
  Future<void> unsubscribeFromTopic(String topic) async {
    await _messaging.unsubscribeFromTopic(topic);
    debugPrint('Unsubscribed from topic: $topic');
  }
} 