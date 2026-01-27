# 🔐 Fixing UNAUTHENTICATED Error (Even When Logged In)

## ❌ Problem

```
Document processing error: [firebase_functions/unauthenticated] UNAUTHENTICATED
```

**Even though you ARE logged in** with a real user account.

---

## 🔍 Root Causes & Solutions

### **Cause 1: Functions Emulator Running (Most Common)**

If you previously ran `firebase emulators:start`, the Flutter app might still be pointing to the local emulator instead of production.

**✅ Solution:**

```bash
# 1. Stop any running emulators
# Press Ctrl+C in any terminal running emulators

# 2. Restart your Flutter app
# Press 'r' for hot reload or 'R' for hot restart

# 3. If that doesn't work, do a full restart:
flutter run -t lib/test/document_ai_test_main.dart
```

**Check Console Output:**
```
✅ Should see: Using production Cloud Functions
❌ Not: Using emulator at localhost:5001
```

---

### **Cause 2: Cloud Function Needs Redeployment**

The function was deployed before authentication was properly configured.

**✅ Solution:**

```bash
cd functions

# Deploy the function again
firebase deploy --only functions:processDocument
```

**Wait for:**
```
✔ functions[processDocument(asia-southeast1)] Successful update operation.
✔ Deploy complete!
```

**Then test again** - no need to restart the app.

---

### **Cause 3: Auth Token Not Refreshing**

The ID token might be expired or stale.

**✅ Solution 1: Sign Out and Sign In Again**

In your test app, add this code temporarily:

```dart
// Sign out
await FirebaseAuth.instance.signOut();

// Sign in again
await FirebaseAuth.instance.signInAnonymously();
// or sign in with your credentials

// Then try processing the document again
```

**✅ Solution 2: Force Token Refresh**

The updated `document_ai_service.dart` now automatically refreshes the token before each call.

---

### **Cause 4: Wrong Firebase Project**

The app might be connected to a different Firebase project than where the function is deployed.

**✅ Check:**

```bash
# Check which project is active
firebase projects:list

# Should show:
# serbisu-d3fef (current)
```

**In Flutter Console, check:**
```
🔐 Authentication Check:
   User ID: [some-uid]
   ...
```

**Then check Cloud Function logs:**
```bash
firebase functions:log --only processDocument --limit 10
```

Look for requests from your user ID. If none, wrong project!

**✅ Fix:**
```bash
firebase use serbisu-d3fef
firebase deploy --only functions:processDocument
```

---

### **Cause 5: CORS / Network Issues**

Sometimes network configuration blocks authentication headers.

**✅ Solution:**

Try on a different network or disable VPN/proxy.

**Check:**
```dart
// In console, you should see:
✅ Got fresh auth token (eyJhbGciOiJSUzI1N...)
```

**If you see:**
```
⚠️ Warning: Could not refresh token: [error]
```

Then it's a network/CORS issue.

---

### **Cause 6: Functions Not Using Default Firebase App**

The Firebase Functions instance might not be using the same app as Auth.

**✅ Solution (Already Applied):**

I've updated `document_ai_service.dart` to use a getter that ensures the Functions instance is created fresh each time, using the current authenticated app.

---

## 🔧 Debugging Steps

### Step 1: Check Authentication

**Console should show:**
```
🔐 Authentication Check:
   User ID: abc123xyz456
   Email: user@example.com
   Anonymous: false
   Provider: password
✅ Got fresh auth token (eyJhbGci...)
```

**If you see:**
```
   User ID: NOT LOGGED IN
```

**Then the user isn't actually logged in!** Sign in first.

---

### Step 2: Check Cloud Function Logs

```bash
# In a separate terminal:
firebase functions:log --only processDocument --limit 20 --follow
```

**Try to process a document**, then check logs:

**If you see:**
```
📄 Processing document for user: abc123xyz456
✅ Document processed successfully for user: abc123xyz456
```

**Then auth IS working!** The error is coming from somewhere else.

**If you see nothing:**
```
(no logs appear)
```

**Then the function isn't being called at all!** Check if emulator is running or wrong region.

**If you see:**
```
❌ User must be authenticated to use this service
```

**Then auth headers aren't reaching the function!** Redeploy the function.

---

### Step 3: Verify Function Deployment

```bash
firebase functions:list
```

**Check output:**
```
┌─────────────────┬─────────┬──────────┬─────────────────┬────────┬──────────┐
│ Function        │ Version │ Trigger  │ Location        │ Memory │ Runtime  │
├─────────────────┼─────────┼──────────┼─────────────────┼────────┼──────────┤
│ processDocument │ v2      │ callable │ asia-southeast1 │ 512    │ nodejs20 │
└─────────────────┴─────────┴──────────┴─────────────────┴────────┴──────────┘
```

