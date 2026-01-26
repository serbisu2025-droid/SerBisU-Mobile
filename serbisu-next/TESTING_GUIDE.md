# Testing Guide for RBAC Implementation

## Prerequisites

Before testing, ensure:
1. ✅ Firebase project is configured
2. ✅ Development server can run (`npm run dev`)
3. ✅ You have super admin access to the application
4. ✅ SMS API is configured (optional but recommended)

## Running the Development Server

If you encounter PowerShell execution policy issues, run:

```powershell
# Option 1: Run in Command Prompt instead
cmd
npm run dev

# Option 2: Bypass execution policy temporarily
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
npm run dev

# Option 3: Use npx
npx next dev
```

The server should start at `http://localhost:3000`

## Test Plan

### Phase 1: Verify RBAC Setup

#### Test 1.1: Check Super Admin Access
1. Log in with your existing admin account
2. **Expected**: You should see all menu items in sidebar:
   - Dashboard
   - Homeowners
   - Skilled Workers
   - Logs
   - Analytics
   - SMS Announcements
   - Support Requests
   - Settings
3. **Expected**: Role badge shows "Super Administrator"

#### Test 1.2: Check Settings Access
1. Navigate to **Settings** → **Admin Accounts**
2. **Expected**: You can see "Add Admin Account" button
3. Click "Add Admin Account"
4. **Expected**: Modal opens with role dropdown showing:
   - Super Administrator
   - Verifier Administrator
5. **Expected**: Role description updates when you change selection

### Phase 2: Create Verifier Admin

#### Test 2.1: Create Verifier Admin Account
1. In Settings → Admin Accounts, click "Add Admin Account"
2. Fill in the form:
   ```
   Full Name: Test Verifier
   Email: verifier@test.com
   Role: Verifier Administrator
   ```
3. Click "Add New"
4. **Expected**: New admin appears in the list
5. **Expected**: Role shows as "Verifier Administrator"

#### Test 2.2: Create Firebase Auth Account
Since the admin creation only creates a Firestore document, you need to:

1. Go to Firebase Console → Authentication
2. Add user manually:
   - Email: verifier@test.com
   - Password: (set a test password)
3. Copy the UID
4. Update the Firestore document in `admins` collection:
   - Document ID should match the Firebase Auth UID
   - Or create new document with the UID as document ID

**Alternative**: Implement Firebase Admin SDK in your backend to create auth users automatically.

### Phase 3: Test Verifier Admin Access

#### Test 3.1: Login as Verifier Admin
1. Log out from super admin
2. Log in with verifier admin credentials
3. **Expected**: Sidebar shows only:
   - Dashboard
   - Skilled Workers
   - Analytics
4. **Expected**: Role badge shows "Verifier Administrator"
5. **Expected**: No access to Settings, Users, SMS, Logs, Support

#### Test 3.2: Attempt Restricted Access
1. Try to manually navigate to `/settings`
2. **Expected**: Either redirected or shows error (depending on implementation)
3. Try to navigate to `/users`
4. **Expected**: Either redirected or shows error

### Phase 4: Test Two-Tier Verification

#### Test 4.1: Preliminary Verification (Super Admin)
1. Log in as **Super Admin**
2. Go to **Skilled Workers**
3. Find a worker with status "Pending"
4. Click the eye icon to view details
5. Review all information and documents
6. Click **"Preliminary Verify"** button
7. **Expected**: 
   - Alert: "Worker moved to preliminary verification stage"
   - Worker status changes to "Preliminary Verified" (blue badge)
   - SMS sent to worker (if SMS configured)
   - Verification history shows preliminary verification info

#### Test 4.2: Check Preliminary Status
1. Return to Skilled Workers list
2. **Expected**: Worker shows:
   - Status badge: "⊙ Preliminary" (blue)
   - Small text: "Awaiting final verification"
3. Click eye icon again
4. **Expected**: 
   - Button text changed to "Final Verify"
   - Verification history section shows preliminary verification details

#### Test 4.3: Final Verification (Verifier Admin)
1. Log out and log in as **Verifier Admin**
2. Go to **Skilled Workers**
3. Find the preliminarily verified worker
4. **Expected**: Can see the worker in the list
5. Click eye icon to view details
6. **Expected**: Can see all worker information:
   - Personal info (name, age, email, phone, address)
   - Service details
   - Documents
   - OCR data
   - Verification history
7. Click **"Final Verify"** button
8. **Expected**:
   - Alert: "Worker fully verified successfully"
   - Worker status changes to "Verified" (green badge)
   - SMS sent to worker
   - Verification history shows both preliminary and final verification

#### Test 4.4: Attempt Invalid Verification
1. As **Verifier Admin**, find a "Pending" worker
2. Try to change status to "Verified" via dropdown
3. **Expected**: Alert: "Verifier admins can only verify workers that have passed preliminary verification"
4. **Expected**: Status does not change

### Phase 5: Test Rejection Flow

#### Test 5.1: Reject Worker (Any Admin)
1. Log in as any admin type
2. Go to Skilled Workers
3. Find a worker (any status except verified)
4. Click eye icon
5. Click **"Reject"** button
6. **Expected**: Prompt asks for rejection reason
7. Enter reason: "Incomplete documents"
8. **Expected**:
   - Worker status changes to "Rejected" (red badge)
   - SMS sent with rejection reason
   - Worker can reapply

