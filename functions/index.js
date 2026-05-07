const { onRequest, onCall } = require("firebase-functions/v2/https");
const { onDocumentCreated, onDocumentUpdated } = require("firebase-functions/v2/firestore");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const express = require("express");
const cors = require("cors");
const axios = require("axios");
const admin = require("firebase-admin");
const { FieldValue } = require("firebase-admin/firestore");
const crypto = require("crypto");

// Initialize Firebase Admin SDK
admin.initializeApp();

// Notification configuration constants
const ANDROID_NOTIFICATION_CHANNEL_ID = process.env.ANDROID_NOTIFICATION_CHANNEL_ID || 'high_importance_channel_v2';
const ANDROID_NOTIFICATION_SOUND = process.env.ANDROID_NOTIFICATION_SOUND || 'notification_sound';
const IOS_NOTIFICATION_SOUND = 'notification_sound.wav';

const app = express();

// Configure CORS to properly handle preflight requests
const corsOptions = {
  origin: true, // Allow all origins
  credentials: true,
  methods: ['GET', 'POST', 'PUT', 'DELETE', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization', 'X-Requested-With', 'Origin', 'Accept'],
  preflightContinue: false,
  optionsSuccessStatus: 204
};

app.use(cors(corsOptions));

// Request logging middleware
app.use((req, res, next) => {
  console.log(`${new Date().toISOString()} - ${req.method} ${req.path}`);
  console.log('Request headers:', req.headers);
  if (req.body && Object.keys(req.body).length > 0) {
    console.log('Request body:', JSON.stringify(req.body, null, 2));
  }
  next();
});

// Handle preflight requests explicitly
app.options('*', (req, res) => {
  res.header('Access-Control-Allow-Origin', '*');
  res.header('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS');
  res.header('Access-Control-Allow-Headers', 'Content-Type, Authorization, X-Requested-With, Origin, Accept');
  res.status(204).end();
});

// Helper function to get API keys safely
function getApiKeys() {
  try {
    // Use environment variables (for deployed functions)
    if (process.env.SEMAPHORE_API_KEY) {
      console.log('Semaphore API key found in environment variables');
      return {
        googlePlaces: process.env.GOOGLE_PLACES_API_KEY || "AIzaSyDenm1BTRnKlWiFIHG3HkxVLdP0j4p08w8",
        semaphore: process.env.SEMAPHORE_API_KEY
      };
    }

    console.log('No Semaphore API key found in environment variables');
    // Fallback for local development
    return {
      googlePlaces: "AIzaSyDenm1BTRnKlWiFIHG3HkxVLdP0j4p08w8",
      semaphore: "19d2c681c1cde2ba78bb39a8174e444a"
    };
  } catch (error) {
    console.error('Error getting API keys:', error);
    return {
      googlePlaces: "AIzaSyDenm1BTRnKlWiFIHG3HkxVLdP0j4p08w8",
      semaphore: ""
    };
  }
}



// 🔒 SECURE SMS ENDPOINT - API key is hidden server-side
app.post("/send-sms", async (req, res) => {
  try {
    // Set proper headers immediately
    res.setHeader('Content-Type', 'application/json');
    res.setHeader('Cache-Control', 'no-cache');

    const { message, recipients, senderName, campaignTitle, draw } = req.body;

    // Validate required fields
    if (!message || !recipients || !Array.isArray(recipients) || recipients.length === 0) {
      return res.status(400).json({
        success: false,
        error: "Message and recipients array are required",
        data: [],
        draw: draw || 1,
        recordsTotal: 0,
        recordsFiltered: 0
      });
    }

    const apiKeys = getApiKeys();

    // Check if API key is configured
    if (!apiKeys.semaphore) {
      console.error("Semaphore API key not configured");
      return res.status(500).json({
        success: false,
        error: "SMS service not configured. Please contact administrator.",
        data: [],
        draw: draw || 1,
        recordsTotal: 0,
        recordsFiltered: 0
      });
    }

    // Validate message length (Semaphore limit is 160 characters)
    if (message.length > 160) {
      return res.status(400).json({
        success: false,
        error: "Message exceeds 160 character limit",
        data: [],
        draw: draw || 1,
        recordsTotal: 0,
        recordsFiltered: 0
      });
    }

    // Prepare recipients for Semaphore API
    const phoneNumbers = recipients.map(recipient => {
      // Ensure phone number format is correct (+63XXXXXXXXXX)
      let phone = recipient.trim();
      if (phone.startsWith('09')) {
        phone = '+63' + phone.substring(1);
      } else if (phone.startsWith('9')) {
        phone = '+63' + phone;
      } else if (!phone.startsWith('+63')) {
        phone = '+63' + phone;
      }
      return phone;
    }).filter(phone => phone && phone.length >= 10);

    if (phoneNumbers.length === 0) {
      return res.status(400).json({
        success: false,
        error: "No valid phone numbers found",
        data: [],
        draw: draw || 1,
        recordsTotal: 0,
        recordsFiltered: 0
      });
    }

    console.log(`Sending SMS to ${phoneNumbers.length} recipients`);

    // Send SMS via Semaphore API
    const smsPromises = phoneNumbers.map(async (phone) => {
      try {
        // Use form data as required by Semaphore API
        const formData = new URLSearchParams();
        formData.append('apikey', apiKeys.semaphore);
        // Semaphore expects phone numbers WITHOUT the + prefix (e.g., 639998887777)
        formData.append('number', phone.replace('+', ''));
        formData.append('message', message.trim());
        // Note: Removed sendername to use Semaphore's default "SEMAPHORE"

        const response = await axios.post('https://api.semaphore.co/api/v4/messages', formData, {
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded'
          },
          timeout: 30000
        });

        return {
          phone,
          success: true,
          messageId: response.data?.message_id || 'unknown',
          status: 'sent'
        };
      } catch (error) {
        console.error(`Failed to send SMS to ${phone}:`, error.response?.data || error.message);
        return {
          phone,
          success: false,
          error: error.response?.data?.message || error.message,
          status: 'failed'
        };
      }
    });

    // Wait for all SMS to be sent
    const results = await Promise.all(smsPromises);

    // Count success/failure
    const successful = results.filter(r => r.success).length;
    const failed = results.filter(r => !r.success).length;

    // Log campaign details
    console.log(`SMS Campaign "${campaignTitle}": ${successful} sent, ${failed} failed`);

    // Format results for DataTables compatibility
    const formattedResults = results.map((result, index) => {
      return {
        DT_RowId: `row_${index}`,
        phone: result.phone,
        status: result.status,
        messageId: result.messageId || '',
        error: result.error || '',
        success: result.success
      };
    });

    // Return results with proper JSON structure for DataTables
    const responseData = {
      success: true,
      campaign: campaignTitle || 'SMS Campaign',
      totalRecipients: phoneNumbers.length,
      successful,
      failed,
      data: formattedResults,
      draw: draw || 1,
      recordsTotal: formattedResults.length,
      recordsFiltered: formattedResults.length
    };

    res.status(200).json(responseData);

  } catch (error) {
    console.error("Error in SMS endpoint:", error);

    // Ensure error response is also valid JSON and DataTables compatible
    const errorResponse = {
      success: false,
      error: "Internal server error. Please try again.",
      details: error.message,
      data: [],
      draw: req.body.draw || 1,
      recordsTotal: 0,
      recordsFiltered: 0
    };

    res.status(500).json(errorResponse);
  }
});

