# Secure SMS Setup for FixUp Admin Portal

## Overview
This system provides secure SMS messaging using Semaphore API without exposing your API key in the frontend code.

## Security Features
- ✅ API key stored securely on Firebase Functions server
- ✅ No API key exposure in browser/client code
- ✅ Automatic phone number formatting for Philippines (+63)
- ✅ Rate limiting and error handling
- ✅ Campaign tracking and delivery reports

## Setup Instructions

### 1. Install Dependencies
```bash
cd functions
npm install
```

### 2. Set Environment Variables in Firebase

#### Option A: Using Firebase CLI (Recommended)
```bash
firebase functions:config:set semaphore.api_key="YOUR_SEMAPHORE_API_KEY"
firebase functions:config:set semaphore.sender_name="FixUp"
```

#### Option B: Using Firebase Console
1. Go to Firebase Console > Functions > Configuration
2. Add environment variable: `SEMAPHORE_API_KEY`
3. Set value to your Semaphore API key

### 3. Deploy Functions
```bash
firebase deploy --only functions
```

### 4. Update Frontend Configuration
The frontend will automatically detect the environment and use the correct API endpoint:
- Local development: `http://localhost:5001/homemaster/us-central1/api`
- Production: `https://us-central1-homemaster.cloudfunctions.net/api`

## API Endpoints

### POST /create-sms-campaign
Creates and sends SMS campaigns to selected recipient groups.

**Request Body:**
```json
{
  "title": "Campaign Title",
  "message": "SMS message content (max 160 chars)",
  "recipientGroups": ["homeowners", "service_providers", "active_users"],
  "customRecipients": ["+639123456789", "+639876543210"],
  "scheduledFor": "2024-01-15T10:00:00Z" // Optional
}
```

**Response:**
```json
{
  "success": true,
  "campaignId": "generated_id",
  "totalRecipients": 150,
  "status": "sending"
}
```

### POST /send-sms
Direct SMS sending endpoint (used internally by campaigns).

## Recipient Groups

- **homeowners**: All active homeowners
- **service_providers**: All active service providers  
- **active_users**: Users active in the last 30 days

## Phone Number Format
The system automatically formats Philippine phone numbers:
- `09123456789` → `+639123456789`
- `9123456789` → `+639123456789`
- `+639123456789` → `+639123456789` (unchanged)

## Error Handling
- Invalid phone numbers are filtered out
- Failed SMS deliveries are tracked
- Campaign status is updated in real-time
- Detailed error messages for debugging

## Monitoring
- Check Firebase Functions logs for delivery status
- Monitor SMS campaigns in the admin portal
- Track delivery success/failure rates

## Security Notes
- Never commit API keys to version control
- Use Firebase environment variables for sensitive data
- API key is only accessible from the server
- All SMS requests are validated server-side

## Troubleshooting

### Common Issues

1. **"SMS service not configured"**
   - Check if `SEMAPHORE_API_KEY` is set in Firebase Functions config
   - Verify the API key is valid

2. **"No valid recipients found"**
   - Ensure users have phone numbers in their profiles
   - Check if recipient groups are properly selected

3. **"Message exceeds 160 character limit"**
   - Shorten your SMS message
   - Consider splitting into multiple messages

4. **Function deployment fails**
   - Check Firebase CLI is up to date
   - Verify you have proper permissions
   - Check function logs for specific errors

### Testing
1. Start local emulator: `firebase emulators:start --only functions`
2. Test with local endpoint: `http://localhost:5001/homemaster/us-central1/api`
3. Check function logs for debugging information

## Support
For issues or questions, check:
1. Firebase Functions logs
2. Browser console for frontend errors
3. Network tab for API request/response details
