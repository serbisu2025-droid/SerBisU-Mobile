const { onRequest } = require("firebase-functions/v2/https");
const { onDocumentCreated, onDocumentUpdated } = require("firebase-functions/v2/firestore");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const express = require("express");
const cors = require("cors");
const axios = require("axios");
const admin = require("firebase-admin");

// Initialize Firebase Admin SDK
admin.initializeApp();

const app = express();
app.use(cors({ origin: true })); // Enable CORS for all domains

const GOOGLE_PLACES_API_KEY = "AIzaSyCtyhwMzSaAIfsN7FcIPr0wrqSU0uQjK8g"; // 🔥 Replace with your API Key

// ✅ Updated: Restrict Search to the Philippines
app.get("/places", async (req, res) => {
  try {
    const { input } = req.query; // Get user input from query params

    if (!input) {
      return res.status(400).json({ error: "Input query is required" });
    }

    // Google Places API request with Philippines restriction
    const response = await axios.get(
      `https://maps.googleapis.com/maps/api/place/autocomplete/json`,
      {
        params: {
          input,
          components: "country:PH", // ✅ Restrict to the Philippines
          key: GOOGLE_PLACES_API_KEY,
        },
      }
    );

    res.json(response.data); // Send API response back to client
  } catch (error) {
    console.error("Error fetching places:", error);
    res.status(500).json({ error: error.message });
  }
});

// Deploy this as an HTTP function
exports.api = onRequest(app);

// Function to send push notification when a new notification is created
exports.sendPushNotification = onDocumentCreated('notifications/{notificationId}', async (event) => {
    try {
      const snapshot = event.data;
      const notificationData = snapshot.data();
      
      // If missing required fields, exit
      if (!notificationData.userId || !notificationData.title || !notificationData.message) {
        console.log('Notification missing required fields:', notificationData);
        return null;
      }
      
      console.log('New notification created:', notificationData);
      
      // Get the user's FCM token based on user type
      let fcmToken = null;
      
      // First check if user is a homeowner
      const homeownerSnapshot = await admin.firestore()
        .collection('homeowners')
        .doc(notificationData.userId)
        .get();
        
      if (homeownerSnapshot.exists) {
        fcmToken = homeownerSnapshot.data().fcmToken;
      } else {
        // If not a homeowner, check if user is a service provider
        const serviceProviderSnapshot = await admin.firestore()
          .collection('service_providers')
          .doc(notificationData.userId)
          .get();
          
        if (serviceProviderSnapshot.exists) {
          fcmToken = serviceProviderSnapshot.data().fcmToken;
        }
      }
      
      // If no token found, exit
      if (!fcmToken) {
        console.log('No FCM token found for user:', notificationData.userId);
        return null;
      }
      
      console.log('FCM token found:', fcmToken);
      
      // Prepare notification data
      const notificationType = notificationData.type || 'general';
      
      // Create message payload
      const message = {
        token: fcmToken,
        notification: {
          title: notificationData.title,
          body: notificationData.message,
        },
        data: {
          notificationId: event.params.notificationId,
          type: notificationType,
          click_action: 'FLUTTER_NOTIFICATION_CLICK',
        },
        android: {
          priority: 'high',
          notification: {
            channelId: 'high_importance_channel',
            color: '#003B73',
            priority: 'high',
            defaultSound: false,
            sound: 'notification_sound',
            defaultVibrateTimings: true,
          },
        },
        apns: {
          payload: {
            aps: {
              sound: 'notification_sound.wav',
              badge: 1,
            },
          },
        },
      };
      
      // Add action data if available
      if (notificationData.actionData) {
        // Convert actionData to proper format for FCM
        if (typeof notificationData.actionData === 'object') {
          Object.keys(notificationData.actionData).forEach(key => {
            message.data[key] = String(notificationData.actionData[key]);
          });
        } else if (typeof notificationData.actionData === 'string') {
          message.data.actionData = notificationData.actionData;
        }
      }
      
      // Send the message
      const response = await admin.messaging().send(message);
      console.log('Successfully sent notification:', response);
      
      return { success: true };
    } catch (error) {
      console.error('Error sending notification:', error);
      return { error: error.message };
    }
});