// OTP: Generate and send code using Semaphore OTP endpoint
app.post("/otp/request", async (req, res) => {
  try {
    const { phone, message, validityMinutes } = req.body || {};

    if (!phone || !phone.toString().trim()) {
      return res.status(400).json({ success: false, error: "phone is required" });
    }

    const apiKeys = getApiKeys();
    if (!apiKeys.semaphore) {
      return res.status(500).json({ success: false, error: "SMS service not configured" });
    }

    // Normalize PH phone to +63XXXXXXXXXX
    let formattedPhone = phone.toString().trim();
    if (formattedPhone.startsWith('09')) {
      formattedPhone = '+63' + formattedPhone.substring(1);
    } else if (formattedPhone.startsWith('9')) {
      formattedPhone = '+63' + formattedPhone;
    } else if (!formattedPhone.startsWith('+63')) {
      formattedPhone = '+63' + formattedPhone.replace(/[^0-9]/g, '');
    }

    // Validate format +63 followed by 9 or 10 digits
    if (!/^\+63[0-9]{9,10}$/.test(formattedPhone)) {
      return res.status(400).json({ success: false, error: "Invalid PH phone format" });
    }

    // Generate 6-digit code and store hashed in Firestore
    const code = Math.floor(100000 + Math.random() * 900000).toString();
    const salt = crypto.randomBytes(8).toString('hex');
    const codeHash = crypto.createHash('sha256').update(code + salt).digest('hex');
    const now = admin.firestore.Timestamp.now();
    const ttlMinutes = Number.isFinite(validityMinutes) && validityMinutes > 0 ? validityMinutes : 5;
    const expiresAt = admin.firestore.Timestamp.fromDate(new Date(now.toMillis() + ttlMinutes * 60 * 1000));

    // Persist (one active per phone)
    const phoneKey = formattedPhone.replace('+', '');
    await admin.firestore().collection('otp_codes').doc(phoneKey).set({
      phone: formattedPhone,
      codeHash,
      salt,
      createdAt: now,
      expiresAt,
      attempts: 0,
      maxAttempts: 5,
      status: 'sent'
    });
    console.log(`OTP generated and stored for ${formattedPhone}: ${phoneKey}`);

    // Prepare message
    const msg = (message && message.toString().trim().length > 0)
      ? message.toString()
      : 'Your One Time Password is {otp}. Please use it within 5 minutes.';

    const formData = new URLSearchParams();
    formData.append('apikey', apiKeys.semaphore);
    formData.append('number', formattedPhone.replace('+', ''));
    formData.append('message', msg);
    formData.append('code', code); // specify our own code

    try {
      const response = await axios.post('https://api.semaphore.co/api/v4/otp', formData, {
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
        timeout: 20000,
      });

      // Basic validation; we won't expose code to client
      if (!response.data || (Array.isArray(response.data) && response.data.length === 0)) {
        return res.status(502).json({ success: false, error: 'Invalid response from SMS gateway' });
      }

      return res.status(200).json({ success: true, phone: formattedPhone, expiresIn: ttlMinutes * 60 });
    } catch (error) {
      console.error('Semaphore OTP send error:', error.response?.data || error.message);
      return res.status(502).json({ success: false, error: error.response?.data?.message || 'Failed to send OTP' });
    }
  } catch (err) {
    console.error('/otp/request error:', err);
    return res.status(500).json({ success: false, error: 'Internal server error' });
  }
});

