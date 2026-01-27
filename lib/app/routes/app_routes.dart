abstract class AppRoutes {
  //General Pages
  static const splashScreen = '/';
  static const onBoarding = '/onboarding';
  static const appTutorial = '/app_tutorial';
  static const signIn = '/sign_in';
  static const signUp = '/sign_up';
  static const forgotPassword = '/forgot_password';
  static const roleSelection = '/role_selection';

  //Home Owner Pages
  static const homeOwnerDashboard = '/home_owner_dashboard';
  static const searchScreen = '/search';
  static const searchResults = '/search_results';
  static const searchFilter = '/search_filter';
  static const serviceDetails = '/service_details';
  static const workerDetails = '/worker_details';
  static const allServices = '/all_services';
  static const allWorkers = '/all_workers';
  static const bookingAddress = '/booking_address';
  static const bookingDateTime = '/booking_date_time';
  static const bookingSummary = '/booking_summary';
  static const bookingConfirmation = '/booking_confirmation';
  static const bookingHistory = '/booking_history';
  static const scheduleScreen = '/schedule';
  static const scanVerification = '/scan_verification';
  static const verificationDetails = '/verification_details';
  static const profileScreen = '/profile';
  static const editProfile = '/edit_profile';
  static const messagesScreen = '/messages';
  static const chatScreen = '/chat';
  static const notificationsScreen = '/notifications';
  static const favoritesScreen = '/favorites';
  static const contactSupport = '/contact_support';

  //Skilled Worker Pages
  static const skilledWorkerDashboard = '/skilled_worker_dashboard';
  static const swProfile = '/sw_profile';
  static const swBookingHistory = '/sw_booking_history';
  static const swMessages = '/sw_messages';
  static const personalInformation = '/personal_information';
  static const businessInformation = '/business_information';
  static const myServices = '/my_services';
  static const workingHours = '/working_hours';
  static const serviceArea = '/service_area';
  static const pricingScreen = '/pricing';
  static const galleryScreen = '/gallery';
  static const reviewsScreen = '/reviews';
  static const qrCodeScreen = '/qr_code';
  static const phoneVerificationSW = '/phone_verification_sw';
  static const performanceStats = '/performance_stats';
  static const privacyPolicy = '/privacy_policy';
  static const termsOfService = '/terms_of_service';
  static const supportSW = '/support_sw';

  //Auth - Skilled Worker Flow (NEW ORDER)
  static const registrationStart = '/registration/start';
  static const registrationPhoneVerification = '/registration/phone';
  static const registrationOtpVerification = '/registration/otp';
  static const registrationPersonalInfo = '/registration/personal-info';
  static const registrationLocation = '/registration/location';
  static const registrationFaceScan = '/registration/face-scan';
  static const registrationIdTypeSelection = '/registration/id-type';
  static const registrationDocumentUpload = '/registration/document-upload';
  static const registrationServiceSelection = '/registration/services';
  static const registrationSkillsSelection = '/registration/skills';
  static const registrationWorkingHours = '/registration/working-hours';
  static const registrationPriceRate = '/registration/pricing';
  static const registrationSummary = '/registration/summary';
  static const registrationSuccess = '/registration/success';
  
  // Test/Debug routes
  static const documentAITest = '/test/document-ai';
  
  // Legacy/backward compatibility routes (deprecated)
  static const skilledWorkerSelection = '/skilled_worker_selection';
  static const serviceOfferSelection = '/service_offer_selection';
  static const serviceWorkingHours = '/service_working_hours';
  static const priceRate = '/price_rate';
  static const locationScreen = '/location';
  static const skillsSelection = '/skills_selection';
  static const skilledWorkerBio = '/skilled_worker_bio';
  static const documentUpload = '/document_upload';
  static const documentPreview = '/document_preview';
  static const documentScanner = '/document_scanner';
  static const faceScan = '/face_scan';
  static const otpVerification = '/otp_verification';
  static const phoneVerification = '/phone_verification';
  static const businessInfo = '/business_info';

  //Auth - Homeowner Flow
  static const homeownerLocation = '/homeowner_location';
  static const homeownerRegistration = '/homeowner_registration';
  static const homeownerRegistrationSuccess = '/homeowner_registration_success';
  static const servicePreferences = '/service_preferences';
}
