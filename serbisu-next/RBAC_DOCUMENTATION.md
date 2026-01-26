# SerBisU Admin Portal - RBAC Implementation

## Overview
This document describes the Role-Based Access Control (RBAC) system implemented in the SerBisU Admin Portal, featuring a two-tier verification system for skilled workers.

## Admin Roles

### 1. Super Administrator (`super_admin`)
**Full Access** - Complete control over all platform features

#### Permissions:
- ✅ Create, read, update, and delete users (homeowners)
- ✅ Create, read, update, delete, verify, and reject skilled workers
- ✅ Perform **preliminary verification** of skilled workers
- ✅ Perform **final verification** of skilled workers
- ✅ View analytics and reports
- ✅ Manage platform settings (banners, services, categories, tips)
- ✅ Create and manage admin accounts
- ✅ Send SMS announcements
- ✅ View system logs
- ✅ Handle support requests

#### Dashboard Access:
- Dashboard
- Homeowners
- Skilled Workers
- Analytics
- Settings
- SMS Announcements
- Logs
- Support Requests

---

### 2. Verifier Administrator (`verifier_admin`)
**Limited Access** - Focused on skilled worker verification and monitoring

#### Permissions:
- ✅ Read skilled worker information
- ✅ Perform **final verification** of preliminarily verified workers
- ✅ Reject skilled worker applications
- ✅ View analytics (read-only)
- ❌ Cannot access user management
- ❌ Cannot modify platform settings
- ❌ Cannot create admin accounts
- ❌ Cannot send SMS announcements
- ❌ Cannot view logs or support requests

#### Dashboard Access:
- Dashboard
- Skilled Workers (verification only)
- Analytics (read-only)

---

## Two-Tier Verification System

### Verification Workflow

```
┌─────────────┐
│   PENDING   │ ← New skilled worker registration
└──────┬──────┘
       │
       │ Super Admin performs initial review
       ↓
┌──────────────────────┐
│ PRELIMINARY_VERIFIED │ ← Passed initial verification
└──────┬───────────────┘
       │
       │ Verifier Admin (or Super Admin) performs final review
       ↓
┌─────────────┐
│  VERIFIED   │ ← Fully verified, can receive jobs
└─────────────┘
```

### Status Types

1. **Pending** (`pending`)
   - Initial status for new registrations
   - Awaiting preliminary verification
   - Worker cannot receive jobs

2. **Preliminary Verified** (`preliminary_verified`)
   - Passed initial verification by Super Admin
   - Awaiting final verification by Verifier Admin
   - Worker cannot receive jobs yet
   - SMS notification sent to worker

3. **Verified** (`verified`)
   - Fully verified and approved
   - Can receive and complete jobs
   - SMS notification sent to worker

4. **Rejected** (`rejected`)
   - Application rejected with reason
   - Worker notified via SMS with rejection reason
   - Can reapply after updating information

### Verification Process

#### For Super Admin:
1. **Preliminary Verification** (Pending → Preliminary Verified)
   - Review worker documents (ID, clearances, etc.)
   - Verify OCR data matches documents
   - Check service information and experience
   - Click "Preliminary Verify" button
   - System sends SMS: "Your application has passed initial verification..."

2. **Final Verification** (Preliminary Verified → Verified)
   - Can also perform final verification if needed
   - Click "Final Verify" button
   - System sends SMS: "Your account has been fully verified..."

#### For Verifier Admin:
1. **Final Verification Only** (Preliminary Verified → Verified)
   - Can only verify workers in "preliminary_verified" status
   - Reviews documents and information
   - Makes final approval decision
   - Click "Final Verify" button
   - System sends SMS: "Your account has been fully verified..."

### Rejection Process
- Both admin types can reject at any stage
- Must provide rejection reason
- Worker receives SMS with rejection details
- Worker can update information and reapply

---

## Implementation Details

### File Structure

```
serbisu-next/
├── lib/
│   ├── rbac.ts                 # RBAC configuration and helper functions
│   ├── auth-context.tsx        # Authentication context provider
│   └── firebase.ts             # Firebase configuration
├── app/
│   ├── layout.tsx              # Root layout with AuthProvider
│   ├── skilled-workers/
│   │   └── page.tsx            # Skilled workers management with 2-tier verification
│   └── settings/
│       └── page.tsx            # Admin account management
└── components/
    ├── Sidebar.tsx             # Role-based navigation menu
    ├── DashboardLayout.tsx     # Protected layout wrapper
    └── Topbar.tsx              # Top navigation bar
```

### Key Functions

#### `hasPermission(role, resource, action)`
Checks if a role has permission to perform an action on a resource.

```typescript
if (hasPermission(user.role, 'skilled_workers', 'verify')) {
    // Show verification button
}
```

#### `canAccessRoute(role, route)`
Checks if a role can access a specific route.

```typescript
if (canAccessRoute(user.role, '/settings')) {
    // Show settings link
}
```

