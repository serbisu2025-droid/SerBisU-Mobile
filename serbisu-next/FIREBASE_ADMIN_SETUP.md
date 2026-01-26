# Firebase Admin SDK Setup Guide

## Overview
This guide will help you set up Firebase Admin SDK to enable automatic admin account creation with authentication directly from the admin panel.

## Step 1: Install Firebase Admin SDK

Run one of the following commands in your project directory:

```bash
# Using npm
npm install firebase-admin

# Using yarn
yarn add firebase-admin

# Using pnpm
pnpm add firebase-admin
```

**Note**: If you encounter PowerShell execution policy errors, run the command in Command Prompt (cmd) instead:
```bash
cmd
npm install firebase-admin
```

## Step 2: Get Firebase Service Account Credentials

1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Select your project (serbisu-d3fef)
3. Click the gear icon ⚙️ → **Project settings**
4. Navigate to the **Service accounts** tab
5. Click **Generate new private key**
6. Click **Generate key** in the confirmation dialog
7. A JSON file will be downloaded to your computer

## Step 3: Extract Credentials from JSON File

Open the downloaded JSON file. It will look something like this:

```json
{
  "type": "service_account",
  "project_id": "serbisu-d3fef",
  "private_key_id": "abc123...",
  "private_key": "-----BEGIN PRIVATE KEY-----\nMIIEvQIBADANBg...\n-----END PRIVATE KEY-----\n",
  "client_email": "firebase-adminsdk-xxxxx@serbisu-d3fef.iam.gserviceaccount.com",
  "client_id": "123456789...",
  "auth_uri": "https://accounts.google.com/o/oauth2/auth",
  "token_uri": "https://oauth2.googleapis.com/token",
  ...
}
```

You need these three values:
- `project_id`
- `client_email`
- `private_key`

## Step 4: Create .env.local File

1. In your project root (`c:\Users\Admin\SerBisU\serbisu-next`), create a file named `.env.local`
2. Add the following content (replace with your actual values):

```env
# Firebase Admin SDK Configuration
FIREBASE_PROJECT_ID=serbisu-d3fef
FIREBASE_CLIENT_EMAIL=firebase-adminsdk-xxxxx@serbisu-d3fef.iam.gserviceaccount.com
FIREBASE_PRIVATE_KEY="-----BEGIN PRIVATE KEY-----\nMIIEvQIBADANBg...\n-----END PRIVATE KEY-----\n"
```

**Important Notes:**
- The private key must be wrapped in double quotes
- Keep the `\n` characters in the private key (they represent line breaks)
- Do NOT remove or modify the `-----BEGIN PRIVATE KEY-----` and `-----END PRIVATE KEY-----` parts

### Example:
```env
FIREBASE_PROJECT_ID=serbisu-d3fef
FIREBASE_CLIENT_EMAIL=firebase-adminsdk-abc12@serbisu-d3fef.iam.gserviceaccount.com
FIREBASE_PRIVATE_KEY="-----BEGIN PRIVATE KEY-----\nMIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQC...(very long string)...xyz\n-----END PRIVATE KEY-----\n"
```

## Step 5: Verify .env.local is Ignored by Git

Make sure `.env.local` is in your `.gitignore` file to prevent committing sensitive credentials:

```gitignore
# .gitignore
.env.local
.env*.local
```

## Step 6: Restart Development Server

After creating `.env.local`, restart your development server:

```bash
# Stop the current server (Ctrl+C)
# Then restart:
npm run dev
```

## Step 7: Test Admin Creation

1. Log in to your admin panel as super admin
2. Go to **Settings** → **Admin Accounts**
3. Click **"Add Admin Account"**
4. Fill in the form:
   - Full Name: Test Admin
   - Email: test@example.com
   - Password: test123 (minimum 6 characters)
   - Role: Verifier Administrator
5. Click **"Add New"**
6. **Expected Result**: Success message appears
7. The new admin can now log in with the email and password you set

## Troubleshooting

### Error: "Cannot find module 'firebase-admin'"
**Solution**: Install the package:
```bash
npm install firebase-admin
```

### Error: "Missing required fields"
**Solution**: Check that all environment variables are set in `.env.local`

### Error: "Invalid private key"
**Solution**: 
- Make sure the private key is wrapped in double quotes
- Ensure `\n` characters are preserved
- Copy the entire key including BEGIN and END markers

### Error: "Email already exists"
**Solution**: The email is already registered in Firebase Authentication. Use a different email or delete the existing user from Firebase Console → Authentication.

### Error: "Password must be at least 6 characters"
**Solution**: Enter a password with 6 or more characters.

### Environment variables not loading
**Solution**:
1. Ensure file is named exactly `.env.local` (not `.env.local.txt`)
2. Restart the development server
3. Check that the file is in the project root directory

## Security Best Practices

1. **Never commit `.env.local`** to version control
2. **Rotate credentials regularly** (generate new service account keys)
3. **Limit service account permissions** in Firebase Console if possible
4. **Use different credentials** for development and production
5. **Keep the JSON file secure** - delete it after extracting the values

## API Endpoint Details

The admin creation API is located at:
```
/api/admin/create
```

**Request:**
```json
POST /api/admin/create
{
  "email": "admin@example.com",
  "password": "securepassword",
  "fullName": "Admin Name",
  "role": "super_admin" | "verifier_admin",
  "photoURL": "https://..." (optional)
}
```

**Response (Success):**
```json
{
  "success": true,
  "uid": "firebase-user-id",
  "message": "Admin account created successfully"
}
```

**Response (Error):**
```json
{
  "error": "Error message"
}
```

## What Happens When You Create an Admin

1. **Firebase Authentication**: A new user is created with email and password
2. **Firestore Database**: An admin document is created in the `admins` collection
3. **User Can Login**: The new admin can immediately log in with their credentials
4. **Role-Based Access**: The admin sees menu items based on their role

## Next Steps

After setup:
1. ✅ Create a verifier admin account to test
2. ✅ Test login with the new account
3. ✅ Verify role-based access works correctly
4. ✅ Test the two-tier verification workflow

## Support

If you encounter issues:
1. Check the browser console for error messages
2. Check the server console (terminal) for API errors
3. Verify all environment variables are set correctly
4. Ensure Firebase Admin SDK is installed
5. Check Firebase Console for any authentication errors

---

**Last Updated**: January 26, 2026
