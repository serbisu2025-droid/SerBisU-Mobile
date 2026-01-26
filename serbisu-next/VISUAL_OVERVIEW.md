# SerBisU RBAC System - Visual Overview

## System Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                     SerBisU Admin Portal                         │
│                    (Next.js + Firebase)                          │
└─────────────────────────────────────────────────────────────────┘
                              │
                              │
                    ┌─────────▼─────────┐
                    │   AuthProvider    │
                    │ (auth-context.tsx)│
                    └─────────┬─────────┘
                              │
                    ┌─────────▼─────────┐
                    │   RBAC System     │
                    │    (rbac.ts)      │
                    └─────────┬─────────┘
                              │
                ┌─────────────┴─────────────┐
                │                           │
        ┌───────▼────────┐         ┌───────▼────────┐
        │  Super Admin   │         │ Verifier Admin │
        │  (Full Access) │         │ (Limited Access)│
        └───────┬────────┘         └───────┬────────┘
                │                           │
                │                           │
    ┌───────────┴──────────┐       ┌───────┴────────┐
    │ All Dashboard Pages  │       │ Limited Pages  │
    │ • Dashboard          │       │ • Dashboard    │
    │ • Homeowners         │       │ • Skilled      │
    │ • Skilled Workers    │       │   Workers      │
    │ • Logs               │       │ • Analytics    │
    │ • Analytics          │       │   (Read-only)  │
    │ • SMS                │       └────────────────┘
    │ • Support            │
    │ • Settings           │
    └──────────────────────┘
```

## Two-Tier Verification Flow

```
┌──────────────────────────────────────────────────────────────────────┐
│                    Skilled Worker Registration                        │
│                    (Mobile App Submission)                            │
└────────────────────────────┬─────────────────────────────────────────┘
                             │
                             │ Worker submits:
                             │ • Personal info
                             │ • Documents (ID, clearances)
                             │ • Service details
                             │
                    ┌────────▼────────┐
                    │   STATUS:       │
                    │   PENDING       │
                    │   ⏳            │
                    └────────┬────────┘
                             │
                             │
        ┌────────────────────┴────────────────────┐
        │    TIER 1: PRELIMINARY VERIFICATION     │
        │         (Super Admin Only)              │
        │                                         │
        │  Actions:                               │
        │  • Review documents                     │
        │  • Verify OCR data                      │
        │  • Check service info                   │
        │  • Validate experience                  │
        │                                         │
        │  Decision:                              │
        │  ┌─────────┐         ┌─────────┐       │
        │  │ Approve │   or    │ Reject  │       │
        │  └────┬────┘         └────┬────┘       │
        └───────┼──────────────────┼─────────────┘
                │                  │
                │                  │
    ┌───────────▼──────────┐      │
    │   STATUS:            │      │
    │   PRELIMINARY        │      │
    │   VERIFIED           │      │
    │   ⊙                  │      │
    │                      │      │
    │ SMS: "Passed initial │      │
    │ verification..."     │      │
    └───────────┬──────────┘      │
                │                  │
                │                  │
        ┌───────┴──────────────────┴──────────┐
        │   TIER 2: FINAL VERIFICATION        │
        │   (Verifier Admin or Super Admin)   │
        │                                      │
        │  Actions:                            │
        │  • Final document review             │
        │  • Cross-check all information       │
        │  • Verify contact details            │
        │  • Confirm service qualifications    │
        │                                      │
        │  Decision:                           │
        │  ┌─────────┐         ┌─────────┐    │
        │  │ Approve │   or    │ Reject  │    │
        │  └────┬────┘         └────┬────┘    │
        └───────┼──────────────────┼──────────┘
                │                  │
                │                  │
    ┌───────────▼──────────┐  ┌───▼──────────┐
    │   STATUS:            │  │   STATUS:    │
    │   VERIFIED           │  │   REJECTED   │
    │   ✓                  │  │   ✗          │
    │                      │  │              │
    │ SMS: "Fully verified │  │ SMS: "Reject-│
    │ can receive jobs"    │  │ ed: [reason]"│
    │                      │  │              │
    │ • Can receive jobs   │  │ • Can reapply│
    │ • Visible to clients │  │ • Must fix   │
    │ • Active in platform │  │   issues     │
    └──────────────────────┘  └──────────────┘
