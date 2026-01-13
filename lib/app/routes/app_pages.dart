import 'package:get/get.dart';
import 'package:serbisu/features/common/onboarding/views/onboarding_view.dart';
import 'package:serbisu/features/common/splash/splash_view.dart';
import 'package:serbisu/features/homeowner/registration/onboarding/views/app_tutorial_view.dart';
import 'package:serbisu/features/homeowner/registration/onboarding/views/service_preferences_view.dart';
import 'package:serbisu/screens/homeowners_dashboard/home_dashboard.dart';
import 'package:serbisu/screens/skilled_workers_dashboard/skilled_worker_dashboard.dart';
import 'package:serbisu/screens/homeowners_dashboard/worker_details_screen.dart';
import 'package:serbisu/features/common/login/sign_in_screen.dart';
import 'package:serbisu/features/common/register/sign_up_screen.dart';
import 'package:serbisu/features/common/forgot_password/forgot_password_screen.dart';
import 'package:serbisu/features/common/role_selection/role_selection.dart';
import 'package:serbisu/screens/homeowners_dashboard/search_screen.dart';
import 'package:serbisu/screens/homeowners_dashboard/service_details_screen.dart';
import 'package:serbisu/screens/homeowners_dashboard/all_services_screen.dart';
import 'package:serbisu/screens/homeowners_dashboard/all_workers.dart';
import 'package:serbisu/screens/homeowners_dashboard/profile_screen.dart';
import 'package:serbisu/screens/homeowners_dashboard/edit_profile_screen.dart';
import 'package:serbisu/screens/homeowners_dashboard/messages_screen.dart';
import 'package:serbisu/screens/homeowners_dashboard/notifications_screen.dart';
import 'package:serbisu/screens/homeowners_dashboard/favorites_screen.dart';
import 'package:serbisu/screens/homeowners_dashboard/contact_support_screen.dart'
    as homeowner;
import 'package:serbisu/screens/skilled_workers_dashboard/sw_profile_screen.dart';
import 'package:serbisu/screens/skilled_workers_dashboard/sw_messages_screen.dart';
import 'package:serbisu/screens/skilled_workers_dashboard/personal_information_screen.dart';
import 'package:serbisu/screens/skilled_workers_dashboard/business_information_screen.dart';
import 'package:serbisu/screens/skilled_workers_dashboard/my_services_screen.dart';
import 'package:serbisu/screens/skilled_workers_dashboard/working_hours_screen.dart';
import 'package:serbisu/screens/skilled_workers_dashboard/service_area_screen.dart';
import 'package:serbisu/screens/skilled_workers_dashboard/pricing_screen.dart';
import 'package:serbisu/screens/skilled_workers_dashboard/gallery_screen.dart';
import 'package:serbisu/screens/skilled_workers_dashboard/reviews_screen.dart';
import 'package:serbisu/screens/skilled_workers_dashboard/privacy_policy_screen.dart';
import 'package:serbisu/screens/skilled_workers_dashboard/terms_of_service_screen.dart';
import 'package:serbisu/screens/skilled_workers_dashboard/support.dart'
    as sw_support;
import 'package:serbisu/features/skilled_worker/registration/views/skilled_worker_selection.dart';
import 'package:serbisu/screens/chat/chat_screen.dart';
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
      name: AppRoutes.skilledWorkerSelection,
      page: () => const SkilledWorkerSelectionScreen(),
    ),
    GetPage(
      name: AppRoutes.servicePreferences,
      page: () => const ServicePreferencesScreen(),
    ),
  ];
}
