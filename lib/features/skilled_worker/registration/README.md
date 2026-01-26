# Skilled Worker Registration Flow - Refactored with GetX

This document describes the reorganized skilled worker registration flow with GetX state management and navigation.

## New Registration Order

The registration flow has been reorganized as follows:

1. **Phone Verification** - Enter mobile number
2. **OTP Verification** - Verify phone with 6-digit code
3. **Personal Information** - Name, Date of Birth, Bio
4. **Location** - Select service location (existing screen - needs GetX update)
5. **Face Scan** - Face verification (existing screen - needs GetX update)
6. **ID Type Selection** - Choose ID type (NEW FEATURE - ✅ Complete)
7. **ID Verification** - Upload ID documents (existing screen - needs GetX update)
8. **Service Offers** - Select services (existing screen - needs GetX update)
9. **Skills Selection** - Choose skills (existing screen - needs GetX update)
10. **Working Hours** - Set availability (existing screen - needs GetX update)
11. **Price Rate** - Set pricing (existing screen - needs GetX update)
12. **Summary** - Review and submit (existing screen - needs GetX update)
13. **Success** - Confirmation screen (existing screen - needs GetX update)

## Architecture

### GetX Implementation

The new architecture uses GetX for:
- **State Management**: Reactive state with `.obs` variables
- **Navigation**: Named routes with `Get.toNamed()`
- **Dependency Injection**: Controllers bound to views
- **Data Persistence**: Shared `RegistrationController` across all steps

### File Structure

```
lib/features/skilled_worker/registration/
├── controllers/
│   ├── registration_controller.dart              # ✅ Main shared controller
│   ├── phone_verification_controller.dart        # ✅ Phone input logic
│   ├── otp_verification_controller.dart          # ✅ OTP verification logic
│   ├── personal_info_controller.dart             # ✅ Personal info logic
│   ├── id_type_selection_controller.dart         # ✅ ID type selection logic
│   ├── location_controller.dart                  # ⏳ TODO
│   ├── face_scan_controller.dart                 # ⏳ TODO
│   ├── document_upload_controller.dart           # ⏳ TODO
│   ├── service_selection_controller.dart         # ⏳ TODO
│   ├── skills_selection_controller.dart          # ⏳ TODO
│   ├── working_hours_controller.dart             # ⏳ TODO
│   ├── price_rate_controller.dart                # ⏳ TODO
│   └── registration_summary_controller.dart      # ⏳ TODO
├── bindings/
│   └── registration_binding.dart                 # ✅ GetX bindings
├── views/
│   ├── phone_verification_view.dart              # ✅ NEW
│   ├── otp_verification_view.dart                # ✅ NEW (replaces old)
│   ├── personal_info_view.dart                   # ✅ NEW
│   ├── id_type_selection_view.dart               # ✅ NEW FEATURE
│   ├── location_screen.dart                      # ⏳ Existing (needs GetX)
│   ├── face_scan_screen.dart                     # ⏳ Existing (needs GetX)
│   ├── document_upload_screen.dart               # ⏳ Existing (needs GetX)
│   ├── service_offer_selection.dart              # ⏳ Existing (needs GetX)
│   ├── skills_selection_screen.dart              # ⏳ Existing (needs GetX)
│   ├── service_working_hours.dart                # ⏳ Existing (needs GetX)
│   ├── price_rate_screen.dart                    # ⏳ Existing (needs GetX)
│   ├── registration_summary_screen.dart          # ⏳ Existing (needs GetX)
│   └── registration_success_screen.dart          # ⏳ Existing (needs GetX)
├── utils/
│   └── registration_progress.dart                # ✅ Updated with new order
└── widgets/
    └── registration_steps_widget.dart            # Existing helper widgets
```

## Completed Features ✅

1. **RegistrationController** - Central data management
   - Stores all registration data reactively
   - Validation methods for each step
   - Data persistence across navigation
   
2. **Phone Verification (Step 1)**
   - Philippine number validation (+63 format)
   - Clean, modern UI
   - Proper error handling

3. **OTP Verification (Step 2)**
   - 6-digit OTP input with visual feedback
   - Auto-send on screen load
   - Resend with 60-second countdown
   - API integration with Cloud Functions

4. **Personal Information (Step 3)**
   - Full name input
   - Date of birth picker (18+ validation)
   - Bio text area (500 char limit)
   - Form validation

5. **ID Type Selection (Step 6 - NEW)**
   - Three ID types: Driver's License, National ID, UMID
   - Visual card selection UI
   - Icon and description for each type
   - Saves selection to registration data