#### `getRoleDisplayName(role)`
Returns human-readable role name.

```typescript
getRoleDisplayName('super_admin') // Returns: "Super Administrator"
```

---

## Creating Admin Accounts

### Via Settings Page (Super Admin Only)

1. Navigate to **Settings** → **Admin Accounts**
2. Click **"Add Admin Account"**
3. Fill in the form:
   - Full Name
   - Email Address
   - Profile Photo (optional)
   - **Admin Role**: Select role type
     - **Super Administrator**: Full access
     - **Verifier Administrator**: Limited to verification
4. Click **"Add New"**

### Role Selection Guidance

**Choose Super Administrator when:**
- Admin needs full platform control
- Admin will manage settings and configurations
- Admin will handle user management
- Admin will create other admin accounts

**Choose Verifier Administrator when:**
- Admin only needs to verify skilled workers
- Admin should not modify platform settings
- Admin requires limited, focused access
- You want to delegate verification workload

---

## Skilled Worker Monitoring (Verifier Admin)

### Available Information

Verifier Admins can view comprehensive worker information:

#### Personal Information
- Full Name
- Email Address
- Phone Number
- Age
- Address/Location

#### Service Information
- Service Type (e.g., Plumber, Electrician)
- Provider Type (Freelancer/Business)
- Professional Bio
- Years of Experience
- Working Hours
- Service Areas

#### Verification Documents
- ID Front & Back
- Face Scan
- Barangay Clearance
- Business Permit (for businesses)
- SEC/DTI Registration (for businesses)
- Proof of Work samples

#### OCR Verification Data
- Detected ID Type
- Extracted Name
- License Number
- Date of Birth
- Address from ID
- Raw OCR text

#### Performance Metrics
- Rating (out of 5 stars)
- Jobs Completed
- Active Jobs
- Activity Status (Active/Inactive)
- Last Seen timestamp

---

## Security Features

### Authentication
- Firebase Authentication for secure login
- Session management with automatic logout
- Protected routes requiring authentication

### Authorization
- Role-based access control at route level
- Permission checks for sensitive actions
- UI elements hidden based on permissions

### Audit Trail
- Verification actions tracked with admin UID
- Timestamps for all verification stages
- Rejection reasons stored for accountability

---

## SMS Notifications

### Automated Messages

1. **Preliminary Verification**
   ```
   Hi [Name], your SerBisU provider application has passed initial 
   verification. It will be reviewed by our verification team for 
   final approval.
   ```

2. **Final Verification**
   ```
   Hi [Name], your SerBisU provider account has been fully verified. 
   You can now receive jobs.
   ```

3. **Rejection**
   ```
   Hi [Name], your SerBisU provider application was rejected: [Reason]. 
   You may update your details and reapply.
   ```

---

## Best Practices

### For Super Admins
1. Create verifier admin accounts to distribute workload
2. Perform thorough preliminary verification before passing to verifiers
3. Review verification history before making final decisions
4. Provide clear, actionable rejection reasons

### For Verifier Admins
1. Carefully review all documents before final verification
2. Cross-check OCR data with uploaded documents
3. Verify contact information is accurate
4. Ensure service information matches qualifications
5. Provide detailed rejection reasons when declining

### General Guidelines
1. Always verify document authenticity
2. Check for consistency across all information
3. Ensure worker meets platform standards
4. Communicate clearly with workers via SMS
5. Maintain professional standards in all interactions

---

## Troubleshooting

### Common Issues

**Issue**: Verifier admin cannot verify a worker
- **Solution**: Check if worker is in "preliminary_verified" status. Verifier admins can only verify workers who have passed preliminary verification.

**Issue**: Super admin sees "preliminary verify" instead of "final verify"
- **Solution**: This is correct behavior. Super admins see different button text based on current status (pending vs preliminary_verified).

**Issue**: Cannot access certain menu items
- **Solution**: Check your role. Some features are restricted to super admins only.

**Issue**: SMS not sending
- **Solution**: Verify SMS API configuration in Firebase Functions. Check worker has valid phone number.

---

## Future Enhancements

Potential improvements to the RBAC system:

1. **Additional Roles**
   - Content Manager (banners, tips only)
   - Support Agent (support requests only)
   - Analytics Viewer (read-only analytics)

2. **Enhanced Permissions**
   - Granular permissions per feature
   - Custom role creation
   - Permission templates

3. **Audit Logging**
   - Detailed action logs
   - Admin activity reports
   - Compliance tracking

4. **Workflow Automation**
   - Auto-assign workers to verifiers
   - Verification queue management
   - SLA tracking for verification times

---

## Support

For questions or issues with the RBAC system:
1. Check this documentation first
2. Review the code comments in `lib/rbac.ts`
3. Contact the development team
4. Submit an issue in the project repository

---

**Last Updated**: January 26, 2026
**Version**: 1.0.0
