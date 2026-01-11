import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';

class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF1e40af), // #1e40af
                Color(0xFF3b82f6), // #3b82f6
              ],
            ),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.back(),
        ),
        title: Text(
          'Terms of Service',
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Last Updated: October 29, 2025',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[600],
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 24),
            _buildSectionTitle('Agreement to Terms'),
            _buildParagraph(
              'By accessing or using the SerBisU app, you agree to be bound by these Terms of Service and our Privacy Policy. If you disagree with any part of the terms, you may not access the service.',
            ),
            const SizedBox(height: 16),
            _buildSectionTitle('Description of Service'),
            _buildParagraph(
              'SerBisU provides a platform for connecting service providers with customers seeking home services. The app facilitates the discovery, scheduling, and payment for various home maintenance and improvement services.',
            ),
            const SizedBox(height: 16),
            _buildSectionTitle('User Accounts'),
            _buildParagraph(
              'To use certain features of the service, you must register for an account. You agree to provide accurate, current, and complete information during the registration process and to update such information to keep it accurate, current, and complete.',
            ),
            _buildParagraph(
              'You are responsible for safeguarding the password you use to access the service and for any activities or actions under your password. You agree not to disclose your password to any third party.',
            ),
            const SizedBox(height: 16),
            _buildSectionTitle('Service Provider Terms'),
            _buildParagraph(
              'As a service provider, you agree to:',
            ),
            _buildBulletPoint(
                'Provide accurate and complete information about your services'),
            _buildBulletPoint(
                'Fulfill scheduled services in a professional and timely manner'),
            _buildBulletPoint(
                'Maintain appropriate licensing and insurance as required by local regulations'),
            _buildBulletPoint('Communicate promptly with customers'),
            _buildBulletPoint('Set fair and transparent pricing'),
            _buildBulletPoint('Maintain a professional standard of conduct'),
            const SizedBox(height: 16),
            _buildSectionTitle('Customer Terms'),
            _buildParagraph(
              'As a customer, you agree to:',
            ),
            _buildBulletPoint(
                'Provide accurate information when scheduling services'),
            _buildBulletPoint(
                'Be present at the scheduled time or provide appropriate access'),
            _buildBulletPoint('Pay for services as agreed'),
            _buildBulletPoint(
                'Communicate respectfully with service providers'),
            _buildBulletPoint('Provide honest and fair reviews'),
            const SizedBox(height: 16),
            _buildSectionTitle('Payments and Fees'),
            _buildParagraph(
              'Service providers set their own rates for services. SerBisU charges a service fee for facilitating transactions on the platform. All payments are processed through our secure payment system.',
            ),
            _buildParagraph(
              'Refunds and cancellations are subject to the service provider\'s policies as stated in their profile.',
            ),
            const SizedBox(height: 16),
            _buildSectionTitle('Intellectual Property'),
            _buildParagraph(
              'The service and its original content, features, and functionality are and will remain the exclusive property of SerBisU and its licensors. The service is protected by copyright, trademark, and other laws.',
            ),
            const SizedBox(height: 16),
            _buildSectionTitle('Limitation of Liability'),
            _buildParagraph(
              'In no event shall SerBisU, nor its directors, employees, partners, agents, suppliers, or affiliates, be liable for any indirect, incidental, special, consequential, or punitive damages, including without limitation, loss of profits, data, use, goodwill, or other intangible losses, resulting from your access to or use of or inability to access or use the service.',
            ),
            const SizedBox(height: 16),
            _buildSectionTitle('Termination'),
            _buildParagraph(
              'We may terminate or suspend your account immediately, without prior notice or liability, for any reason whatsoever, including without limitation if you breach the Terms.',
            ),
            const SizedBox(height: 16),
            _buildSectionTitle('Changes to Terms'),
            _buildParagraph(
              'We reserve the right, at our sole discretion, to modify or replace these Terms at any time. If a revision is material, we will try to provide at least 30 days\' notice prior to any new terms taking effect.',
            ),
            const SizedBox(height: 16),
            _buildSectionTitle('Contact Us'),
            _buildParagraph(
              'If you have any questions about these Terms, please contact us at:',
            ),
            const SizedBox(height: 8),
            Text(
              'fixupofficialph@gmail.com',
              style: GoogleFonts.poppins(
                fontSize: 16,
                color: const Color(0xFF003B73),
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: GoogleFonts.poppins(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
      ),
    );
  }

  Widget _buildParagraph(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: GoogleFonts.poppins(
          fontSize: 16,
          color: Colors.black87,
          height: 1.5,
        ),
      ),
    );
  }

  Widget _buildBulletPoint(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '•',
            style: GoogleFonts.poppins(
              fontSize: 16,
              color: const Color(0xFF003B73),
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.poppins(
                fontSize: 16,
                color: Colors.black87,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
