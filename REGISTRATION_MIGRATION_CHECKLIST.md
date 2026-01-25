# Registration Flow Migration Checklist

## Overview
This checklist tracks the migration of the skilled worker registration flow to the new GetX-based architecture with reorganized steps.

## Migration Status

### ✅ Completed Tasks

- [x] Created base `RegistrationController` for shared state
- [x] Created `RegistrationBinding` for dependency injection
- [x] Updated `registration_progress.dart` with new step order
- [x] Created Phone Verification (Step 1)
  - [x] Controller
  - [x] View
  - [x] Route registration
  - [x] Binding
- [x] Created OTP Verification (Step 2)
  - [x] Controller
  - [x] View
  - [x] Route registration
  - [x] Binding
- [x] Created Personal Information (Step 3)
  - [x] Controller
  - [x] View
  - [x] Route registration
  - [x] Binding
- [x] Created ID Type Selection (Step 6) - NEW FEATURE
  - [x] Controller
  - [x] View
  - [x] Route registration
  - [x] Binding
- [x] Updated `app_routes.dart` with new routes
- [x] Updated `app_pages.dart` with route definitions
- [x] Updated `role_selection.dart` to start new flow
- [x] Created comprehensive README documentation

### ⏳ Pending Tasks

#### Location Screen (Step 4)
- [ ] Create `LocationController`
- [ ] Convert `location_screen.dart` to use GetX
- [ ] Remove `userData` parameter, use `RegistrationController`
- [ ] Update navigation to use `Get.toNamed('/registration/face-scan')`
- [ ] Add route binding
- [ ] Test navigation flow

#### Face Scan (Step 5)
- [ ] Create `FaceScanController`
- [ ] Convert `face_scan_screen.dart` to use GetX
- [ ] Remove `userData` parameter, use `RegistrationController`
- [ ] Update navigation to use `Get.toNamed('/registration/id-type')`
- [ ] Add route binding
- [ ] Test camera functionality

#### Document Upload (Step 7)
- [ ] Create `DocumentUploadController`
- [ ] Convert `document_upload_screen.dart` to use GetX
- [ ] Integrate with ID type from step 6
- [ ] Update OCR logic based on selected ID type
- [ ] Remove `userData` parameter, use `RegistrationController`
- [ ] Update navigation to use `Get.toNamed('/registration/services')`
- [ ] Add route binding
- [ ] Test file upload and OCR

#### Service Offers (Step 8)
- [ ] Create `ServiceOfferController`
- [ ] Convert `service_offer_selection.dart` to use GetX
- [ ] Remove `userData` parameter, use `RegistrationController`
- [ ] Update navigation to use `Get.toNamed('/registration/skills')`
- [ ] Add route binding
- [ ] Test service selection

#### Skills Selection (Step 9)
- [ ] Create `SkillsSelectionController`
- [ ] Convert `skills_selection_screen.dart` to use GetX
- [ ] Remove `userData` parameter, use `RegistrationController`
- [ ] Update navigation to use `Get.toNamed('/registration/working-hours')`
- [ ] Add route binding
- [ ] Test skills selection

#### Working Hours (Step 10)
- [ ] Create `WorkingHoursController`
- [ ] Convert `service_working_hours.dart` to use GetX
- [ ] Remove `userData` parameter, use `RegistrationController`
- [ ] Update navigation to use `Get.toNamed('/registration/pricing')`
- [ ] Add route binding
- [ ] Test time picker

#### Price Rate (Step 11)
- [ ] Create `PriceRateController`
- [ ] Convert `price_rate_screen.dart` to use GetX
- [ ] Remove `userData` parameter, use `RegistrationController`
- [ ] Update navigation to use `Get.toNamed('/registration/summary')`
- [ ] Add route binding
- [ ] Test price input

