import 'package:get/get.dart';
import 'package:serbisu/features/common/onboarding/views/onboarding_view.dart';
import 'package:serbisu/features/common/splash/splash_view.dart';
import 'package:serbisu/features/homeowner/registration/onboarding/views/app_tutorial_view.dart';
import 'package:serbisu/features/homeowner/registration/onboarding/views/service_preferences_view.dart';
import 'package:serbisu/features/homeowner/dashboard/views/dashboard_view.dart';
import 'package:serbisu/features/skilled_worker/dashboard/views/dashboard_view.dart';
import 'package:serbisu/features/homeowner/search/views/worker_details_view.dart';
import 'package:serbisu/features/common/login/sign_in_screen.dart';
import 'package:serbisu/features/common/register/sign_up_screen.dart';
import 'package:serbisu/features/common/forgot_password/forgot_password_screen.dart';
import 'package:serbisu/features/common/role_selection/role_selection.dart';
import 'package:serbisu/features/homeowner/search/views/search_view.dart';
import 'package:serbisu/features/homeowner/search/views/service_details_view.dart';
import 'package:serbisu/features/homeowner/search/views/all_services_view.dart';
import 'package:serbisu/features/homeowner/search/views/all_workers_view.dart';
import 'package:serbisu/features/homeowner/profile/views/profile_view.dart';
import 'package:serbisu/features/homeowner/profile/views/edit_profile_view.dart';
import 'package:serbisu/features/homeowner/messages/views/messages_view.dart';
import 'package:serbisu/features/homeowner/notifications/views/notifications_view.dart';
import 'package:serbisu/features/homeowner/favorites/views/favorites_view.dart';
import 'package:serbisu/features/homeowner/support/views/contact_support_view.dart'
    as homeowner;
import 'package:serbisu/features/skilled_worker/profile/views/sw_profile_view.dart';
import 'package:serbisu/features/skilled_worker/messages/views/sw_messages_view.dart';
import 'package:serbisu/features/skilled_worker/dashboard/views/personal_information_view.dart';
import 'package:serbisu/features/skilled_worker/dashboard/views/business_information_view.dart';
import 'package:serbisu/features/skilled_worker/registration/controllers/registration_controller.dart';
import 'package:serbisu/features/skilled_worker/services/views/my_services_view.dart';
import 'package:serbisu/features/skilled_worker/services/views/working_hours_view.dart';
import 'package:serbisu/features/skilled_worker/services/views/service_area_view.dart';
import 'package:serbisu/features/skilled_worker/services/views/pricing_view.dart';
import 'package:serbisu/features/skilled_worker/services/views/gallery_view.dart';
import 'package:serbisu/features/skilled_worker/reviews/views/reviews_view.dart';
import 'package:serbisu/features/skilled_worker/dashboard/views/privacy_policy_view.dart';
import 'package:serbisu/features/skilled_worker/dashboard/views/terms_of_service_view.dart';
import 'package:serbisu/features/skilled_worker/support/views/support_view.dart'
    as sw_support;
import 'package:serbisu/features/common/chat/ai_chat/ai_chat_view.dart';
// NEW: Registration imports
import 'package:serbisu/features/skilled_worker/registration/views/phone_verification_view.dart';
import 'package:serbisu/features/skilled_worker/registration/views/otp_verification_view.dart';
import 'package:serbisu/features/skilled_worker/registration/views/personal_info_view.dart';
import 'package:serbisu/features/skilled_worker/registration/views/location_screen.dart';
import 'package:serbisu/features/skilled_worker/registration/views/face_scan_screen.dart';
import 'package:serbisu/features/skilled_worker/registration/views/id_type_selection_view.dart';
import 'package:serbisu/features/skilled_worker/registration/views/document_upload_screen.dart';
import 'package:serbisu/features/skilled_worker/registration/views/service_offer_view.dart';
import 'package:serbisu/features/skilled_worker/registration/views/skills_selection_screen.dart';
import 'package:serbisu/features/skilled_worker/registration/views/registration_success_screen.dart';
import 'package:serbisu/features/skilled_worker/registration/controllers/phone_verification_controller.dart';
import 'package:serbisu/features/skilled_worker/registration/controllers/otp_verification_controller.dart';
import 'package:serbisu/features/skilled_worker/registration/controllers/personal_info_controller.dart';
import 'package:serbisu/features/skilled_worker/registration/controllers/id_type_selection_controller.dart';
import 'package:serbisu/features/skilled_worker/registration/controllers/service_offer_controller.dart';
// Test screens
import 'package:serbisu/test/document_ai_test_screen.dart';
import 'app_routes.dart';