// OTP: Verify code
app.post('/otp/verify', async (req, res) => {
  try {
    const { phone, code } = req.body || {};
    if (!phone || !code) {
      return res.status(400).json({ success: false, error: 'phone and code are required' });
    }

    // Normalize phone
    let formattedPhone = phone.toString().trim();
    if (formattedPhone.startsWith('09')) {
      formattedPhone = '+63' + formattedPhone.substring(1);
    } else if (formattedPhone.startsWith('9')) {
      formattedPhone = '+63' + formattedPhone;
    } else if (!formattedPhone.startsWith('+63')) {
      formattedPhone = '+63' + formattedPhone.replace(/[^0-9]/g, '');
    }
    const phoneKey = formattedPhone.replace('+', '');

    const docRef = admin.firestore().collection('otp_codes').doc(phoneKey);
    const snap = await docRef.get();
    if (!snap.exists) {
      return res.status(404).json({ success: false, error: 'OTP not found. Please request a new code.' });
    }
    const data = snap.data();
    const now = admin.firestore.Timestamp.now();
    if (data.expiresAt && data.expiresAt.toMillis() < now.toMillis()) {
      console.log(`OTP for ${formattedPhone} expired at ${data.expiresAt.toDate()}`);
      await docRef.delete().catch(() => { });
      return res.status(410).json({ success: false, error: 'OTP expired. Please request a new code.' });
    }
    if (data.attempts >= (data.maxAttempts || 5)) {
      return res.status(429).json({ success: false, error: 'Too many attempts. Please request a new code.' });
    }

    const providedHash = crypto.createHash('sha256').update(code.toString() + data.salt).digest('hex');
    const match = providedHash === data.codeHash;

    if (!match) {
      await docRef.update({ attempts: admin.firestore.FieldValue.increment(1) }).catch(() => { });
      return res.status(401).json({ success: false, error: 'Invalid code' });
    }

    // Success: delete the OTP doc and return success
    console.log(`OTP verified successfully for ${formattedPhone}. Deleting code document.`);
    await docRef.delete().catch(() => { });
    return res.status(200).json({ success: true, phone: formattedPhone });
  } catch (err) {
    console.error('/otp/verify error:', err);
    return res.status(500).json({ success: false, error: 'Internal server error' });
  }
});



// 🔒 SECURE SMS CAMPAIGN CREATION
app.post("/create-sms-campaign", async (req, res) => {
  try {
    const { title, message, recipientGroups, customRecipients, draw } = req.body;

    // Validate required fields
    if (!title || !message) {
      return res.status(400).json({
        success: false,
        error: "Campaign title and message are required",
        data: [],
        draw: draw || 1,
        recordsTotal: 0,
        recordsFiltered: 0
      });
    }

    // Get recipients based on groups
    let allRecipients = [];

    if (recipientGroups && Array.isArray(recipientGroups)) {
      for (const group of recipientGroups) {
        let users = [];

        switch (group) {
          case 'homeowners':
            try {
              const homeownersSnapshot = await admin.firestore()
                .collection('homeowners')
                .where('active', '==', true)
                .get();
              users = homeownersSnapshot.docs.map(doc => doc.data().phone).filter(phone => phone && phone.trim());
            } catch (error) {
              console.error('Error fetching homeowners:', error);
            }
            break;

          case 'skilled_workers':
            try {
              const workersSnapshot = await admin.firestore()
                .collection('skilled_workers')
                .where('active', '==', true)
                .get();
              users = workersSnapshot.docs.map(doc => doc.data().phone).filter(phone => phone && phone.trim());
            } catch (error) {
              console.error('Error fetching Skilled Workers:', error);
            }
            break;

          case 'active_users':
            try {
              // Get users who have been active in the last 30 days
              const thirtyDaysAgo = new Date();
              thirtyDaysAgo.setDate(thirtyDaysAgo.getDate() - 30);

              const activeHomeowners = await admin.firestore()
                .collection('homeowners')
                .where('lastActive', '>=', admin.firestore.Timestamp.fromDate(thirtyDaysAgo))
                .get();

              const activeWorkers = await admin.firestore()
                .collection('skilled_workers')
                .where('lastActive', '>=', admin.firestore.Timestamp.fromDate(thirtyDaysAgo))
                .get();

              users = [
                ...activeHomeowners.docs.map(doc => doc.data().phone),
                ...activeWorkers.docs.map(doc => doc.data().phone)
              ].filter(phone => phone && phone.trim());
            } catch (error) {
              console.error('Error fetching active users:', error);
            }
            break;
        }

        allRecipients.push(...users);
      }
    }

    // Add custom recipients
    if (customRecipients && Array.isArray(customRecipients)) {
      allRecipients.push(...customRecipients.filter(phone => phone && phone.trim()));
    }

    // Remove duplicates and filter valid phone numbers
    allRecipients = [...new Set(allRecipients)].filter(phone => {
      const cleanPhone = phone.trim();
      return cleanPhone && cleanPhone.length >= 10;
    });

    if (allRecipients.length === 0) {
      return res.status(400).json({
        success: false,
        error: "No valid recipients found",
        data: [],
        draw: draw || 1,
        recordsTotal: 0,
        recordsFiltered: 0
      });
    }

    // Create campaign document in Firestore
    const campaignData = {
      title: title.trim(),
      message: message.trim(),
      recipientGroups: recipientGroups || [],
      customRecipients: customRecipients || [],
      totalRecipients: allRecipients.length,
      status: 'pending',
      createdAt: admin.firestore.FieldValue.serverTimestamp(),
      stats: {
        total: allRecipients.length,
        delivered: 0,
        failed: 0,
        pending: allRecipients.length
      }
    };

    const campaignRef = await admin.firestore()
      .collection('sms_campaigns')
      .add(campaignData);

    // Send SMS immediately and update status
    try {
      console.log(`Starting SMS campaign ${campaignRef.id}...`);

      // Send SMS and wait for completion
      const result = await sendSmsCampaign(campaignRef.id, allRecipients, message, title);

      if (result && result.success) {
        // Update campaign status to completed
        await admin.firestore()
          .collection('sms_campaigns')
          .doc(campaignRef.id)
          .update({
            status: 'completed',
            completedAt: admin.firestore.FieldValue.serverTimestamp(),
            stats: result.stats || {
              total: allRecipients.length,
              delivered: result.successful || 0,
              failed: result.failed || 0,
              pending: 0
            }
          });
        console.log(`SMS campaign ${campaignRef.id} completed successfully`);
      } else {
        throw new Error('SMS campaign failed to process');
      }
    } catch (smsError) {
      console.error(`SMS campaign ${campaignRef.id} failed:`, smsError);
      // Update campaign status to failed
      try {
        await admin.firestore()
          .collection('sms_campaigns')
          .doc(campaignRef.id)
          .update({
            status: 'failed',
            failedAt: admin.firestore.FieldValue.serverTimestamp(),
            error: smsError.message
          });
      } catch (updateError) {
        console.error('Failed to update campaign status to failed:', updateError);
      }
    }

    // Set proper headers for JSON response
    res.setHeader('Content-Type', 'application/json');
    res.status(200).json({
      success: true,
      campaignId: campaignRef.id,
      totalRecipients: allRecipients.length,
      status: 'sending',
      message: 'SMS campaign created successfully',
      data: [],
      draw: draw || 1,
      recordsTotal: 0,
      recordsFiltered: 0
    });

  } catch (error) {
    console.error("Error creating SMS campaign:", error);

    // Set proper headers for error response
    res.setHeader('Content-Type', 'application/json');
    res.status(500).json({
      success: false,
      error: "Internal server error. Please try again.",
      details: error.message,
      data: [],
      draw: req.body.draw || 1,
      recordsTotal: 0,
      recordsFiltered: 0
    });
  }
});