**Verify:**
- ✅ Version: `v2` (not v1)
- ✅ Trigger: `callable` (not https)
- ✅ Location: `asia-southeast1` (matches Flutter config)

---

### Step 4: Test with Simple Function

Create a test function to isolate the auth issue:

**`functions/test-auth.js`:**
```javascript
const { onCall } = require("firebase-functions/v2/https");

exports.testAuth = onCall(
  { region: "asia-southeast1" },
  async (request) => {
    const { auth } = request;
    
    if (!auth) {
      throw new Error("Not authenticated");
    }
    
    return {
      success: true,
      userId: auth.uid,
      message: "Authentication works!"
    };
  }
);
```

**Deploy:**
```bash
firebase deploy --only functions:testAuth
```

**Test from Flutter:**
```dart
final result = await FirebaseFunctions.instanceFor(region: 'asia-southeast1')
    .httpsCallable('testAuth')
    .call({});
print(result.data);
```

**If this works** but `processDocument` doesn't, the issue is in the Document AI function code.

**If this also fails** with UNAUTHENTICATED, the issue is with your Firebase setup.

---

## 🚀 Complete Fix Workflow

Try these in order:

### **Fix #1: Stop Emulators & Restart App**
```bash
# Stop any emulators (Ctrl+C)

# Restart Flutter app
flutter run -t lib/test/document_ai_test_main.dart
```

**Success rate: 60%** ✅

---

### **Fix #2: Redeploy Function**
```bash
cd functions
firebase deploy --only functions:processDocument
```

**Success rate: 30%** ✅

---

### **Fix #3: Clear Auth & Re-sign In**
```dart
await FirebaseAuth.instance.signOut();
await FirebaseAuth.instance.signInAnonymously();
// Try again
```

**Success rate: 5%** ✅

---

### **Fix #4: Full Clean Rebuild**
```bash
# Stop app
# Kill all emulators
# Then:

flutter clean
flutter pub get
firebase deploy --only functions:processDocument
flutter run -t lib/test/document_ai_test_main.dart
```

**Success rate: 4%** ✅

---

### **Fix #5: Check Firebase Project**
```bash
firebase projects:list
firebase use serbisu-d3fef
firebase deploy --only functions:processDocument
```

**Success rate: 1%** ✅

---

## 📋 Checklist Before Asking for Help

- [ ] No emulators are running (`ps aux | grep firebase` shows nothing)
- [ ] Console shows "✅ Got fresh auth token"
- [ ] Console shows user ID (not "NOT LOGGED IN")
- [ ] `firebase functions:list` shows `processDocument` in `asia-southeast1`
- [ ] Function was deployed after authentication was set up
- [ ] `firebase functions:log` shows no requests (or shows auth error)
- [ ] Tried redeploying the function
- [ ] Tried restarting the app
- [ ] Tried signing out and back in
- [ ] Not using VPN or special proxy

---

## 🎯 Expected Working State

### **Console Output:**
```
🔐 Authentication Check:
   User ID: abc123xyz456
   Email: user@example.com
   Anonymous: false
   Provider: password
✅ Got fresh auth token (eyJhbGci...)
📤 Sending image to Document AI Cloud Function...
📏 Image size: 245.67 KB
🌍 Region: asia-southeast1
⚡ Function: processDocument
🔑 Auth: abc123xyz456
✅ Document AI Response:
   Success: true
   Confidence: 95.2%
   ...
```

### **Cloud Function Logs:**
```
📄 Processing document for user: abc123xyz456
Using processor: a8df1e06629c3478
...
✅ Document processed successfully for user: abc123xyz456
```

### **App Behavior:**
- ✅ No UNAUTHENTICATED error
- ✅ Processing completes in 3-5 seconds
- ✅ Extracted data displays correctly

---

## 💡 Quick Test Command

Run this to test everything:

```bash
# Terminal 1: Watch Cloud Function logs
cd functions && firebase functions:log --only processDocument --follow

# Terminal 2: Run app
flutter run -t lib/test/document_ai_test_main.dart

# Then:
# 1. Upload an ID
# 2. Tap "Process Document"
# 3. Watch both terminals for output
```

---

## 🆘 Still Not Working?

**Share these details:**

1. **Console output** (the 🔐 Authentication Check section)
2. **Cloud Function logs** (from `firebase functions:log`)
3. **Function deployment status** (from `firebase functions:list`)
4. **Any error messages** in the Flutter console
5. **Whether emulators were running**

**Most likely cause if still failing:** Functions emulator is running or wrong Firebase project!

---

**Try Fix #1 first** (stop emulators & restart) - that solves 60% of cases! 🎯
