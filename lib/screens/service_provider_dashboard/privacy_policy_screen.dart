import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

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
          'Privacy Policy',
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
            _buildSectionTitle('Overview'),
            _buildParagraph(
              'This Privacy Policy explains how we collect, use, and share your personal information when you use our App. By using the App, you agree to the collection and use of information in accordance with this policy.',
            ),
            const SizedBox(height: 16),
            _buildSectionTitle('Information We Collect'),
            _buildParagraph(
              'We collect information that you provide directly to us, such as when you create an account, update your profile, use interactive features, make a booking, or contact us.',
            ),
            _buildBulletPoint(
                'Personal Information: Name, email address, phone number, profile photo'),
            _buildBulletPoint(
                'Business Information: Business name, description, address'),
            _buildBulletPoint(
                'Service Details: Service types, descriptions, pricing'),
            _buildBulletPoint(
                'Location Data: Service areas, current location (with your permission)'),
            _buildBulletPoint(
                'Payment Information: Payment methods, transaction history'),
            const SizedBox(height: 16),
            _buildSectionTitle('How We Use Your Information'),
            _buildParagraph(
              'We use the information we collect to provide, maintain, and improve our services, including:',
            ),
            _buildBulletPoint(
                'Facilitating bookings between service providers and clients'),
            _buildBulletPoint('Processing payments'),
            _buildBulletPoint(
                'Communicating with you about services, updates, and promotions'),
            _buildBulletPoint(
                'Monitoring and analyzing usage and trends to improve your experience'),
            _buildBulletPoint('Personalizing content and recommendations'),
            const SizedBox(height: 16),
            _buildSectionTitle('Information Sharing'),
            _buildParagraph(
              'We may share your information with:',
            ),
            _buildBulletPoint('Other users as needed to facilitate bookings'),
            _buildBulletPoint(
                'Service providers who perform services on our behalf'),
            _buildBulletPoint('Third-party payment processors'),
            _buildBulletPoint('As required by law or to protect our rights'),
            const SizedBox(height: 16),
            _buildSectionTitle('Data Security'),
            _buildParagraph(
              'We take reasonable measures to help protect your personal information from loss, theft, misuse, and unauthorized access.',
            ),
            const SizedBox(height: 16),
            _buildSectionTitle('Your Rights'),
            _buildParagraph(
              'You can access, update, or delete your account information at any time through the App settings. You may also contact us to request access to, correction of, or deletion of personal information that you have provided to us.',
            ),
            const SizedBox(height: 16),
            _buildSectionTitle('Changes to This Policy'),
            _buildParagraph(
              'We may update this Privacy Policy from time to time. We will notify you of any changes by posting the new Privacy Policy on this page and updating the "Last Updated" date.',
            ),
            const SizedBox(height: 16),
            _buildSectionTitle('Contact Us'),
            _buildParagraph(
              'If you have any questions about this Privacy Policy, please contact us at:',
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
