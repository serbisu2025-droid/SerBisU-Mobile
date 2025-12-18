import 'package:get_x/get.dart';
import 'package:homemaster/screens/homeowners_dashboard/home_dashboard.dart';
import 'package:homemaster/screens/onboarding/app_tutorial_screen.dart';
import 'package:homemaster/screens/onboarding/onboarding_screen.dart';
import 'package:homemaster/screens/service_provider_dashboard/service_provider_dashboard.dart';
import 'package:homemaster/screens/splash/splash_screen.dart';
import 'package:homemaster/screens/homeowners_dashboard/provider_details_screen.dart';
import 'package:homemaster/auth/sign_in_screen.dart';
import 'package:homemaster/auth/sign_up_screen.dart';
import 'package:homemaster/auth/forgot_password_screen.dart';
import 'package:homemaster/auth/role_selection.dart';
import 'package:homemaster/screens/homeowners_dashboard/search_screen.dart';
import 'package:homemaster/screens/homeowners_dashboard/service_details_screen.dart';
import 'package:homemaster/screens/homeowners_dashboard/all_services_screen.dart';
import 'package:homemaster/screens/homeowners_dashboard/all_providers.dart';
import 'package:homemaster/screens/homeowners_dashboard/profile_screen.dart';
import 'package:homemaster/screens/homeowners_dashboard/edit_profile_screen.dart';
import 'package:homemaster/screens/homeowners_dashboard/messages_screen.dart';
import 'package:homemaster/screens/homeowners_dashboard/notifications_screen.dart';
import 'package:homemaster/screens/homeowners_dashboard/favorites_screen.dart';
import 'package:homemaster/screens/homeowners_dashboard/contact_support_screen.dart' as homeowner;
import 'package:homemaster/screens/service_provider_dashboard/sp_profile_screen.dart';
import 'package:homemaster/screens/service_provider_dashboard/sp_messages_screen.dart';
import 'package:homemaster/screens/service_provider_dashboard/personal_information_screen.dart';
import 'package:homemaster/screens/service_provider_dashboard/business_information_screen.dart';
import 'package:homemaster/screens/service_provider_dashboard/my_services_screen.dart';
import 'package:homemaster/screens/service_provider_dashboard/working_hours_screen.dart';
import 'package:homemaster/screens/service_provider_dashboard/service_area_screen.dart';
import 'package:homemaster/screens/service_provider_dashboard/pricing_screen.dart';
import 'package:homemaster/screens/service_provider_dashboard/gallery_screen.dart';
import 'package:homemaster/screens/service_provider_dashboard/reviews_screen.dart';
import 'package:homemaster/screens/service_provider_dashboard/privacy_policy_screen.dart';
import 'package:homemaster/screens/service_provider_dashboard/terms_of_service_screen.dart';
import 'package:homemaster/screens/service_provider_dashboard/support.dart' as sp_support;
import 'package:homemaster/auth/service_provider/service_provider_selection.dart';
import 'package:homemaster/screens/onboarding/service_preferences_screen.dart';
import 'package:homemaster/screens/chat/chat_screen.dart';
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
      page: () => const SearchScreen(allServices: [], allServicesMap: {}, providers: []),
    ),
    // Note: SearchResultsScreen requires parameters - use Get.to() with arguments
    // Note: SearchFilterScreen requires parameters - use Get.to() with arguments
    GetPage(
      name: AppRoutes.allServices,
      page: () => const AllServicesScreen(),
    ),
    GetPage(
      name: AppRoutes.allProviders,
      page: () => const AllProvidersScreen(),
    ),
    GetPage(
      name: AppRoutes.providerDetails,
      page: () {
        final args = Get.arguments as Map<String, dynamic>?;
        return ProviderDetailsScreen(provider: args);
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

    //Service Provider Pages
    GetPage(
      name: AppRoutes.serviceProviderDashboard,
      page: () => const ServiceProviderDashboard(),
    ),
    GetPage(
      name: AppRoutes.spProfile,
      page: () => const SPProfileScreen(),
    ),
    GetPage(
      name: AppRoutes.spMessages,
      page: () => const SPMessagesScreen(),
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
      name: AppRoutes.supportSP,
      page: () => const sp_support.ContactSupportScreen(),
    ),
    GetPage(
      name: AppRoutes.serviceProviderSelection,
      page: () => const ServiceProviderSelectionScreen(),
    ),
    GetPage(
      name: AppRoutes.servicePreferences,
      page: () => const ServicePreferencesScreen(),
    ),
  ];
}