```

## Role Permissions Matrix

```
┌────────────────────────┬──────────────┬──────────────┐
│      FEATURE           │ Super Admin  │Verifier Admin│
├────────────────────────┼──────────────┼──────────────┤
│ Dashboard              │      ✓       │      ✓       │
├────────────────────────┼──────────────┼──────────────┤
│ Homeowners             │      ✓       │      ✗       │
├────────────────────────┼──────────────┼──────────────┤
│ Skilled Workers        │      ✓       │      ✓       │
│  - View List           │      ✓       │      ✓       │
│  - View Details        │      ✓       │      ✓       │
│  - Prelim. Verify      │      ✓       │      ✗       │
│  - Final Verify        │      ✓       │      ✓       │
│  - Reject              │      ✓       │      ✓       │
│  - Delete              │      ✓       │      ✗       │
├────────────────────────┼──────────────┼──────────────┤
│ Analytics              │      ✓       │   ✓ (Read)   │
├────────────────────────┼──────────────┼──────────────┤
│ Settings               │      ✓       │      ✗       │
│  - General             │      ✓       │      ✗       │
│  - Banners             │      ✓       │      ✗       │
│  - Services            │      ✓       │      ✗       │
│  - Tips                │      ✓       │      ✗       │
│  - Admin Accounts      │      ✓       │      ✗       │
│  - Security            │      ✓       │      ✗       │
├────────────────────────┼──────────────┼──────────────┤
│ SMS Announcements      │      ✓       │      ✗       │
├────────────────────────┼──────────────┼──────────────┤
│ Logs                   │      ✓       │      ✗       │
├────────────────────────┼──────────────┼──────────────┤
│ Support Requests       │      ✓       │      ✗       │
└────────────────────────┴──────────────┴──────────────┘

Legend:
✓ = Full Access
✓ (Read) = Read-only Access
✗ = No Access
```

## Verification Status States

```
┌─────────────────────────────────────────────────────────────┐
│                    Status Transitions                        │
└─────────────────────────────────────────────────────────────┘

    PENDING
       │
       │ Super Admin: Preliminary Verify
       ↓
    PRELIMINARY_VERIFIED
       │
       │ Verifier Admin: Final Verify
       │ OR
       │ Super Admin: Final Verify
       ↓
    VERIFIED
    
    
    Any Status
       │
       │ Any Admin: Reject
       ↓
    REJECTED
       │
       │ Worker: Reapply
       ↓
    PENDING (new cycle)
```

## Worker Information Visibility

```
┌─────────────────────────────────────────────────────────────┐
│         Information Visible to Verifier Admin               │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  📋 PERSONAL INFORMATION                                    │
│  ├─ Full Name                                               │
│  ├─ Email Address                                           │
│  ├─ Phone Number                                            │
│  ├─ Age                                                     │
│  └─ Address/Location                                        │
│                                                             │
│  🔧 SERVICE INFORMATION                                     │
│  ├─ Service Type (e.g., Plumber, Electrician)              │
│  ├─ Provider Type (Freelancer/Business)                     │
│  ├─ Professional Bio                                        │
│  ├─ Years of Experience                                     │
│  ├─ Working Hours                                           │
│  └─ Service Areas                                           │
│                                                             │
│  📄 VERIFICATION DOCUMENTS                                  │
│  ├─ ID Front & Back                                         │
│  ├─ Face Scan                                               │
│  ├─ Barangay Clearance                                      │
│  ├─ Business Permit (if business)                           │
│  └─ SEC/DTI Registration (if business)                      │
│                                                             │
│  🤖 OCR VERIFICATION DATA                                   │
│  ├─ Detected ID Type                                        │
│  ├─ Extracted Name                                          │
│  ├─ License Number                                          │
│  ├─ Date of Birth                                           │
│  ├─ Address from ID                                         │
│  └─ Raw OCR Text                                            │
│                                                             │
│  📊 PERFORMANCE METRICS                                     │
│  ├─ Rating (★ out of 5)                                     │
│  ├─ Jobs Completed                                          │
│  ├─ Active Jobs                                             │
│  ├─ Activity Status (Active/Inactive)                       │
│  └─ Last Seen Timestamp                                     │
│                                                             │
│  🔐 VERIFICATION HISTORY                                    │
│  ├─ Preliminary Verified By (Admin UID)                     │
│  ├─ Preliminary Verified At (Timestamp)                     │
│  ├─ Final Verified By (Admin UID)                           │
│  └─ Final Verified At (Timestamp)                           │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