// Helper function to send SMS campaign
async function sendSmsCampaign(campaignId, recipients, message, campaignTitle) {
  try {
    console.log(`Starting SMS campaign ${campaignId} to ${recipients.length} recipients`);
    console.log(`Campaign title: ${campaignTitle}`);
    console.log(`Message: ${message}`);
    console.log(`Recipients: ${JSON.stringify(recipients)}`);

    const apiKeys = getApiKeys();
    console.log(`API keys configured: ${apiKeys.semaphore ? 'Yes' : 'No'}`);

    if (!apiKeys.semaphore) {
      throw new Error('Semaphore API key not configured');
    }

    // Send SMS directly via Semaphore API to avoid circular calls
    const smsPromises = recipients.map(async (phone) => {
      try {
        // Format phone number
        let formattedPhone = phone.trim();
        console.log(`Original phone number: ${phone}`);

        if (formattedPhone.startsWith('09')) {
          formattedPhone = '+63' + formattedPhone.substring(1);
          console.log(`Formatted from 09: ${formattedPhone}`);
        } else if (formattedPhone.startsWith('9')) {
          formattedPhone = '+63' + formattedPhone;
          console.log(`Formatted from 9: ${formattedPhone}`);
        } else if (!formattedPhone.startsWith('+63')) {
          formattedPhone = '+63' + formattedPhone;
          console.log(`Formatted with +63 prefix: ${formattedPhone}`);
        } else {
          console.log(`Phone already formatted: ${formattedPhone}`);
        }

        // Validate phone number format - allow 9 or 10 digits after +63
        if (!formattedPhone.match(/^\+63[0-9]{9,10}$/)) {
          console.error(`Phone number ${formattedPhone} failed validation. Expected format: +63XXXXXXXXX or +63XXXXXXXXXX`);
          return {
            phone: phone,
            success: false,
            error: 'Invalid phone number format',
            status: 'failed'
          };
        }

        console.log(`Sending SMS to ${formattedPhone}...`);

        // ✅ DEBUG: Log final values being sent to Semaphore
        console.log("FINAL number sent:", formattedPhone.replace('+', ''));
        console.log("Message being sent:", message);

        // Use form data as required by Semaphore API
        const formData = new URLSearchParams();
        formData.append('apikey', apiKeys.semaphore);
        // Semaphore expects phone numbers WITHOUT the + prefix (e.g., 639998887777)
        formData.append('number', formattedPhone.replace('+', ''));
        formData.append('message', message);
        // Note: Removed sendername to use Semaphore's default "SEMAPHORE"

        const response = await axios.post('https://api.semaphore.co/api/v4/messages', formData, {
          headers: {
            'Content-Type': 'application/x-www-form-urlencoded'
          },
          timeout: 30000 // 30 second timeout
        });

        console.log(`SMS response for ${formattedPhone}:`, response.data);
        console.log(`Response status: ${response.status}`);
        console.log(`Response headers:`, response.headers);

        // Validate response from Semaphore
        if (!response.data || !Array.isArray(response.data) || response.data.length === 0) {
          console.error(`Invalid response format from Semaphore for ${formattedPhone}:`, response.data);
          throw new Error('Invalid response from Semaphore API');
        }

        // Get the first (and only) message result
        const messageResult = response.data[0];
        console.log(`Message result:`, messageResult);

        // Check if Semaphore returned an error
        if (messageResult.error || messageResult.errors) {
          console.error(`Semaphore API error for ${formattedPhone}:`, messageResult.error || messageResult.errors);
          throw new Error(`Semaphore API error: ${messageResult.error || JSON.stringify(messageResult.errors)}`);
        }

        // Check if message was accepted
        if (!messageResult.message_id && !messageResult.id) {
          console.error(`No message ID returned for ${formattedPhone}:`, messageResult);
          throw new Error('Semaphore API did not return message ID');
        }

        // Check if Semaphore actually accepted the message (not just queued it)
        if (messageResult.status && messageResult.status.toLowerCase() === 'failed') {
          console.error(`Semaphore rejected message for ${formattedPhone}:`, messageResult);
          throw new Error(`Semaphore rejected message: ${messageResult.error || 'Unknown error'}`);
        }

        // Check if we should verify delivery status
        if (messageResult.message_id) {
          console.log(`Message accepted by Semaphore with ID: ${messageResult.message_id}`);
          console.log(`Initial status: ${messageResult.status}`);
          console.log(`Network: ${messageResult.network || 'Unknown'}`);
          console.log(`Account: ${messageResult.account || 'Unknown'}`);

          // If status is 'Pending', the message is being processed
          if (messageResult.status && messageResult.status.toLowerCase() === 'pending') {
            console.log(`Message is being processed by Semaphore for ${formattedPhone}`);
            console.log(`✅ Message accepted and queued for delivery`);
          }
        }

        return {
          phone: formattedPhone,
          success: true,
          messageId: messageResult.message_id || messageResult.id || 'unknown',
          status: messageResult.status || 'sent',
          response: messageResult
        };
      } catch (error) {
        // ✅ DEBUG: Enhanced error logging for Semaphore
        console.error("Semaphore API error:", error.response?.data || error.message);
        console.error(`Failed to send SMS to ${phone}:`, error.response?.data || error.message);

        // Handle specific Semaphore API errors
        let errorMessage = 'Unknown error';
        if (error.response?.data?.message) {
          errorMessage = error.response.data.message;
        } else if (error.message) {
          errorMessage = error.message;
        }

        return {
          phone: phone,
          success: false,
          error: errorMessage,
          status: 'failed',
          errorCode: error.response?.status || 'unknown'
        };
      }
    });

    // Wait for all SMS to be sent with better error handling
    console.log(`Waiting for ${recipients.length} SMS to be sent...`);
    const results = await Promise.allSettled(smsPromises);

    // Process results
    const processedResults = results.map((result, index) => {
      if (result.status === 'fulfilled') {
        return result.value;
      } else {
        console.error(`SMS ${index} failed with error:`, result.reason);
        return {
          phone: recipients[index] || 'unknown',
          success: false,
          error: result.reason.message || 'Unknown error',
          status: 'failed'
        };
      }
    });

    // Count success/failure
    const successful = processedResults.filter(r => r.success).length;
    const failed = processedResults.filter(r => !r.success).length;

    // Format results for DataTables compatibility
    const formattedResults = {
      data: processedResults.map((result, index) => {
        return {
          DT_RowId: `row_${index}`,
          phone: result.phone,
          status: result.status,
          messageId: result.messageId || '',
          error: result.error || '',
          success: result.success
        };
      }),
      draw: 1,
      recordsTotal: processedResults.length,
      recordsFiltered: processedResults.length
    };

    // Update campaign status
    await admin.firestore()
      .collection('sms_campaigns')
      .doc(campaignId)
      .update({
        status: 'completed',
        completedAt: admin.firestore.FieldValue.serverTimestamp(),
        stats: {
          total: recipients.length,
          delivered: successful,
          failed: failed,
          pending: 0
        },
        results: formattedResults
      });

    console.log(`SMS campaign ${campaignId} completed: ${successful} sent, ${failed} failed`);

    // Return success result
    return {
      success: true,
      successful: successful,
      failed: failed,
      total: recipients.length,
      stats: {
        total: recipients.length,
        delivered: successful,
        failed: failed,
        pending: 0
      }
    };

  } catch (error) {
    console.error(`Error sending SMS campaign ${campaignId}:`, error);

    // Update campaign status to failed
    try {
      await admin.firestore()
        .collection('sms_campaigns')
        .doc(campaignId)
        .update({
          status: 'failed',
          failedAt: admin.firestore.FieldValue.serverTimestamp(),
          error: error.message,
          errorDetails: error.stack
        });
    } catch (updateError) {
      console.error('Failed to update campaign status to failed:', updateError);
    }

    // Return error result
    return {
      success: false,
      error: error.message,
      successful: 0,
      failed: recipients.length,
      total: recipients.length
    };
  }
}

