import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:serbisu/core/constants/app_animations.dart';
import 'package:serbisu/core/widgets/lottie_loading.dart';
import '../controllers/otp_verification_controller.dart';
import '../controllers/registration_controller.dart';
import '../utils/registration_progress.dart';

class OtpVerificationView extends GetView<OtpVerificationController> {
  const OtpVerificationView({super.key});

  @override
  Widget build(BuildContext context) {
    // Get phone number from registration controller
    final registrationController = Get.find<RegistrationController>();
    final phone = registrationController.phoneNumber.value;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Get.back(),
        ),
        title: Text(
          'Skilled Worker Setup',
          style: GoogleFonts.poppins(
            color: const Color(0xFF003B73),
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(context).viewInsets.bottom + 20,
            ),
            child: Column(
              children: [
                RegistrationProgress.buildProgressIndicator(
                  SkilledWorkerRegistrationScreen.otp,
                ),
                const SizedBox(height: 8),
                Obx(
                  () => Text(
                    controller.otpSent.value
                        ? 'We just sent an SMS'
                        : 'Enter verification code',
                    style: GoogleFonts.poppins(
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  phone,
                  style: GoogleFonts.poppins(color: Colors.grey[600]),
                ),
                Obx(() {
                  if (controller.isSending.value) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: AppLottie.asset(
                              AppAnimations.loadingAnimation,
                              width: 16,
                              height: 16,
                              repeat: true,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Sending OTP...',
                            style: GoogleFonts.poppins(
                              color: Colors.grey[600],
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                }),
                const SizedBox(height: 24),
                _buildOtpBoxes(context),
                const SizedBox(height: 24),
                // Use ValueListenableBuilder to react to text changes
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller.otpController,
                  builder: (context, value, child) {
                    final isComplete = value.text.length == 6;
                    return Obx(
                      () => SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: isComplete && !controller.isVerifying.value
                              ? controller.verifyOtp
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF003B73),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            disabledBackgroundColor: Colors.grey[300],
                          ),
                          child: controller.isVerifying.value
                              ? SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: AppLottie.asset(
                                    AppAnimations.loadingAnimation,
                                    width: 24,
                                    height: 24,
                                    repeat: true,
                                  ),
                                )
                              : Text(
                                  'Verify',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                Obx(
                  () => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "Didn't receive code? ",
                        style: GoogleFonts.poppins(
                          color: const Color(0xFF666666),
                        ),
                      ),
                      TextButton(
                        onPressed: controller.canResendOtp()
                            ? controller.resendOtp
                            : null,
                        style: TextButton.styleFrom(
                          foregroundColor: controller.canResendOtp()
                              ? const Color(0xFF003B73)
                              : Colors.grey,
                        ),
                        child: Text(
                          controller.isSending.value
                              ? 'Sending...'
                              : controller.resendSeconds.value > 0
                              ? 'Resend in ${controller.formatSeconds(controller.resendSeconds.value)}'
                              : 'Resend',
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Obx(() {
                  if (controller.otpSent.value &&
                      controller.resendSeconds.value == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        'You can request a new code now',
                        style: GoogleFonts.poppins(
                          color: Colors.green[600],
                          fontSize: 12,
                        ),
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                }),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOtpBoxes(BuildContext context) {
    // Create a focus node for the text field
    final focusNode = FocusNode();

    return GestureDetector(
      onTap: () {
        // Focus the actual TextField
        focusNode.requestFocus();
      },
      child: Stack(
        children: [
          // Visible: The 6 OTP boxes
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller.otpController,
            builder: (context, value, child) {
              final otpText = value.text;
              return Row(
                children: List.generate(6, (i) {
                  final text = i < otpText.length ? otpText[i] : '';
                  final hasText = text.isNotEmpty;
                  return Expanded(
                    child: Container(
                      height: 56,
                      margin: EdgeInsets.only(right: i == 5 ? 0 : 8),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: hasText
                              ? const Color(0xFF003B73)
                              : Colors.grey[300]!,
                          width: hasText ? 2 : 1,
                        ),
                        color: Colors.white,
                        boxShadow: hasText
                            ? [
                                BoxShadow(
                                  color: const Color(
                                    0xFF003B73,
                                  ).withValues(alpha: 0.2),
                                  blurRadius: 4,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Text(
                        text,
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: hasText
                              ? const Color(0xFF003B73)
                              : Colors.black,
                        ),
                      ),
                    ),
                  );
                }),
              );
            },
          ),
          // Invisible: The actual TextField (positioned on top to capture input)
          Positioned.fill(
            child: Opacity(
              opacity: 0.01, // Almost invisible but still interactive
              child: TextField(
                controller: controller.otpController,
                focusNode: focusNode,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                autofocus: true,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                ),
                style: const TextStyle(color: Colors.transparent),
                cursorColor: Colors.transparent,
                showCursor: false,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
