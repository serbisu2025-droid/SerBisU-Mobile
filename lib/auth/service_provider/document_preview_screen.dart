import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get_x/get.dart';
import 'dart:io';

class DocumentPreviewScreen extends StatelessWidget {
  final String? licenseFrontPath;
  final String? licenseBackPath;
  final String? certificationFrontPath;
  final String? certificationBackPath;

  const DocumentPreviewScreen({
    super.key,
    this.licenseFrontPath,
    this.licenseBackPath,
    this.certificationFrontPath,
    this.certificationBackPath,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Get.back(),
        ),
        title: Text(
          'Document Preview',
          style: GoogleFonts.poppins(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (licenseFrontPath != null || licenseBackPath != null) ...[
              Text(
                'License',
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF003B73),
                ),
              ),
              const SizedBox(height: 12),
              if (licenseFrontPath != null)
                _buildDocumentCard(
                  imagePath: licenseFrontPath!,
                  title: 'License Front Side',
                ),
              if (licenseBackPath != null) ...[
                const SizedBox(height: 12),
                _buildDocumentCard(
                  imagePath: licenseBackPath!,
                  title: 'License Back Side',
                ),
              ],
              const SizedBox(height: 24),
            ],
            if (certificationFrontPath != null ||
                certificationBackPath != null) ...[
              Text(
                'Certification',
                style: GoogleFonts.poppins(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF003B73),
                ),
              ),
              const SizedBox(height: 12),
              if (certificationFrontPath != null)
                _buildDocumentCard(
                  imagePath: certificationFrontPath!,
                  title: 'Certification Front Side',
                ),
              if (certificationBackPath != null) ...[
                const SizedBox(height: 12),
                _buildDocumentCard(
                  imagePath: certificationBackPath!,
                  title: 'Certification Back Side',
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDocumentCard({
    required String imagePath,
    required String title,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            child: Image.file(
              File(imagePath),
              width: double.infinity,
              height: 250,
              fit: BoxFit.cover,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                FutureBuilder<bool>(
                  future: _validateDocument(imagePath),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Text('Validating...',
                          style: TextStyle(color: Colors.grey));
                    }
                    final isValid = snapshot.data ?? false;
                    return Text(
                      isValid ? 'Valid ID' : 'Invalid ID',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: isValid ? Colors.green : Colors.red,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<bool> _validateDocument(String imagePath) async {
    // Implement your validation logic here
    return true; // Placeholder return, actual implementation needed
  }
}
