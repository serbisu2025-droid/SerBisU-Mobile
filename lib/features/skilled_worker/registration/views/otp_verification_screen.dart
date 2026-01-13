import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import '../utils/registration_progress.dart';
import 'registration_summary_screen.dart';

class SkilledWorkerOtpScreen extends StatefulWidget {
  final Map<String, dynamic> userData;
  const SkilledWorkerOtpScreen({super.key, required this.userData});

  @override
  State<SkilledWorkerOtpScreen> createState() => _SkilledWorkerOtpScreenState();
}

class _SkilledWorkerOtpScreenState extends State<SkilledWorkerOtpScreen> {
  final TextEditingController _otpController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  Timer? _resendTimer;
  int _resendSeconds = 0;
  bool _sending = false;
  bool _otpSent = false;
  bool _isInitialLoad = true;
  static const String _apiBase =
      'https://us-central1-homemaster-7e7bc.cloudfunctions.net/api';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Only send OTP on initial load, not when returning to screen
      if (_isInitialLoad) {
        _requestOtp();
        _isInitialLoad = false;
      }
      FocusScope.of(context).requestFocus(_focusNode);
    });
  }

  @override
  void dispose() {
    _otpController.dispose();
    _focusNode.dispose();
    _resendTimer?.cancel();
    super.dispose();
  }

  void _startResendCountdown(int seconds) {
    _resendTimer?.cancel();
    setState(() {
      _resendSeconds = seconds;
    });
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_resendSeconds <= 1) {
        t.cancel();
        setState(() {
          _resendSeconds = 0;
        });
      } else {
        setState(() {
          _resendSeconds -= 1;
        });
      }
    });
  }

  String _formatSeconds(int s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final ss = (s % 60).toString().padLeft(2, '0');
    return '$m:$ss';
  }

  Future<void> _requestOtp() async {
    // Prevent multiple simultaneous requests
    if (_sending) return;

    try {
      setState(() {
        _sending = true;
        _otpSent = false;
      });

      final phone =
          (widget.userData['personalInfo']?['phoneNumber'] ?? '').toString();
      final uri = Uri.parse('$_apiBase/otp/request');
      final resp = await http.post(uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'phone': phone, 'validityMinutes': 5}));

      if (resp.statusCode == 200) {
        setState(() {
          _otpSent = true;
        });
        _startResendCountdown(60);
        Fluttertoast.showToast(
          msg: 'OTP sent to $phone',
          backgroundColor: Colors.green,
          textColor: Colors.white,
        );
      } else {
        setState(() {
          _otpSent = false;
        });
        Fluttertoast.showToast(
            msg: 'Failed to send OTP. Please try again.',
            backgroundColor: Colors.red,
            textColor: Colors.white);
      }
    } catch (e) {
      setState(() {
        _otpSent = false;
      });
      Fluttertoast.showToast(
          msg: 'Network error. Please check your connection.',
          backgroundColor: Colors.red,
          textColor: Colors.white);
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
        });
      }
    }
  }

  Future<void> _verify() async {
    try {
      final phone =
          (widget.userData['personalInfo']?['phoneNumber'] ?? '').toString();
      final code = _otpController.text.trim();
      final uri = Uri.parse('$_apiBase/otp/verify');
      final resp = await http.post(uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'phone': phone, 'code': code}));
      if (resp.statusCode == 200) {
        Fluttertoast.showToast(msg: 'Phone verified');
        Navigator.pushReplacement(
          // ignore: use_build_context_synchronously
          context,
          MaterialPageRoute(
            builder: (context) => RegistrationSummaryScreen(
              userData: {...widget.userData, 'otpVerified': true},
              documentId: widget.userData['personalInfo']?['licenseNumber'] ??
                  'DOC_${DateTime.now().millisecondsSinceEpoch}',
            ),
          ),
        );
      } else {
        Fluttertoast.showToast(
            msg: 'Wrong code',
            backgroundColor: Colors.red,
            textColor: Colors.white);
      }
    } catch (_) {
      Fluttertoast.showToast(
          msg: 'Verification failed',
          backgroundColor: Colors.red,
          textColor: Colors.white);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone =
        (widget.userData['personalInfo']?['phoneNumber'] ?? '').toString();
    final boxes = List<Widget>.generate(6, (i) {
      final text = i < _otpController.text.length ? _otpController.text[i] : '';
      final hasText = text.isNotEmpty;
      return Expanded(
        child: Container(
          height: 56,
          margin: EdgeInsets.only(right: i == 5 ? 0 : 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: hasText ? const Color(0xFF003B73) : Colors.grey[300]!,
              width: hasText ? 2 : 1,
            ),
            color: Colors.white,
            boxShadow: hasText
                ? [
                    BoxShadow(
                      color: const Color(0xFF003B73).withValues(alpha: 0.2),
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
              color: hasText ? const Color(0xFF003B73) : Colors.black,
            ),
          ),
        ),
      );
    });

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Skilled Worker Setup',
            style: GoogleFonts.poppins(
                color: const Color(0xFF003B73), fontWeight: FontWeight.w600)),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: SingleChildScrollView(
            padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom + 20),
            child: Column(
              children: [
                RegistrationProgress.buildProgressIndicator(
                  SkilledWorkerRegistrationScreen.otp,
                  isFreelancer: widget.userData['serviceInfo']?['workerType'] ==
                      'Freelancer',
                ),
                const SizedBox(height: 8),
                Text(
                    _otpSent
                        ? 'We just sent an SMS'
                        : 'Enter verification code',
                    style: GoogleFonts.poppins(
                        fontSize: 20, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(phone,
                    style: GoogleFonts.poppins(color: Colors.grey[600])),
                if (_sending) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.grey[600]!),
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
                ],
                const SizedBox(height: 24),
                GestureDetector(
                  onTap: () {
                    FocusScope.of(context).requestFocus(_focusNode);
                    Future.delayed(const Duration(milliseconds: 10), () {
                      SystemChannels.textInput.invokeMethod('TextInput.show');
                    });
                  },
                  child: Row(children: boxes),
                ),
                Opacity(
                  opacity: 0,
                  child: TextField(
                    focusNode: _focusNode,
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6)
                    ],
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _otpController.text.length == 6 ? _verify : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF003B73),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    child: Text('Verify',
                        style:
                            GoogleFonts.poppins(fontWeight: FontWeight.w600)),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text("Didn't receive code? ",
                        style: GoogleFonts.poppins(
                            color: const Color(0xFF666666))),
                    TextButton(
                      onPressed:
                          (_sending || _resendSeconds > 0) ? null : _requestOtp,
                      style: TextButton.styleFrom(
                        foregroundColor: (_sending || _resendSeconds > 0)
                            ? Colors.grey
                            : const Color(0xFF003B73),
                      ),
                      child: Text(
                        _sending
                            ? 'Sending...'
                            : _resendSeconds > 0
                                ? 'Resend in ${_formatSeconds(_resendSeconds)}'
                                : 'Resend',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    )
                  ],
                ),
                if (_otpSent && _resendSeconds == 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    'You can request a new code now',
                    style: GoogleFonts.poppins(
                      color: Colors.green[600],
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