### Phase 6: Test Worker Monitoring

#### Test 6.1: View Worker Details (Verifier Admin)
1. Log in as **Verifier Admin**
2. Go to Skilled Workers
3. Click eye icon on any worker
4. **Expected**: Can view all information:

**Personal Information:**
- ✅ Full Name
- ✅ Email Address
- ✅ Phone Number
- ✅ Age
- ✅ Address/Location

**Service Information:**
- ✅ Service Type
- ✅ Provider Type
- ✅ Professional Bio
- ✅ Years of Experience
- ✅ Working Hours
- ✅ Service Areas

**Documents:**
- ✅ ID Front & Back
- ✅ Face Scan
- ✅ Barangay Clearance
- ✅ Business documents (if applicable)

**OCR Data:**
- ✅ Detected ID Type
- ✅ Extracted Name
- ✅ License Number
- ✅ Date of Birth
- ✅ Address

**Performance:**
- ✅ Rating
- ✅ Jobs Completed
- ✅ Active Jobs
- ✅ Activity Status

### Phase 7: Test Filters and Search

#### Test 7.1: Filter by Status
1. Go to Skilled Workers
2. Use status filter dropdown
3. **Expected**: Can filter by:
   - All Statuses
   - Verified
   - Pending
4. **Expected**: List updates to show only matching workers

#### Test 7.2: Search Workers
1. Enter worker name in search box
2. **Expected**: List filters in real-time
3. Clear search
4. **Expected**: Full list returns

## Expected Behavior Summary

### Super Admin Can:
- ✅ See all menu items
- ✅ Create verifier admin accounts
- ✅ Perform preliminary verification (Pending → Preliminary Verified)
- ✅ Perform final verification (Preliminary Verified → Verified)
- ✅ Skip preliminary and directly verify (if needed)
- ✅ Reject workers at any stage
- ✅ Access all features

### Verifier Admin Can:
- ✅ See limited menu (Dashboard, Skilled Workers, Analytics)
- ✅ View all worker information
- ✅ Perform final verification (Preliminary Verified → Verified)
- ✅ Reject workers
- ❌ Cannot access Settings
- ❌ Cannot create admin accounts
- ❌ Cannot verify pending workers directly
- ❌ Cannot access Users, SMS, Logs, Support

### Verifier Admin Cannot:
- ❌ Verify workers in "Pending" status
- ❌ Access Settings page
- ❌ Create admin accounts
- ❌ Send SMS announcements
- ❌ View system logs
- ❌ Manage support requests
- ❌ Manage homeowners

## Troubleshooting

### Issue: "Authentication required" alert
**Solution**: User object is null. Check:
1. AuthProvider is wrapping the app
2. Firebase auth is initialized
3. User is logged in

### Issue: Verifier admin can see all menu items
**Solution**: Check:
1. Admin document in Firestore has correct `role` field
2. Role is exactly 'verifier_admin' (case-sensitive)
3. AuthContext is fetching role correctly

### Issue: Cannot verify worker
**Solution**: Check:
1. Worker status matches expected status for your role
2. Super admin: can verify pending or preliminary_verified
3. Verifier admin: can only verify preliminary_verified

### Issue: SMS not sending
**Solution**: Check:
1. SMS API is configured in `/api/sms`
2. Worker has valid phone number
3. SMS service credentials are correct

### Issue: Verification history not showing
**Solution**: Check:
1. Worker has `preliminaryVerifiedBy` or `finalVerifiedBy` fields
2. Timestamps are Firestore Timestamp objects
3. Modal is rendering verification history section

## Database Verification

After testing, verify in Firestore:

### Check Admins Collection
```
admins/[uid]
{
  fullName: "Test Verifier",
  email: "verifier@test.com",
  role: "verifier_admin",
  status: "active",
  createdAt: [timestamp]
}
```

### Check Skilled Workers Collection
```
skilled_workers/[workerId]
{
  status: "preliminary_verified" or "verified",
  preliminaryVerifiedBy: "[admin-uid]",
  preliminaryVerifiedAt: [timestamp],
  finalVerifiedBy: "[admin-uid]",
  finalVerifiedAt: [timestamp],
  isVerified: true (if fully verified)
}
```

## Success Criteria

✅ **RBAC Implementation Successful If:**
1. Super admin sees all menu items
2. Verifier admin sees only 3 menu items
3. Role badge displays correctly for both roles
4. Super admin can create verifier admin accounts
5. Verifier admin cannot access restricted pages

✅ **Two-Tier Verification Successful If:**
1. Super admin can preliminary verify pending workers
2. Status changes to "preliminary_verified"
3. Verifier admin can final verify preliminary_verified workers
4. Status changes to "verified" after final verification
5. Verifier admin cannot verify pending workers directly
6. SMS notifications sent at each stage
7. Verification history displays correctly

## Next Steps After Testing

1. ✅ Update Firestore security rules for new fields
2. ✅ Implement Firebase Admin SDK for auth user creation
3. ✅ Add email notifications (optional)
4. ✅ Create admin activity logs
5. ✅ Add verification queue management
6. ✅ Implement verification SLA tracking

## Support

If you encounter issues:
1. Check browser console for errors
2. Check Firebase Console for auth/database issues
3. Review `RBAC_DOCUMENTATION.md` for detailed info
4. Check code comments in `lib/rbac.ts` and `lib/auth-context.tsx`