// Health check endpoint
app.get("/health", async (req, res) => {
  try {
    console.log('Health check started');
    res.setHeader('Content-Type', 'application/json');

    // Test Firestore connection
    let firestoreStatus = 'unknown';
    try {
      console.log('Testing Firestore connection...');
      await admin.firestore().collection('_health_check').doc('test').get();
      firestoreStatus = 'connected';
      console.log('Firestore connection successful');
    } catch (firestoreError) {
      firestoreStatus = 'error';
      console.error('Firestore health check failed:', firestoreError.message);
    }

    // Get API keys
    console.log('Getting API keys...');
    const apiKeys = getApiKeys();
    console.log('API keys retrieved:', {
      hasSemaphore: !!apiKeys.semaphore,
      semaphoreLength: apiKeys.semaphore ? apiKeys.semaphore.length : 0
    });

    // Test Semaphore API key
    let semaphoreStatus = 'not_configured';
    if (apiKeys.semaphore) {
      try {
        console.log('Testing Semaphore API connection...');
        // Test Semaphore API with a simple request using form data
        const formData = new URLSearchParams();
        formData.append('apikey', apiKeys.semaphore);

        const testResponse = await axios.get(`https://api.semaphore.co/api/v4/account?${formData.toString()}`, {
          timeout: 10000
        });
        semaphoreStatus = 'connected';
        console.log('Semaphore API test successful:', testResponse.data);
      } catch (semaphoreError) {
        semaphoreStatus = 'error';
        console.error('Semaphore API test failed:', semaphoreError.response?.data || semaphoreError.message);
      }
    } else {
      console.log('No Semaphore API key found');
    }

    console.log('Health check completed successfully');
    res.status(200).json({
      success: true,
      message: "SMS API is running",
      timestamp: new Date().toISOString(),
      version: "1.0.0",
      firestore: firestoreStatus,
      semaphore: semaphoreStatus,
      apiKeyConfigured: !!apiKeys.semaphore
    });
  } catch (error) {
    console.error('Health check failed with error:', error);
    res.status(500).json({
      success: false,
      message: "Health check failed",
      error: error.message,
      timestamp: new Date().toISOString()
    });
  }
});