// Handle booking status change notifications
exports.sendBookingStatusNotification = onDocumentUpdated('bookings/{bookingId}', async (event) => {
    try {
      const beforeData = event.data.before.data();
      const afterData = event.data.after.data();
      const bookingId = event.params.bookingId;
      
      // Only send notification if status has changed
      if (afterData.status === beforeData.status) {
        return null;
      }
      
      console.log(`Booking status changed from ${beforeData.status} to ${afterData.status}`);
      
      // Get user ID (could be homeowner or service provider)
      const userId = afterData.userId || afterData.homeownerId;
      const providerId = afterData.providerId;
      
      // Determine who should receive the notification
      let recipientId;
      let recipientType;
      let title;
      let message;
      
      switch(afterData.status) {
        case 'accepted':
        case 'Confirmed':
          recipientId = userId; // Notify homeowner
          recipientType = 'homeowner';
          title = 'Booking Accepted';
          message = `Your booking for ${afterData.jobType} has been accepted by the service provider.`;
          break;
        case 'completed':
        case 'Completed':
          recipientId = userId; // Notify homeowner
          recipientType = 'homeowner';
          title = 'Service Completed';
          message = `Your ${afterData.jobType} service has been marked as completed. Please rate your experience.`;
          break;
        case 'cancelled':
        case 'Cancelled':
          // Determine which party cancelled
          if (afterData.cancelledBy === 'provider') {
            recipientId = userId; // Notify homeowner
            recipientType = 'homeowner';
            title = 'Booking Cancelled';
            message = `Your ${afterData.jobType} booking has been cancelled by the service provider.`;
          } else {
            recipientId = providerId; // Notify service provider
            recipientType = 'service_provider';
            title = 'Booking Cancelled';
            message = `The booking for ${afterData.jobType} has been cancelled by the homeowner.`;
          }
          break;
        case 'declined':
        case 'Declined':
          recipientId = userId; // Notify homeowner
          recipientType = 'homeowner';
          title = 'Booking Declined';
          message = `Your ${afterData.jobType} booking request has been declined by the service provider.`;
          break;
        default:
          console.log(`No notification needed for status: ${afterData.status}`);
          return null;
      }
      
      // Create notification document
      const notificationRef = admin.firestore().collection('notifications').doc();
      await notificationRef.set({
        userId: recipientId,
        userType: recipientType,
        title: title,
        message: message,
        type: 'booking',
        bookingId: bookingId,
        timestamp: admin.firestore.FieldValue.serverTimestamp(),
        isRead: false,
        actionData: {
          bookingId: bookingId,
          status: afterData.status,
        }
      });
      
      // Get user's FCM token
      const userCollection = recipientType === 'homeowner' ? 'homeowners' : 'service_providers';
      const userDoc = await admin.firestore().collection(userCollection).doc(recipientId).get();
      
      if (userDoc.exists) {
        const fcmToken = userDoc.data().fcmToken;
        
        if (fcmToken) {
          // Create message payload
          const message = {
            token: fcmToken,
            notification: {
              title: title,
              body: message,
            },
            data: {
              notificationId: notificationRef.id,
              type: 'booking',
              click_action: 'FLUTTER_NOTIFICATION_CLICK',
              bookingId: bookingId,
              status: afterData.status,
            },
            android: {
              priority: 'high',
              notification: {
                channelId: 'high_importance_channel_v2',
                color: '#003B73',
                priority: 'high',
                defaultSound: false,
                sound: 'notification_sound',
                defaultVibrateTimings: true,
              },
            },
            apns: {
              payload: {
                aps: {
                  sound: 'notification_sound.wav',
                  badge: 1,
                },
              },
            },
          };
          
          // Send the message
          await admin.messaging().send(message);
          console.log(`Sent booking status notification to ${recipientType}`);
        }
      }
      
      console.log(`Created notification for ${recipientType} with ID: ${notificationRef.id}`);
      return { success: true };
      
    } catch (error) {
      console.error('Error handling booking status change:', error);
      return { error: error.message };
    }
});