#### Registration Summary (Step 12)
- [ ] Create `RegistrationSummaryController`
- [ ] Convert `registration_summary_screen.dart` to use GetX
- [ ] Remove `userData` parameter, use `RegistrationController`
- [ ] Update Firebase upload logic
- [ ] Update navigation to use `Get.toNamed('/registration/success')`
- [ ] Add route binding
- [ ] Test submission

#### Registration Success (Step 13)
- [ ] Create `RegistrationSuccessController`
- [ ] Convert `registration_success_screen.dart` to use GetX
- [ ] Update navigation to dashboard
- [ ] Add route binding

### 🧪 Testing Tasks

- [ ] Test complete flow from start to finish
- [ ] Test data persistence across all steps
- [ ] Test back navigation (ensure data preserved)
- [ ] Test form validations at each step
- [ ] Test error handling and recovery
- [ ] Test with poor network conditions
- [ ] Test OTP flow
- [ ] Test file uploads
- [ ] Test Firebase submission
- [ ] Test navigation to dashboard after success

### 🎨 Polish Tasks

- [ ] Add consistent loading states
- [ ] Add smooth transitions between steps
- [ ] Add confirmation dialog for back button
- [ ] Improve error messages
- [ ] Add success animations
- [ ] Add network error recovery
- [ ] Add progress save/resume feature
- [ ] Add skip option for optional steps
- [ ] Add help tooltips
- [ ] Add accessibility features

### 📚 Documentation Tasks

- [ ] Update main project README
- [ ] Add inline code documentation
- [ ] Create API integration guide
- [ ] Create troubleshooting guide
- [ ] Add contribution guidelines
- [ ] Create video tutorial (optional)

## Priority Order

1. **Critical Path** (Blocks testing):
   - Location Controller & View
   - Face Scan Controller & View
   - Document Upload Controller & View
   - Service Offers Controller & View
   - Skills Selection Controller & View
   - Working Hours Controller & View
   - Price Rate Controller & View
   - Summary Controller & View
   - Success Controller & View

2. **High Priority** (Needed for launch):
   - Complete flow testing
   - Error handling
   - Data validation

3. **Medium Priority** (UX improvements):
   - Loading states
   - Transitions
   - Better error messages

4. **Low Priority** (Nice to have):
   - Polish tasks
   - Advanced features
   - Documentation videos

## Quick Reference

### Controller Template
```dart
class MyStepController extends GetxController {
  final isLoading = false.obs;
  final formKey = GlobalKey<FormState>();
  
  Future<void> proceedToNext() async {
    if (!formKey.currentState!.validate()) return;
    
    isLoading.value = true;
    try {
      final regController = Get.find<RegistrationController>();
      // Save data
      regController.setData(data);
      // Navigate
      await Get.toNamed('/registration/next-step');
    } catch (e) {
      Get.snackbar('Error', 'Something went wrong');
    } finally {
      isLoading.value = false;
    }
  }
}
```

### View Template
```dart
class MyStepView extends GetView<MyStepController> {
  const MyStepView({super.key});
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(/* ... */),
      body: Column(
        children: [
          RegistrationProgress.buildProgressIndicator(
            SkilledWorkerRegistrationScreen.myStep,
          ),
          // Content
          Obx(() => /* Reactive UI */),
        ],
      ),
    );
  }
}
```

### Route Registration
```dart
GetPage(
  name: AppRoutes.registrationMyStep,
  page: () => const MyStepView(),
  binding: BindingsBuilder(() {
    Get.lazyPut(() => MyStepController());
  }),
),
```

## Notes

- Always use `Get.find<RegistrationController>()` for data access
- Use `Obx()` for reactive UI updates
- Dispose TextEditingControllers in `onClose()`
- Add proper error handling with `Get.snackbar()`
- Test each screen individually before integration testing
- Keep the old `userData` code commented initially for reference
- Update progress enum in `registration_progress.dart` if needed

---

**Last Updated**: January 25, 2026  
**Completed**: 8/13 screens (61.5%)  
**Estimated Time to Complete**: 4-6 hours for remaining screens
