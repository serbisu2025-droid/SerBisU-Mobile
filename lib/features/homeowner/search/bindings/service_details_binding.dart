import 'package:get/get.dart';
import '../controllers/service_details_controller.dart';

/// Bindings for the service details screen.
/// Provides [ServiceDetailsController] when navigating to service details.
class ServiceDetailsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ServiceDetailsController>(
      () => ServiceDetailsController(),
      fenix: true,
    );
  }
}