// ✅ reCAPTCHA VERIFICATION ENDPOINT
app.post("/verify-recaptcha", async (req, res) => {
  try {
    const { token } = req.body;

    if (!token) {
      return res.status(400).json({ success: false, error: "Token is required" });
    }

    const secretKey = process.env.RECAPTCHA_SECRET_KEY || "6Ld7jVgsAAAAAMFfqkzH_0-5pZlBREzkopAjZWJw";

    // Call Google Verification API
    const response = await axios.post(
      "https://www.google.com/recaptcha/api/siteverify",
      null,
      {
        params: {
          secret: secretKey,
          response: token
        }
      }
    );

    const data = response.data;
    console.log('RECAPTCHA FULL RESPONSE:', data);

    if (data.success) {
      // Success! Return success and the score
      return res.status(200).json({
        success: true,
        score: data.score,
        action: data.action
      });
    } else {
      // Google said NO. Return the error codes.
      console.error('RECAPTCHA FAILED:', data['error-codes']);
      return res.status(403).json({
        success: false,
        error: "Verification failed",
        details: data['error-codes'],
        score: data.score
      });
    }
  } catch (error) {
    console.error("DEBUG - reCAPTCHA Error:", error.response?.data || error.message);
    return res.status(500).json({ success: false, error: "Internal server error" });
  }
});

// Global error handler to ensure all responses are valid JSON and DataTables compatible
app.use((error, req, res, next) => {
  console.error('Global error handler caught:', error);

  // Ensure response headers are set
  res.setHeader('Content-Type', 'application/json');
  res.setHeader('Cache-Control', 'no-cache');

  // Send valid JSON error response that's also DataTables compatible
  res.status(500).json({
    success: false,
    error: "Internal server error",
    message: "An unexpected error occurred",
    timestamp: new Date().toISOString(),
    data: [],
    draw: req.body?.draw || 1,
    recordsTotal: 0,
    recordsFiltered: 0
  });
});

// 404 handler for unmatched routes
app.use('*', (req, res) => {
  res.setHeader('Content-Type', 'application/json');
  res.status(404).json({
    success: false,
    error: "Not Found",
    message: "The requested endpoint does not exist",
    timestamp: new Date().toISOString(),
    data: [],
    draw: req.body?.draw || 1,
    recordsTotal: 0,
    recordsFiltered: 0
  });
});

// Deploy this as an HTTP function (moved to bottom)


// Export maps function
exports.maps = require('./maps').maps;

// Export Document AI function
exports.processDocument = require('./documentai').processDocument;