// Send rating request notification after a certain time period
exports.sendRatingReminder = onSchedule('every 30 minutes', async (event) => {
    try {
      // Find completed bookings within last 7 days that haven't been rated
      const now = admin.firestore.Timestamp.now();
      const oneWeekAgo = new Date(now.toMillis() - 7 * 24 * 60 * 60 * 1000);
      
      const bookingsSnapshot = await admin.firestore()
        .collection('bookings')
        .where('status', '==', 'completed')
        .where('completedAt', '>=', admin.firestore.Timestamp.fromDate(oneWeekAgo))
        .where('rating', '==', null)
        .get();
      
      console.log(`Found ${bookingsSnapshot.size} completed bookings without ratings`);
      
      const batch = admin.firestore().batch();
      let notificationsCreated = 0;
      
      for (const doc of bookingsSnapshot.docs) {
        const bookingData = doc.data();
        const userId = bookingData.userId || bookingData.homeownerId;
        
        if (!userId) continue;
        
        // Check if notification already exists for this booking
        const existingNotifications = await admin.firestore()
          .collection('notifications')
          .where('userId', '==', userId)
          .where('type', '==', 'rating_request')
          .where('actionData.bookingId', '==', doc.id)
          .get();
        
        if (!existingNotifications.empty) {
          console.log(`Rating notification already exists for booking ${doc.id}`);
          continue;
        }
        
        // Create new notification
        const notificationRef = admin.firestore().collection('notifications').doc();
        batch.set(notificationRef, {
          userId,
          title: 'Rate Your Experience',
          message: `Please take a moment to rate your recent ${bookingData.jobType} service.`,
          type: 'rating_request',
          timestamp: admin.firestore.FieldValue.serverTimestamp(),
          isRead: false,
          actionData: {
            bookingId: doc.id,
            requiresRating: true,
          },
        });
        
        notificationsCreated++;
      }
      
      // Commit batch if notifications were created
      if (notificationsCreated > 0) {
        await batch.commit();
        console.log(`Created ${notificationsCreated} rating request notifications`);
      }
      
      return { success: true, notificationsCreated };
    } catch (error) {
      console.error('Error sending rating reminders:', error);
      return { error: error.message };
    }
});

// New function to send notification when a new booking is created
exports.sendNewBookingNotification = onDocumentCreated('bookings/{bookingId}', async (event) => {
    try {
      const snapshot = event.data;
      const bookingData = snapshot.data();
      const bookingId = event.params.bookingId;
      
      // Only send notification if booking is Pending
      if (bookingData.status !== 'Pending') {
        return null;
      }
      
      console.log(`New booking created with ID: ${bookingId}`);
      
      // Get the service provider's FCM token
      const providerId = bookingData.providerId;
      if (!providerId) {
        console.log('No provider ID found in booking');
        return null;
      }
      
      const providerSnapshot = await admin.firestore()
        .collection('service_providers')
        .doc(providerId)
        .get();
        
      if (!providerSnapshot.exists) {
        console.log(`Provider document not found for ID: ${providerId}`);
        return null;
      }
      
      const fcmToken = providerSnapshot.data().fcmToken;
      if (!fcmToken) {
        console.log(`No FCM token found for provider: ${providerId}`);
        return null;
      }
      
      // Get job details
      const jobType = bookingData.jobType || 'Service';
      const customerName = bookingData.customerName || 'A customer';
      
      // Prepare notification message
      const title = 'New Booking Request';
      const body = `${customerName} has requested ${jobType} service`;
      
      // Create message payload
      const message = {
        token: fcmToken,
        notification: {
          title: title,
          body: body,
        },
        data: {
          notificationId: bookingId,
          type: 'booking_request',
          click_action: 'FLUTTER_NOTIFICATION_CLICK',
          bookingId: bookingId,
        },
        android: {
          priority: 'high',
          notification: {
            channelId: 'high_importance_channel_v2',
            color: '#003B73',
            priority: 'high',
            defaultSound: false,
            sound: 'notification_sound',
            defaultVibrateTimings: true,
          },
        },
        apns: {
          payload: {
            aps: {
              sound: 'notification_sound.wav',
              badge: 1,
            },
          },
        },
      };
      
      // Send the message
      const response = await admin.messaging().send(message);
      console.log('Successfully sent booking notification:', response);
      
      // Also create a notification document
      await admin.firestore().collection('notifications').add({
        userId: providerId,
        title: title,
        message: body,
        type: 'booking_request',
        timestamp: admin.firestore.FieldValue.serverTimestamp(),
        isRead: false,
        actionData: {
          bookingId: bookingId,
          requiresAction: true,
        },
      });
      
      // Update the booking to mark notification as sent
      await admin.firestore()
        .collection('bookings')
        .doc(bookingId)
        .update({
          notificationSent: true,
        });
      
      return { success: true };
    } catch (error) {
      console.error('Error sending booking notification:', error);
      return { error: error.message };
    }
});
