import 'package:get/get.dart';
import '../controllers/registration_controller.dart';

/// Bindings for the registration flow
/// This ensures the RegistrationController is available throughout the registration process
class RegistrationBinding extends Bindings {
  @override
  void dependencies() {
    // Use lazyPut to create the controller only when it's first accessed
    // permanent: true ensures it persists across the entire registration flow
    Get.lazyPut<RegistrationController>(
      () => RegistrationController(),
      fenix: true, // Recreate if it was deleted
    );
  }
}