## SMS Notification Flow

```
┌─────────────────────────────────────────────────────────────┐
│                  SMS Notification Timeline                   │
└─────────────────────────────────────────────────────────────┘

Worker Registration
       │
       ↓
    [PENDING]
       │
       │ Super Admin: Preliminary Verify
       ↓
    📱 SMS #1: "Your application has passed initial 
              verification. It will be reviewed by our 
              verification team for final approval."
       │
       ↓
    [PRELIMINARY_VERIFIED]
       │
       │ Verifier Admin: Final Verify
       ↓
    📱 SMS #2: "Your SerBisU provider account has been 
              fully verified. You can now receive jobs."
       │
       ↓
    [VERIFIED]


Alternative Path (Rejection):

    Any Status
       │
       │ Any Admin: Reject with Reason
       ↓
    📱 SMS: "Your SerBisU provider application was 
           rejected: [REASON]. You may update your 
           details and reapply."
       │
       ↓
    [REJECTED]
```

## Database Schema

```
┌─────────────────────────────────────────────────────────────┐
│                  Firestore Collections                       │
└─────────────────────────────────────────────────────────────┘

admins/
  └─ {adminUid}/
      ├─ fullName: string
      ├─ email: string
      ├─ role: "super_admin" | "verifier_admin"
      ├─ status: "active" | "inactive"
      ├─ photoURL?: string
      └─ createdAt: timestamp

skilled_workers/
  └─ {workerId}/
      ├─ personalInfo: {...}
      ├─ serviceInfo: {...}
      ├─ status: "pending" | "preliminary_verified" | 
      │          "verified" | "rejected"
      ├─ isVerified: boolean
      ├─ preliminaryVerifiedBy?: string (admin UID)
      ├─ preliminaryVerifiedAt?: timestamp
      ├─ finalVerifiedBy?: string (admin UID)
      ├─ finalVerifiedAt?: timestamp
      ├─ rejectionReason?: string
      ├─ rejectedBy?: string (admin UID)
      ├─ rejectedAt?: timestamp
      └─ ... (other worker fields)
```

## Component Hierarchy

```
App (layout.tsx)
 └─ AuthProvider
     └─ DashboardLayout
         ├─ Sidebar (role-based menu)
         │   ├─ Role Badge
         │   └─ Filtered Menu Items
         ├─ Topbar
         └─ Page Content
             ├─ Dashboard
             ├─ Skilled Workers
             │   ├─ Filters
             │   ├─ Worker List
             │   └─ Worker Details Modal
             │       ├─ Personal Info
             │       ├─ Service Info
             │       ├─ Documents
             │       ├─ OCR Data
             │       ├─ Verification History
             │       └─ Action Buttons
             ├─ Analytics
             └─ Settings (super admin only)
                 ├─ General
                 ├─ Banners
                 ├─ Services
                 ├─ Tips
                 ├─ Admin Accounts
                 └─ Security
```

## Quick Reference

### Status Colors
- 🟢 **Verified**: Green badge - Fully approved
- 🔵 **Preliminary Verified**: Blue badge - Awaiting final approval
- 🟠 **Pending**: Orange badge - Awaiting initial review
- 🔴 **Rejected**: Red badge - Application declined

### Admin Roles
- 👑 **Super Admin**: Full platform control
- 🛡️ **Verifier Admin**: Verification specialist

### Key Actions
- **Preliminary Verify**: Super Admin → Pending to Preliminary Verified
- **Final Verify**: Verifier/Super Admin → Preliminary Verified to Verified
- **Reject**: Any Admin → Any Status to Rejected

---

**For detailed implementation details, see:**
- `RBAC_DOCUMENTATION.md` - Complete documentation
- `RBAC_SUMMARY.md` - Quick implementation summary
- `TESTING_GUIDE.md` - Step-by-step testing instructions