// Function to send push notification when a new notification is created
exports.sendPushNotification = onDocumentCreated('notifications/{notificationId}', async (event) => {
  try {
    const snapshot = event.data;
    if (!snapshot) return null;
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
      // If not a homeowner, check if user is a Skilled Worker
      const skilledWorkersSnapshot = await admin.firestore()
        .collection('skilled_workers')
        .doc(notificationData.userId)
        .get();

      if (skilledWorkersSnapshot.exists) {
        fcmToken = skilledWorkersSnapshot.data().fcmToken;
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
          channelId: ANDROID_NOTIFICATION_CHANNEL_ID,
          color: '#003B73',
          priority: 'high',
          defaultSound: false,
          sound: ANDROID_NOTIFICATION_SOUND,
          defaultVibrateTimings: true,
        },
      },
      apns: {
        payload: {
          aps: {
            sound: IOS_NOTIFICATION_SOUND,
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

// Admin Notification: New Skilled Worker Registration
exports.onSkilledWorkerCreated = onDocumentCreated('skilled_workers/{workerId}', async (event) => {
  try {
    const workerData = event.data.data();
    const workerId = event.params.workerId;
    const workerName = workerData.personalInfo?.fullName || workerData.fullName || 'A new skilled worker';

    const batch = admin.firestore().batch();

    // 1. Create notification for Super Admin
    const superAdminRef = admin.firestore().collection('admin_notifications').doc();
    batch.set(superAdminRef, {
      title: "🆕 New Worker Registration",
      message: `${workerName} has registered. Verifier Admin (PESO) can now review this application.`,
      type: 'info',
      targetRole: 'super_admin',
      workerId: workerId,
      read: false,
      createdAt: FieldValue.serverTimestamp()
    });

    // 2. Create notification for Verifier Admin (Direct Task)
    const verifierAdminRef = admin.firestore().collection('admin_notifications').doc();
    batch.set(verifierAdminRef, {
      title: "🚀 New Verification Task",
      message: `${workerName} has registered. Please review and verify their documents.`,
      type: 'warning', // Higher priority for the person who needs to act
      targetRole: 'verifier_admin',
      workerId: workerId,
      read: false,
      createdAt: FieldValue.serverTimestamp()
    });

    await batch.commit();
    console.log(`Admin notifications created for new worker: ${workerId}`);
    return { success: true };
  } catch (error) {
    console.error('Error in onSkilledWorkerCreated:', error);
    return { error: error.message };
  }
});

// Admin Notification: New Support Request
exports.onSupportRequestCreated = onDocumentCreated('support_requests/{requestId}', async (event) => {
  try {
    const data = event.data.data();
    const subject = data.subject || 'No Subject';
    const userName = data.userName || 'User';

    await admin.firestore().collection('admin_notifications').add({
      title: "New Support Ticket",
      message: `${userName} submitted a ticket: "${subject}"`,
      type: data.priority === 'high' ? 'error' : 'warning',
      ticketId: event.params.requestId,
      targetRole: 'super_admin', // Default to super admin
      read: false,
      createdAt: FieldValue.serverTimestamp()
    });

    return { success: true };
  } catch (error) {
    console.error('Error in onSupportRequestCreated:', error);
    return { error: error.message };
  }
});

// Admin Notification: New Booking Received
exports.onBookingCreatedAdminNotif = onDocumentCreated('bookings/{bookingId}', async (event) => {
  try {
    const data = event.data.data();
    const serviceName = data.jobType || data.serviceName || 'Service';
    const homeownerName = data.customerName || data.clientName || 'Homeowner';
    const workerName = (data.worker?.name || data.workerName || 'Worker');

    await admin.firestore().collection('admin_notifications').add({
      title: "New Booking Received",
      message: `${serviceName} booked by ${homeownerName} with ${workerName}.`,
      type: 'success',
      bookingId: event.params.bookingId,
      targetRole: 'super_admin', // Default to super admin
      read: false,
      createdAt: FieldValue.serverTimestamp()
    });

    return { success: true };
  } catch (error) {
    console.error('Error in onBookingCreatedAdminNotif:', error);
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

    // Get user ID (could be homeowner or Skilled Worker)
    const userId = afterData.userId || afterData.homeownerId;
    const workerId = afterData.workerId;

    // Determine who should receive the notification
    let recipientId;
    let recipientType;
    let title;
    let messageBody;

    // Get worker name if needed
    let workerName = 'the Skilled Worker';
    if (workerId && (afterData.status === 'declined' || afterData.status === 'Declined')) {
      try {
        const workerDoc = await admin.firestore().collection('skilled_workers').doc(workerId).get();
        if (workerDoc.exists) {
          const pData = workerDoc.data();
          if (pData.personalInfo && pData.personalInfo.fullName) {
            workerName = pData.personalInfo.fullName;
          }
        }
      } catch (e) {
        console.error('Error fetching worker name:', e);
      }
    }

    switch (afterData.status) {
      case 'accepted':
      case 'Confirmed':
        recipientId = userId; // Notify homeowner
        recipientType = 'homeowner';
        title = 'Booking Accepted';
        messageBody = `Your booking for ${afterData.jobType} has been accepted by the Skilled Worker.`;
        break;
      case 'Completion Requested':
        recipientId = workerId;
        recipientType = 'skilled_worker';
        title = 'Completion Verification Requested';
        messageBody = `${afterData.customerName || 'The homeowner'} has marked the ${afterData.jobType} booking as complete. Please verify to finalize the job.`;
        break;
      case 'completed':
      case 'Completed':
        recipientId = userId; // Notify homeowner
        recipientType = 'homeowner';
        title = 'Service Completed';
        messageBody = `Your ${afterData.jobType} service has been marked as completed. Please rate your experience.`;
        break;
      case 'cancelled':
      case 'Cancelled':
        if (afterData.cancelledBy === 'worker') {
          recipientId = userId; // Notify homeowner
          recipientType = 'homeowner';
          title = 'Booking Cancelled';
          messageBody = `Your ${afterData.jobType} booking has been cancelled by the Skilled Worker.`;
        } else {
          recipientId = workerId; // Notify Skilled Worker
          recipientType = 'skilled_worker';
          title = 'Booking Cancelled';
          messageBody = `The booking for ${afterData.jobType} has been cancelled by the homeowner.`;
        }
        break;
      case 'declined':
      case 'Declined':
        recipientId = userId; // Notify homeowner
        recipientType = 'homeowner';
        title = 'Booking Declined';
        messageBody = `Your ${afterData.jobType} booking request has been declined by ${workerName}.`;
        if (afterData.reason) {
          messageBody += ` Reason: ${afterData.reason}`;
        }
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
      message: messageBody,
      type: 'booking',
      bookingId: bookingId,
      timestamp: FieldValue.serverTimestamp(),
      isRead: false,
      actionData: {
        bookingId: bookingId,
        status: afterData.status,
      }
    });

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
        timestamp: FieldValue.serverTimestamp(),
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
    if (!snapshot) return null;
    const bookingData = snapshot.data();
    const bookingId = event.params.bookingId;

    // Only send notification if booking is Pending
    if (bookingData.status !== 'Pending') {
      return null;
    }

    console.log(`New booking created with ID: ${bookingId}`);

    // Get the Skilled Worker's FCM token
    const workerId = bookingData.workerId;
    if (!workerId) {
      console.log('No worker ID found in booking');
      return null;
    }

    const workerSnapshot = await admin.firestore()
      .collection('skilled_workers')
      .doc(workerId)
      .get();

    if (!workerSnapshot.exists) {
      console.log(`Worker document not found for ID: ${workerId}`);
      return null;
    }

    // Prepare notification details
    const jobType = bookingData.jobType || 'Service';
    const customerName = bookingData.customerName || 'A customer';
    const title = 'New Booking Request';
    const body = `${customerName} has requested ${jobType} service`;

    // Create notification document (this will trigger sendPushNotification)
    await admin.firestore().collection('notifications').add({
      userId: workerId,
      title: title,
      message: body,
      type: 'booking_request',
      timestamp: FieldValue.serverTimestamp(),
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

// Notify on new chat message (homeowner <-> Skilled Worker)
exports.sendNewMessageNotification = onDocumentCreated('chat_rooms/{chatRoomId}/messages/{messageId}', async (event) => {
  try {
    const messageSnap = event.data;
    if (!messageSnap) return null;
    const messageData = messageSnap.data();

    // Ignore system messages or empty content
    const msgType = (messageData.type || '').toString().toLowerCase();
    if (msgType === 'system') return null;

    const chatRoomId = event.params.chatRoomId;
    const chatRoomRef = admin.firestore().collection('chat_rooms').doc(chatRoomId);
    const chatRoomDoc = await chatRoomRef.get();
    if (!chatRoomDoc.exists) return null;
    const chat = chatRoomDoc.data();

    const customerId = chat.customerId;
    const workerId = chat.workerId;
    const customerName = chat.customerName || 'Customer';
    const workerName = chat.workerName || 'Skilled Worker';

    // Determine sender and recipient
    const senderId = messageData.senderId || messageData.sender || messageData.from || '';
    let recipientId;
    let recipientType;
    let senderDisplay = 'Someone';
    if (senderId && senderId === workerId) {
      // Worker sent → notify homeowner
      recipientId = customerId;
      recipientType = 'homeowner';
      senderDisplay = workerName;
      // increment unread for homeowner
      await chatRoomRef.update({ unreadCustomerMessages: admin.firestore.FieldValue.increment(1) });
    } else if (senderId && senderId === customerId) {
      // Homeowner sent → notify worker
      recipientId = workerId;
      recipientType = 'skilled_worker';
      senderDisplay = customerName;
      // increment unread for worker
      await chatRoomRef.update({ unreadWorkerMessages: admin.firestore.FieldValue.increment(1) });
    } else {
      // Fallback: if we cannot determine sender, notify both sides once
      const snippet = (messageData.text || messageData.message || '[New message]').toString();
      const payloadBase = {
        title: 'New Message',
        message: `${snippet.substring(0, 80)}${snippet.length > 80 ? '…' : ''}`,
        type: 'chat',
        chatRoomId: chatRoomId,
        timestamp: FieldValue.serverTimestamp(),
        isRead: false,
      };
      await Promise.all([
        admin.firestore().collection('notifications').add({
          userId: customerId,
          userType: 'homeowner',
          ...payloadBase,
        }),
        admin.firestore().collection('notifications').add({
          userId: workerId,
          userType: 'skilled_worker',
          ...payloadBase,
        }),
      ]);
      return { success: true, notified: 'both' };
    }

    // Compose message snippet
    const snippet = (messageData.text || messageData.message || '[New message]').toString();
    const title = 'New Message';
    const body = `${senderDisplay}: ${snippet.substring(0, 80)}${snippet.length > 80 ? '…' : ''}`;

    // Create a notification document (triggers sendPushNotification)
    await admin.firestore().collection('notifications').add({
      userId: recipientId,
      userType: recipientType,
      title: title,
      message: body,
      type: 'chat',
      chatRoomId: chatRoomId,
      timestamp: FieldValue.serverTimestamp(),
      isRead: false,
      actionData: {
        chatRoomId: chatRoomId,
      },
    });

    return { success: true };
  } catch (error) {
    console.error('Error sending new message notification:', error);
    return { error: error.message };
  }
});

// New function to send notification when a new booking is created
exports.sendNewBookingNotification = onDocumentCreated('bookings/{bookingId}', async (event) => {
  try {
    const snapshot = event.data;
    if (!snapshot) return null;
    const bookingData = snapshot.data();
    const bookingId = event.params.bookingId;

    if (bookingData.status !== 'Pending') return null;

    const workerId = bookingData.workerId;
    if (!workerId) return null;

    const workerSnapshot = await admin.firestore().collection('skilled_workers').doc(workerId).get();
    if (!workerSnapshot.exists) return null;

    const fcmToken = workerSnapshot.data().fcmToken;
    if (!fcmToken) return null;

    const jobType = bookingData.jobType || 'Service';
    const customerName = bookingData.customerName || 'A customer';
    const title = 'New Booking Request';
    const body = `${customerName} has requested ${jobType} service`;

    const message = {
      token: fcmToken,
      notification: { title, body },
      data: { notificationId: bookingId, type: 'booking_request', bookingId },
    };

    await admin.messaging().send(message);
    await admin.firestore().collection('notifications').add({
      userId: workerId,
      title,
      message: body,
      type: 'booking_request',
      timestamp: admin.firestore.FieldValue.serverTimestamp(),
      isRead: false,
      actionData: { bookingId, requiresAction: true },
    });

    await admin.firestore().collection('bookings').doc(bookingId).update({ notificationSent: true });
    return { success: true };
  } catch (error) {
    console.error('Error sending booking notification:', error);
    return { error: error.message };
  }
});

// Export the Express app as a single function
exports.api = onRequest({
  memory: '256MiB',
  timeoutSeconds: 60,
  region: 'us-central1',
}, app);

// Expose Maps functionality
const { maps } = require("./maps");
exports.maps = maps;

// Export Document AI function
exports.processDocument = require('./documentai').processDocument;
