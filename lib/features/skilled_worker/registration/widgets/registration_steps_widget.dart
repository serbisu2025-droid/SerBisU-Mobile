import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:serbisu/core/constants/app_animations.dart';
import 'package:serbisu/core/widgets/lottie_loading.dart';
import 'package:serbisu/features/skilled_worker/registration/utils/registration_progress.dart';

/// A reusable widget for Skilled Worker registration steps
///
/// This widget provides a consistent layout for all registration steps,
/// including the progress bar, title, description, and content.
class RegistrationStepsWidget extends StatelessWidget {
  final SkilledWorkerRegistrationScreen currentScreen;
  final String title;
  final String description;
  final Widget content;
  final Function()? onContinue;
  final bool canContinue;
  final String continueText;
  final bool isLoading;

  const RegistrationStepsWidget({
    super.key,
    required this.currentScreen,
    required this.title,
    required this.description,
    required this.content,
    this.onContinue,
    this.canContinue = false,
    this.continueText = 'Continue',
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF003B73)),
          onPressed: () => Navigator.pop(context),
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
        child: Column(
          children: [
            // Progress bar
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 24.0,
                vertical: 16.0,
              ),
              child: RegistrationProgress.buildProgressIndicator(currentScreen),
            ),

            // Main content
            Expanded(
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title and description
                      Text(
                        title,
                        style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF1E1E1E),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        description,
                        style: GoogleFonts.poppins(
                          fontSize: 16,
                          color: const Color(0xFF666666),
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Content
                      content,

                      // Extra space at bottom
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: ElevatedButton(
          onPressed: canContinue && !isLoading ? onContinue : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: canContinue
                ? const Color(0xFF003B73)
                : Colors.grey[300],
            foregroundColor: canContinue ? Colors.white : Colors.grey[600],
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 0,
          ),
          child: isLoading
              ? SizedBox(
                  height: 20,
                  width: 20,
                  child: AppLottie.asset(
                    AppAnimations.loadingAnimation,
                    width: 20,
                    height: 20,
                    repeat: true,
                    color: Colors.white,
                  ),
                )
              : Text(
                  continueText,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
      ),
    );
  }
}
