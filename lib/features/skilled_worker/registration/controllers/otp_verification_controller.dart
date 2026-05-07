import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import './registration_controller.dart';

/// Controller for OTP verification (Step 2 of registration)
class OtpVerificationController extends GetxController {
  final otpController = TextEditingController();
  final resendSeconds = 0.obs;
  final isSending = false.obs;
  final isVerifying = false.obs;
  final otpSent = false.obs;
  
  Timer? _resendTimer;
  
  static const String apiBase =
      'https://us-central1-serbisu-d3fef.cloudfunctions.net/api';

  @override
  void onInit() {
    super.onInit();
    // Automatically send OTP when screen loads
    _requestOtp();
  }

  @override
  void onClose() {
    otpController.dispose();
    _resendTimer?.cancel();
    super.onClose();
  }

  /// Start the resend countdown timer
  void _startResendCountdown(int seconds) {
    _resendTimer?.cancel();
    resendSeconds.value = seconds;
    
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (resendSeconds.value <= 1) {
        timer.cancel();
        resendSeconds.value = 0;
      } else {
        resendSeconds.value--;
      }
    });
  }

  /// Format seconds as MM:SS
  String formatSeconds(int seconds) {
    final minutes = (seconds ~/ 60).toString().padLeft(2, '0');
    final secs = (seconds % 60).toString().padLeft(2, '0');
    return '$minutes:$secs';
  }

  /// Request OTP from server
  Future<void> _requestOtp() async {
    if (isSending.value) return;

    try {
      isSending.value = true;
      otpSent.value = false;

      final registrationController = Get.find<RegistrationController>();
      final phone = registrationController.phoneNumber.value;

      final uri = Uri.parse('$apiBase/otp/request');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'phone': phone, 'validityMinutes': 5}),
      );

      if (response.statusCode == 200) {
        otpSent.value = true;
        _startResendCountdown(60);
        
        Get.snackbar(
          'OTP Sent',
          'Verification code sent to $phone',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.green[700],
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );
      } else {
        otpSent.value = false;
        Get.snackbar(
          'Error',
          'Failed to send OTP. Please try again.',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.red[700],
          colorText: Colors.white,
        );
      }
    } catch (e) {
      otpSent.value = false;
      Get.snackbar(
        'Error',
        'Network error. Please check your connection.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red[700],
        colorText: Colors.white,
      );
    } finally {
      isSending.value = false;
    }
  }

  /// Resend OTP
  Future<void> resendOtp() async {
    await _requestOtp();
  }

  /// Verify OTP
  Future<void> verifyOtp() async {
    if (isVerifying.value) return;
    
    final code = otpController.text.trim();
    if (code.length != 6) {
      Get.snackbar(
        'Invalid Code',
        'Please enter a 6-digit verification code',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.orange[700],
        colorText: Colors.white,
      );
      return;
    }

    try {
      isVerifying.value = true;

      final registrationController = Get.find<RegistrationController>();
      final phone = registrationController.phoneNumber.value;

      final uri = Uri.parse('$apiBase/otp/verify');
      final response = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'phone': phone, 'code': code}),
      );

      if (response.statusCode == 200) {
        // Mark OTP as verified
        registrationController.setOtpVerified(true);
        
        Get.snackbar(
          'Success',
          'Phone number verified successfully!',
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.green[700],
          colorText: Colors.white,
          duration: const Duration(seconds: 2),
        );

        // Navigate to next screen (Personal Information)
        await Get.toNamed('/registration/personal-info');
      } else {
        String errorMessage = 'The verification code you entered is incorrect';
        try {
          final data = jsonDecode(response.body);
          if (data['error'] != null) {
            errorMessage = data['error'];
          }
        } catch (_) {}

        Get.snackbar(
          'Verification Failed',
          errorMessage,
          snackPosition: SnackPosition.BOTTOM,
          backgroundColor: Colors.red[700],
          colorText: Colors.white,
        );
      }
    } catch (e) {
      Get.snackbar(
        'Error',
        'Verification failed. Please try again.',
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red[700],
        colorText: Colors.white,
      );
    } finally {
      isVerifying.value = false;
    }
  }

  /// Check if can resend OTP
  bool canResendOtp() => !isSending.value && resendSeconds.value == 0;
}
