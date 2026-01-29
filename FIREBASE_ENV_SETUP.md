# Firebase Functions Environment Variables Setup

## Issue
Firebase Functions v2 does **NOT** automatically load `.env` files in production. Environment variables must be set in Firebase Console.

## Solution

### Option 1: Set in Firebase Console (Recommended for Production)

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project: **serbisu-d3fef**
3. Navigate to **Functions** → **Configuration**
4. Go to **Environment variables** tab
5. Add the following environment variable:
   - **Name**: `DOCUMENT_AI_IDENTITY_PROOFING_PROCESSOR_ID`
   - **Value**: `197b2db309807e2b`
6. Click **Save**
7. Redeploy your functions:
   ```bash
   cd functions
   firebase deploy --only functions:processDocument
   ```

### Option 2: Set via Firebase CLI

```bash

```

### Option 3: For Local Development

The `.env` file in `functions/.env` will be loaded automatically via dotenv for local development.

## Verify Configuration

After setting the environment variable, check the function logs:
```bash
firebase functions:log --only processDocument
```

You should see:
```
✅ Identity Document Proofing is configured and will be used for verification
   Using Processor ID: 197b2db309807e2b
```

## Current Configuration

Your `.env` file has:
- `DOCUMENT_AI_IDENTITY_PROOFING_PROCESSOR_ID=197b2db309807e2b` ✅

This needs to be set in Firebase Console for deployed functions to work.

## Troubleshooting

If you still see "not configured" error:
1. Check Firebase Console → Functions → Configuration → Environment variables
2. Verify the variable name is exactly: `DOCUMENT_AI_IDENTITY_PROOFING_PROCESSOR_ID`
3. Verify the value is: `197b2db309807e2b`
4. Redeploy the function after setting the variable
5. Check function logs for detailed error messages