6. **Registration Progress Utility**
   - Updated with new step order
   - Shows current step out of total
   - Progress bar visualization

7. **Routes & Navigation**
   - New named routes with GetX
   - Proper bindings for each screen
   - Entry point updated in role selection

## Remaining Work ⏳

### High Priority

1. **Update Existing Screens to Use GetX**
   - Location screen (Step 4)
   - Face scan screen (Step 5)
   - Document upload screen (Step 7)
   - Service offers (Step 8)
   - Skills selection (Step 9)
   - Working hours (Step 10)
   - Price rate (Step 11)
   - Summary (Step 12)
   - Success (Step 13)

2. **Create Missing Controllers**
   - One for each remaining screen
   - Should use RegistrationController for data storage
   - Follow same pattern as existing controllers

3. **Update Navigation**
   - Replace `Navigator.push` with `Get.toNamed()`
   - Remove `userData` parameter passing (use GetX controller instead)
   - Update all `MaterialPageRoute` to GetX routes

4. **Add Missing Routes**
   - Register all remaining screens in `app_pages.dart`
   - Create bindings for each route
   - Test navigation flow

### Medium Priority

5. **Update Document Upload**
   - Integrate selected ID type from step 6
   - Filter OCR logic based on ID type
   - Update validation messages

6. **Testing**
   - Test complete flow end-to-end
   - Verify data persistence across steps
   - Test back navigation
   - Test validation at each step

### Low Priority

7. **Polish & UX Improvements**
   - Add loading states
   - Improve error messages
   - Add animations between steps
   - Add confirmation dialogs for back navigation

## Usage

### Starting Registration

From role selection screen:
```dart
Get.toNamed('/registration/phone');
```

### Accessing Registration Data

In any controller:
```dart
final registrationController = Get.find<RegistrationController>();
final phoneNumber = registrationController.phoneNumber.value;
final userData = registrationController.getUserData();
```

### Navigation Between Steps

```dart
// From controller:
await Get.toNamed('/registration/next-step');

// From view:
onPressed: () => Get.toNamed('/registration/next-step'),
```

### Data Validation

```dart
// Check if step is complete
if (registrationController.isPhoneVerified()) {
  // Proceed
}

// Check all steps
if (registrationController.isRegistrationComplete()) {
  // Submit
}
```

## API Integration

The flow integrates with Firebase Cloud Functions:

- **OTP Request**: `POST /api/otp/request`
- **OTP Verify**: `POST /api/otp/verify`
- **SMS Send**: `POST /api/send-sms`

## Key Benefits of GetX Refactor

1. **Centralized State**: All registration data in one place
2. **Type Safety**: Strong typing with Dart
3. **Reactivity**: Auto-updates UI when data changes
4. **Simplified Navigation**: Named routes instead of MaterialPageRoute
5. **Better Testing**: Controllers can be unit tested
6. **Less Boilerplate**: No need to pass userData everywhere
7. **Memory Management**: Automatic disposal of controllers
8. **Dependency Injection**: Easy access to shared controllers

## Migration Guide

To update an existing screen:

1. **Create Controller**
   ```dart
   class MyScreenController extends GetxController {
     final isLoading = false.obs;
     
     Future<void> proceed() async {
       final regController = Get.find<RegistrationController>();
       // Update registration data
       regController.setSomeData(data);
       // Navigate
       await Get.toNamed('/next-screen');
     }
   }
   ```

2. **Update View**
   ```dart
   class MyScreenView extends GetView<MyScreenController> {
     @override
     Widget build(BuildContext context) {
       return Scaffold(
         body: Obx(() => /* reactive UI */),
       );
     }
   }
   ```

3. **Add Route**
   ```dart
   GetPage(
     name: AppRoutes.myScreen,
     page: () => const MyScreenView(),
     binding: BindingsBuilder(() {
       Get.lazyPut(() => MyScreenController());
     }),
   ),
   ```

4. **Update Navigation**
   ```dart
   // Old:
   Navigator.push(context, MaterialPageRoute(...));
   
   // New:
   Get.toNamed('/registration/my-screen');
   ```

## Notes

- The `RegistrationController` uses `fenix: true` to persist during the entire flow
- All validation is done in controllers, not in views
- Use `Obx()` widget for reactive UI updates
- Always call `Get.find<RegistrationController>()` to access shared data
- Phone numbers are normalized to +63 format for API consistency

---

**Last Updated**: January 25, 2026  
**Status**: Partially Complete (Steps 1-3, 6 done; Steps 4-5, 7-13 pending)  
**Next Steps**: Update remaining screens to use GetX pattern