class AppPages {
  static const initial = AppRoutes.splashScreen;

  static final routes = [
    //General Pages
    GetPage(
      name: AppRoutes.splashScreen,
      page: () => const SplashScreen(),
    ),
    GetPage(
      name: AppRoutes.onBoarding,
      page: () => OnboardingScreen(),
    ),
    GetPage(
      name: AppRoutes.appTutorial,
      page: () => AppTutorialScreen(),
    ),
    GetPage(
      name: AppRoutes.signIn,
      page: () => const SignInScreen(),
    ),
    GetPage(
      name: AppRoutes.signUp,
      page: () => const SignUpScreen(),
    ),
    GetPage(
      name: AppRoutes.forgotPassword,
      page: () => const ForgotPasswordScreen(),
    ),
    GetPage(
      name: AppRoutes.roleSelection,
      page: () => const RoleSelectionScreen(),
    ),

    //Home Owner Pages
    GetPage(
      name: AppRoutes.homeOwnerDashboard,
      page: () => const HomeDashboard(),
    ),
    GetPage(
      name: AppRoutes.searchScreen,
      page: () =>
          const SearchScreen(allServices: [], allServicesMap: {}, workers: []),
    ),
    // Note: SearchResultsScreen requires parameters - use Get.to() with arguments
    // Note: SearchFilterScreen requires parameters - use Get.to() with arguments
    GetPage(
      name: AppRoutes.allServices,
      page: () => const AllServicesScreen(),
    ),
    GetPage(
      name: AppRoutes.allWorkers,
      page: () => const AllWorkersScreen(),
    ),
    GetPage(
      name: AppRoutes.workerDetails,
      page: () {
        final args = Get.arguments as Map<String, dynamic>?;
        return WorkerDetailsScreen(worker: args!);
      },
    ),
    GetPage(
      name: AppRoutes.serviceDetails,
      page: () {
        final args = Get.arguments as Map<String, dynamic>?;
        return ServiceDetailsScreen(
          serviceName: args?['serviceName'],
          iconPath: args?['iconPath'],
          isNetworkImage: args?['isNetworkImage'],
          serviceId: args?['serviceId'],
          description: args?['description'],
        );
      },
    ),
    GetPage(
      name: AppRoutes.profileScreen,
      page: () => const ProfileScreen(),
    ),
    GetPage(
      name: AppRoutes.editProfile,
      page: () => const EditProfileScreen(),
    ),
    GetPage(
      name: AppRoutes.messagesScreen,
      page: () => const MessagesScreen(),
    ),
    GetPage(
      name: AppRoutes.notificationsScreen,
      page: () => const NotificationsScreen(),
    ),
    GetPage(
      name: AppRoutes.favoritesScreen,
      page: () => const FavoritesScreen(),
    ),
    GetPage(
      name: AppRoutes.contactSupport,
      page: () => const homeowner.ContactSupportScreen(),
    ),
    GetPage(
      name: AppRoutes.chatScreen,
      page: () => const ChatScreen(),
    ),

    //Skilled Worker Pages
    GetPage(
      name: AppRoutes.skilledWorkerDashboard,
      page: () => const SkilledWorkerDashboard(),
    ),
    GetPage(
      name: AppRoutes.swProfile,
      page: () => const SWProfileScreen(),
    ),
    GetPage(
      name: AppRoutes.swMessages,
      page: () => const SWMessagesScreen(),
    ),
    GetPage(
      name: AppRoutes.personalInformation,
      page: () => const PersonalInformationScreen(),
    ),
    GetPage(
      name: AppRoutes.businessInformation,
      page: () => const BusinessInformationScreen(),
    ),
    GetPage(
      name: AppRoutes.myServices,
      page: () => const MyServicesScreen(),
    ),
    GetPage(
      name: AppRoutes.workingHours,
      page: () => const WorkingHoursScreen(),
    ),
    GetPage(
      name: AppRoutes.serviceArea,
      page: () => const ServiceAreaScreen(),
    ),
    GetPage(
      name: AppRoutes.pricingScreen,
      page: () => const PricingScreen(),
    ),
    GetPage(
      name: AppRoutes.galleryScreen,
      page: () => const GalleryScreen(),
    ),
    GetPage(
      name: AppRoutes.reviewsScreen,
      page: () => const ReviewsScreen(),
    ),
    // Note: PhoneVerificationScreen requires parameters - use Get.to() with arguments
    GetPage(
      name: AppRoutes.privacyPolicy,
      page: () => const PrivacyPolicyScreen(),
    ),
    GetPage(
      name: AppRoutes.termsOfService,
      page: () => const TermsOfServiceScreen(),
    ),
    GetPage(
      name: AppRoutes.supportSW,
      page: () => const sw_support.ContactSupportScreen(),
    ),
    GetPage(
      name: AppRoutes.servicePreferences,
      page: () => const ServicePreferencesScreen(),
    ),
    
    // NEW: Skilled Worker Registration Flow
    GetPage(
      name: AppRoutes.registrationPhoneVerification,
      page: () => const PhoneVerificationView(),
      binding: BindingsBuilder(() {
        Get.lazyPut(() => RegistrationController(), fenix: true);
        Get.lazyPut(() => PhoneVerificationController());
      }),
    ),
    GetPage(
      name: AppRoutes.registrationOtpVerification,
      page: () => const OtpVerificationView(),
      binding: BindingsBuilder(() {
        Get.lazyPut(() => RegistrationController(), fenix: true);
        Get.lazyPut(() => OtpVerificationController());
      }),
    ),
    GetPage(
      name: AppRoutes.registrationPersonalInfo,
      page: () => const PersonalInfoView(),
      binding: BindingsBuilder(() {
        Get.lazyPut(() => RegistrationController(), fenix: true);
        Get.lazyPut(() => PersonalInfoController());
      }),
    ),
    GetPage(
      name: AppRoutes.registrationLocation,
      page: () {
        // Get userData from RegistrationController when the page is accessed
        final registrationController = Get.find<RegistrationController>();
        return LocationScreen(userData: registrationController.userData());
      },
      binding: BindingsBuilder(() {
        // Ensure RegistrationController exists (with fenix to persist it)
        Get.lazyPut(() => RegistrationController(), fenix: true);
      }),
    ),
    GetPage(
      name: AppRoutes.registrationFaceScan,
      page: () {
        // Get userData from RegistrationController when the page is accessed
        final registrationController = Get.find<RegistrationController>();
        return FaceScanScreen(userData: registrationController.userData());
      },
      binding: BindingsBuilder(() {
        // Ensure RegistrationController exists (with fenix to persist it)
        Get.lazyPut(() => RegistrationController(), fenix: true);
      }),
    ),
    GetPage(
      name: AppRoutes.registrationIdTypeSelection,
      page: () => const IdTypeSelectionView(),
      binding: BindingsBuilder(() {
        Get.lazyPut(() => RegistrationController(), fenix: true);
        Get.lazyPut(() => IdTypeSelectionController());
      }),
    ),
    GetPage(
      name: AppRoutes.registrationDocumentUpload,
      page: () {
        // Get userData from RegistrationController when the page is accessed
        final registrationController = Get.find<RegistrationController>();
        return DocumentUploadScreen(userData: registrationController.userData());
      },
      binding: BindingsBuilder(() {
        // Ensure RegistrationController exists (with fenix to persist it)
        Get.lazyPut(() => RegistrationController(), fenix: true);
      }),
    ),
    GetPage(
      name: AppRoutes.registrationServiceSelection,
      page: () => const ServiceOfferView(),
      binding: BindingsBuilder(() {
        Get.lazyPut(() => RegistrationController(), fenix: true);
        Get.lazyPut(() => ServiceOfferController());
      }),
    ),
    GetPage(
      name: AppRoutes.registrationSkillsSelection,
      page: () {
        final registrationController = Get.find<RegistrationController>();
        return SkillsSelectionScreen(userData: registrationController.userData());
      },
      binding: BindingsBuilder(() {
        Get.lazyPut(() => RegistrationController(), fenix: true);
      }),
    ),
    GetPage(
      name: AppRoutes.registrationSuccess,
      page: () => const RegistrationSuccessScreen(),
    ),
    
    // Test/Debug routes
    GetPage(
      name: AppRoutes.documentAITest,
      page: () => const DocumentAITestScreen(),
    ),
  ];
}
