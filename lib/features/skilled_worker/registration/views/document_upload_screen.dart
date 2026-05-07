import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:serbisu/core/services/document_ai_service.dart';
import 'package:serbisu/core/widgets/lottie_loading.dart';
import 'document_scanner_screen.dart';
import '../utils/registration_progress.dart';
import '../controllers/registration_controller.dart';

class DocumentUploadScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const DocumentUploadScreen({super.key, required this.userData});

  @override
  State<DocumentUploadScreen> createState() => _DocumentUploadScreenState();
}

class _DocumentUploadScreenState extends State<DocumentUploadScreen> {
  String? _licenseFrontPath;
  String? _licenseBackPath;
  String? _brgyClearancePath;
  String? _resumePath;
  String? _tesdaCertPath;
  final List<String> _proofOfWorkPaths = [];
  bool _isProcessing = false;
  final DocumentAIService _documentAIService = DocumentAIService();
  Map<String, String> extractedInfo = {};
  bool _isFreelancer = false;

  @override
  void initState() {
    super.initState();
    // Every skilled worker is now a Freelancer
    _isFreelancer = true;
  }

  // DEPRECATED: Replaced by Document AI - kept for reference only
  // This method is no longer used. Document AI handles all extraction automatically.
  /*
  Future<void> _processAndStoreDocumentData(
      String text, String documentType) async {
    extractedInfo = {};

    try {
      // Debug logging
      debugPrint('=== OCR Processing Started ===');
      debugPrint('Document Type: $documentType');
      debugPrint('Raw Text Length: ${text.length}');
      debugPrint(
          'Raw Text Preview: ${text.substring(0, text.length > 100 ? 100 : text.length)}...');

      // Store the full raw OCR text for admin verification purposes
      extractedInfo['rawOcrText'] = text;

      // Basic text cleanup
      text = text.replaceAll('\n', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

      // Universal patterns that work for all ID types

      // 1. ID Number patterns (works for all ID types)
      final idNumberPatterns = [
        // Driver's License format: K12-23-001864 (from your image)
        RegExp(r'([A-Z]\d{2}[-\s]?\d{2}[-\s]?\d{6})', caseSensitive: true),
        // National ID format: 5691-3084-7068-0358 (from your image)
        RegExp(r'(\d{4}[\s\-]?\d{4}[\s\-]?\d{4}[\s\-]?\d{4})',
            caseSensitive: true),
        // UMID format: CRN-021-1118-2235-4 (from your image)
        RegExp(r'(CRN[-\s]?\d{3}[-\s]?\d{4}[-\s]?\d{4}[-\s]?\d)',
            caseSensitive: true),
        // Alternative formats
        RegExp(r'([A-Z]{2,3}\d{6,8})', caseSensitive: true),
        RegExp(r'(\d{8,12})', caseSensitive: true),
      ];

      // 2. Name patterns (works for all ID types)
      final namePatterns = [
        // Driver's License format: BESAS, CAMERON CAPUNDAG (from your image)
        RegExp(r'([A-Z]+,\s*[A-Z\s]+(?:JR\.?|SR\.?|I{1,3}|IV)?)',
            caseSensitive: true),
        // National ID format: ARBEN FLOREZA BESAS (from your image)
        RegExp(r'([A-Z][a-z]+(?:\s+[A-Z][a-z]+)+)', caseSensitive: true),
        // UMID format: BESAS RUEL CALABIO (from your image)
        RegExp(r'([A-Z]+\s+[A-Z]+\s+[A-Z]+)', caseSensitive: true),
        // Simple format: FIRSTNAME LASTNAME
        RegExp(r'([A-Z][a-z]+\s+[A-Z][a-z]+)', caseSensitive: true),
      ];

      // 3. Date of Birth patterns (works for all ID types)
      final dobPatterns = [
        // Driver's License format: 2004/08/17 (from your image)
        RegExp(r'(\d{4}[/\-\.]\d{1,2}[/\-\.]\d{1,2})'),
        // National ID format: APRIL 13, 1978 (from your image)
        RegExp(r'([A-Z]+\s+\d{1,2},\s+\d{4})', caseSensitive: true),
        // UMID format: 1963/06/27 (from your image)
        RegExp(r'(\d{4}[/\-\.]\d{1,2}[/\-\.]\d{1,2})'),
        // Alternative formats
        RegExp(r'(\d{1,2}[/\-\.]\d{1,2}[/\-\.]\d{4})'),
      ];

      // 4. Address patterns (works for all ID types)
      final addressPatterns = [
        // Driver's License format: - MOLATUHAN BAJO, LOPEZ JAENA, MISAMIS OCCIDENTAL, 7208 (from your image)
        RegExp(
            r'([-\s]*[A-Z0-9\s,.#\-\/]+(?:PUROK|BRGY|BARANGAY|STREET|ST|AVENUE|AVE|ROAD|RD|CITY|PROVINCE|MUNICIPALITY)[A-Z0-9\s,.#\-\/]+)',
            caseSensitive: true),
        // National ID format: PUROK 7, MOLATUHAN BAJO, LOPEZ JAENA, MISAMIS OCCIDENTAL (from your image)
        RegExp(
            r'((?:PUROK|PRUK|PRK)[\s\d\-A-Z]+,[\s\w\-,]+(?:CITY|PROVINCE|MUNICIPALITY))',
            caseSensitive: true),
        // UMID format: POBLACION MUTIA ZAMBOANGA DEL NORTE PHL 7107 (from your image)
        RegExp(
            r'([A-Z0-9\s,.#\-\/]+(?:CITY|PROVINCE|MUNICIPALITY)[A-Z0-9\s,.#\-\/]+)',
            caseSensitive: true),
        // Standard address format with keywords
        RegExp(
            r'(?:ADD(?:RESS)?|RES(?:IDENCE)?|TIRAHAN)[:\s.]*([A-Z0-9\s,.#\-\/]+(?:PUROK|BRGY|BARANGAY|STREET|ST|AVENUE|AVE|ROAD|RD|CITY|PROVINCE|MUNICIPALITY)[A-Z0-9\s,.#\-\/]+)',
            caseSensitive: false),
      ];

      // Extract ID Number using multiple patterns
      for (final pattern in idNumberPatterns) {
        final match = pattern.firstMatch(text);
        if (match != null) {
          extractedInfo['licenseNumber'] = match.group(1)?.trim() ?? '';
          debugPrint('Found ID Number: ${extractedInfo['licenseNumber']}');
          break;
        }
      }

      // Extract Name using multiple patterns
      for (final pattern in namePatterns) {
        final match = pattern.firstMatch(text);
        if (match != null) {
          extractedInfo['fullName'] = match.group(1)?.trim() ?? '';
          debugPrint('Found Name: ${extractedInfo['fullName']}');
          break;
        }
      }

      // Extract Date of Birth using multiple patterns
      for (final pattern in dobPatterns) {
        final match = pattern.firstMatch(text);
        if (match != null) {
          extractedInfo['dateOfBirth'] = match.group(1)?.trim() ?? '';
          debugPrint('Found DOB: ${extractedInfo['dateOfBirth']}');
          break;
        }
      }

      // Extract Address using multiple patterns
      for (final pattern in addressPatterns) {
        final match = pattern.firstMatch(text);
        if (match != null) {
          extractedInfo['address'] = match.group(1)?.trim() ?? '';
          debugPrint('Found Address: ${extractedInfo['address']}');
          break;
        }
      }

      // Additional extraction for specific ID types (optional fields)
      if (documentType == 'Driver\'s License') {
        // Try to find expiry date - format: 2027/08/17 (from your image)
        final expiryPattern = RegExp(
            r'(?:EXPIRY|EXP|VALID|UNTIL|EXPIRATION)[:\s.]*(\d{4}[/\-\.]\d{1,2}[/\-\.]\d{1,2})',
            caseSensitive: false);
        final expiryMatch = expiryPattern.firstMatch(text);
        if (expiryMatch != null) {
          extractedInfo['expiryDate'] = expiryMatch.group(1)?.trim() ?? '';
        }

        // Try to find blood type - format: O+ (from your image)
        final bloodTypePattern = RegExp(
            r'(?:BLOOD|BLOOD TYPE)[:\s.]*([A-Z][+-])',
            caseSensitive: false);
        final bloodTypeMatch = bloodTypePattern.firstMatch(text);
        if (bloodTypeMatch != null) {
          extractedInfo['bloodType'] = bloodTypeMatch.group(1)?.trim() ?? '';
        }

        // Try to find DL codes - format: A,A1,B,B1,B2 (from your image)
        final dlCodesPattern = RegExp(
            r'(?:DL CODES|DRIVER CODES)[:\s.]*([A-Z0-9,]+)',
            caseSensitive: false);
        final dlCodesMatch = dlCodesPattern.firstMatch(text);
        if (dlCodesMatch != null) {
          extractedInfo['dlCodes'] = dlCodesMatch.group(1)?.trim() ?? '';
        }
      } else if (documentType == 'National ID') {
        // Try to find place of birth - format: APRIL 13, 1978 (from your image)
        final placeOfBirthPattern = RegExp(
            r'(?:PLACE OF BIRTH|BIRTHPLACE|LUGAR NG KAPANGANAKAN)[:\s.]*([A-Z0-9\s,.#\-\/]+(?:CITY|PROVINCE|MUNICIPALITY)[A-Z0-9\s,.#\-\/]+)',
            caseSensitive: false);
        final placeOfBirthMatch = placeOfBirthPattern.firstMatch(text);
        if (placeOfBirthMatch != null) {
          extractedInfo['placeOfBirth'] =
              placeOfBirthMatch.group(1)?.trim() ?? '';
        }

        // Try to find nationality - format: PHL (from your image)
        final nationalityPattern = RegExp(
            r'(?:NATIONALITY|NACIONALIDAD)[:\s.]*([A-Z]{3})',
            caseSensitive: false);
        final nationalityMatch = nationalityPattern.firstMatch(text);
        if (nationalityMatch != null) {
          extractedInfo['nationality'] =
              nationalityMatch.group(1)?.trim() ?? '';
        }
      } else if (documentType == 'UMID') {
        // Try to find issuing agency - format: SSS, GSIS, PAGIBIG, PHILHEALTH
        final agencyPattern = RegExp(
            r'(?:SSS|GSIS|PAGIBIG|PHILHEALTH)[:\s.]*([A-Z0-9\s,.#\-\/]+)',
            caseSensitive: true);
        final agencyMatch = agencyPattern.firstMatch(text);
        if (agencyMatch != null) {
          extractedInfo['issuingAgency'] = agencyMatch.group(1)?.trim() ?? '';
        }

        // Try to find sex/gender - format: MALE (from your image)
        final sexPattern =
            RegExp(r'(?:SEX|GENDER)[:\s.]*([A-Z]+)', caseSensitive: false);
        final sexMatch = sexPattern.firstMatch(text);
        if (sexMatch != null) {
          extractedInfo['sex'] = sexMatch.group(1)?.trim() ?? '';
        }
      }

      // Store extracted ID information in verificationData
      if (widget.userData['verificationData'] == null) {
        widget.userData['verificationData'] = {};
      }

      // Store all extracted information in verificationData
      widget.userData['verificationData']['rawOcrText'] =
          extractedInfo['rawOcrText'];
      widget.userData['verificationData']['detectedIdType'] = documentType;

      // Store the four main fields consistently for all ID types
      if (extractedInfo['fullName']?.isNotEmpty ?? false) {
        widget.userData['verificationData']['extractedName'] =
            extractedInfo['fullName'];
      }
      if (extractedInfo['dateOfBirth']?.isNotEmpty ?? false) {
        widget.userData['verificationData']['extractedDOB'] =
            extractedInfo['dateOfBirth'];
      }
      if (extractedInfo['address']?.isNotEmpty ?? false) {
        widget.userData['verificationData']['extractedAddress'] =
            extractedInfo['address'];
      }
      if (extractedInfo['licenseNumber']?.isNotEmpty ?? false) {
        widget.userData['verificationData']['extractedLicenseNumber'] =
            extractedInfo['licenseNumber'];
      }

      // Store additional type-specific information
      if (documentType == 'Driver\'s License') {
        if (extractedInfo['expiryDate']?.isNotEmpty ?? false) {
          widget.userData['verificationData']['extractedExpiryDate'] =
              extractedInfo['expiryDate'];
        }
        if (extractedInfo['bloodType']?.isNotEmpty ?? false) {
          widget.userData['verificationData']['extractedBloodType'] =
              extractedInfo['bloodType'];
        }
        if (extractedInfo['dlCodes']?.isNotEmpty ?? false) {
          widget.userData['verificationData']['extractedDlCodes'] =
              extractedInfo['dlCodes'];
        }
      } else if (documentType == 'National ID') {
        if (extractedInfo['placeOfBirth']?.isNotEmpty ?? false) {
          widget.userData['verificationData']['extractedPlaceOfBirth'] =
              extractedInfo['placeOfBirth'];
        }
        if (extractedInfo['nationality']?.isNotEmpty ?? false) {
          widget.userData['verificationData']['extractedNationality'] =
              extractedInfo['nationality'];
        }
      } else if (documentType == 'UMID') {
        if (extractedInfo['issuingAgency']?.isNotEmpty ?? false) {
          widget.userData['verificationData']['extractedIssuingAgency'] =
              extractedInfo['issuingAgency'];
        }
        if (extractedInfo['sex']?.isNotEmpty ?? false) {
          widget.userData['verificationData']['extractedSex'] =
              extractedInfo['sex'];
        }
      }

      // Log final extraction results
      debugPrint('=== OCR Extraction Results ===');
      debugPrint('Name: ${extractedInfo['fullName'] ?? 'Not found'}');
      debugPrint('ID Number: ${extractedInfo['licenseNumber'] ?? 'Not found'}');
      debugPrint(
          'Date of Birth: ${extractedInfo['dateOfBirth'] ?? 'Not found'}');
      debugPrint('Address: ${extractedInfo['address'] ?? 'Not found'}');
      debugPrint('=== End OCR Results ===');

      // No Firestore operations here - will be handled by a later screen
    } catch (e) {
      debugPrint('Error processing document data: $e');
      // Silently handle error
    }
  }
  */

  // DEPRECATED: Replaced by Document AI validation - kept for reference only
  // This method is no longer used. Document AI handles all validation automatically.
  /*
  bool _verifyIdTextCharacteristics(String text,
      {bool isBackSide = false, String? idType}) {
    // Back side of IDs often have less text or different patterns
    // Check for common ID text patterns
    final hasDatePattern = RegExp(r'\d{1,4}[/\-\.]\d{1,2}[/\-\.]\d{1,4}')
        .hasMatch(text); // Date formats
    final hasIdNumberPattern = RegExp(r'[A-Z0-9]{6,}')
        .hasMatch(text); // ID numbers are usually 6+ alphanumeric
    final hasNamePattern =
        RegExp(r'[A-Z][a-z]+ [A-Z][a-z]+').hasMatch(text); // Name patterns

    // Check for common ID keywords based on the detected ID type
    List<String> idKeywords = [];

    if (idType == 'Driver\'s License') {
      idKeywords = [
        'license',
        'driver',
        'driving',
        'motor',
        'vehicle',
        'restrictions',
        'conditions',
        'blood',
        'type',
        'donor',
        'expiry',
        'issued',
        'valid',
        'authority',
        'agency',
        'republic',
        'philippine',
        'lto',
        'land transportation'
      ];
    } else if (idType == 'National ID') {
      idKeywords = [
        'national',
        'identification',
        'philid',
        'philippine',
        'republic',
        'government',
        'psa',
        'philippine statistics',
        'civil registry',
        'birth',
        'citizenship',
        'issued',
        'valid',
        'authority',
        'agency'
      ];
    } else if (idType == 'UMID') {
      idKeywords = [
        'umid',
        'unified',
        'multi',
        'identification',
        'sss',
        'gsis',
        'pagibig',
        'philhealth',
        'social security',
        'government service',
        'home development',
        'health insurance',
        'issued',
        'valid',
        'authority',
        'agency',
        'republic',
        'philippine'
      ];
    } else {
      // Fallback keywords for general ID verification
      idKeywords = [
        'license',
        'identification',
        'id',
        'card',
        'driver',
        'passport',
        'gov',
        'birth',
        'name',
        'address',
        'signature',
        'issued',
        'valid',
        'restrictions',
        'conditions',
        'blood',
        'type',
        'donor',
        'expiry',
        'authority',
        'agency',
        'republic',
        'philippine'
      ];
    }

    bool hasKeywords = false;
    for (final keyword in idKeywords) {
      if (text.toLowerCase().contains(keyword)) {
        hasKeywords = true;
        break;
      }
    }

    // Much more permissive: only 1 out of 4 criteria for front side, 0 for back side
    int criteriaMatched = 0;
    if (hasDatePattern) criteriaMatched++;
    if (hasIdNumberPattern) criteriaMatched++;
    if (hasNamePattern) criteriaMatched++;
    if (hasKeywords) criteriaMatched++;

    debugPrint('Text verification: $criteriaMatched/4 criteria matched');
    debugPrint(
        'Date pattern: $hasDatePattern, ID number: $hasIdNumberPattern, Name: $hasNamePattern, Keywords: $hasKeywords');

    return isBackSide ? criteriaMatched >= 0 : criteriaMatched >= 1;
  }
  */

  // Note: _processDocumentWithType and _getDetectedIdType are still used
  Future<Map<String, dynamic>> _processDocumentWithType(
    XFile imageFile, {
    bool isBackSide = false,
  }) async {
    final result = await _processDocument(imageFile, isBackSide: isBackSide);
    final isValid = result['isValid'] ?? false;
    final idType =
        result['idType'] ??
        _getDetectedIdType(imageFile.path) ??
        'Government ID';

    return {'isValid': isValid, 'idType': idType};
  }

  String? _getDetectedIdType(String imagePath) {
    // Return the detected ID type from verification data if available
    return widget.userData['verificationData']?['detectedIdType'];
  }

  Future<Map<String, dynamic>> _processDocument(
    XFile imageFile, {
    bool isBackSide = false,
  }) async {
    try {
      // For back side, skip validation (already validated front side)
      if (isBackSide) {
        debugPrint('Back side - skipping validation');
        return {'isValid': true, 'idType': 'Government ID'};
      }

      // Use Document AI for front side validation
      debugPrint('Processing document with Document AI...');
      final imageFileObj = File(imageFile.path);
      final result = await _documentAIService.processPhilippineID(imageFileObj);

      // Run comprehensive validation: do not proceed unless all 5 fields are extracted
      final validation = _documentAIService.validateID(
        result,
        minConfidence: 0.65,
        requiredFields: DocumentAIService.skilledWorkerRequiredFields,
      );

      if (validation.isValid) {
        // Extract and store document data
        // Use safe converter to handle all entity formats consistently
        final entities = DocumentAIService.safeConvertEntities(
          result['entities'],
        );
        final documentType =
            result['documentType']?.toString() ?? 'Government ID';
        final rawText = _documentAIService.getRawText(result) ?? '';

        // Store extracted information
        extractedInfo = {
          'rawOcrText': rawText,
          'fullName': entities['fullName']?.toString() ?? '',
          'firstName': entities['firstName']?.toString() ?? '',
          'middleName': entities['middleName']?.toString() ?? '',
          'lastName': entities['lastName']?.toString() ?? '',
          'dateOfBirth': entities['dateOfBirth']?.toString() ?? '',
          'gender': entities['gender']?.toString() ?? '',
          'address': entities['address']?.toString() ?? '',
          'idNumber': entities['idNumber']?.toString() ?? '',
          'licenseNumber': entities['licenseNumber']?.toString() ?? '',
          'bloodType': entities['bloodType']?.toString() ?? '',
          'placeOfBirth': entities['placeOfBirth']?.toString() ?? '',
          'nationality': entities['nationality']?.toString() ?? '',
          'expiryDate': entities['expiryDate']?.toString() ?? '',
          'issueDate': entities['issueDate']?.toString() ?? '',
        };

        // Store in verificationData
        if (widget.userData['verificationData'] == null) {
          widget.userData['verificationData'] = {};
        }
        widget.userData['verificationData']['rawOcrText'] = rawText;
        widget.userData['verificationData']['detectedIdType'] = documentType;
        widget.userData['verificationData']['extractedFields'] = extractedInfo;

        debugPrint('✅ Document AI validation passed');
        debugPrint('   Document Type: $documentType');
        debugPrint(
          '   Confidence: ${validation.details['confidencePercentage']}',
        );
        debugPrint('   Extracted Fields: ${entities.keys.length}');

        return {'isValid': true, 'idType': documentType};
      } else {
        // Validation failed
        debugPrint('❌ Document validation failed:');
        for (final error in validation.errors) {
          debugPrint('   - $error');
        }

        return {
          'isValid': false,
          'idType': 'Validation Failed',
          'errors': validation.errors,
        };
      }
    } catch (e) {
      debugPrint('Error processing document with Document AI: $e');
      return {
        'isValid': false,
        'idType': 'Processing Error',
        'error': e.toString(),
      };
    }
  }

  Future<void> _uploadDocument(bool isLicense) async {
    if (kIsWeb) {
      _uploadWebDocument(isLicense);
    } else {
      _uploadMobileDocument(isLicense);
    }
  }

  Future<void> _uploadWebDocument(bool isLicense) async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
      );

      if (result != null) {
        setState(() {
          if (isLicense) {
            _licenseFrontPath = result.files.single.name;
          }
        });
      }
    } catch (e) {
      // Handle error silently
    }
  }

  Future<void> _uploadMobileDocument(bool isLicense) async {
    setState(() => _isProcessing = true);

    try {
      // Get the selected ID type from RegistrationController
      String documentType = 'Government ID'; // Default fallback
      try {
        final registrationController = Get.find<RegistrationController>();
        final selectedIdType = registrationController.selectedIdType.value;
        if (selectedIdType.isNotEmpty) {
          documentType = selectedIdType;
          debugPrint(
            '📋 Using selected ID type from controller: $documentType',
          );
        } else {
          // Fallback to old logic if no ID type selected
          documentType = isLicense ? 'Driver\'s License' : 'National ID';
          debugPrint('⚠️ No ID type selected, using fallback: $documentType');
        }
      } catch (e) {
        debugPrint('⚠️ Could not get RegistrationController: $e');
        // Fallback to old logic
        documentType = isLicense ? 'Driver\'s License' : 'National ID';
      }

      final result = await Navigator.push<(XFile, XFile?)?>(
        context,
        MaterialPageRoute(
          builder: (context) => DocumentScannerScreen(
            documentType: documentType,
            requiresBackScan: true,
            onDocumentScanned: (front, back) => (front, back),
          ),
        ),
      );

      if (result != null) {
        final (frontFile, backFile) = result;

        // Validation and comparison already done in scanner
        // Just store the file paths and extract data for storage
        if (mounted) {
          // Update state with new images
          setState(() {
            if (isLicense) {
              _licenseFrontPath = frontFile.path;
              _licenseBackPath = backFile?.path;
            }
          });

          // Extract and store data from front image (for storage in verificationData)
          // This is just for storing the extracted fields, validation already passed
          try {
            final imageFile = File(frontFile.path);
            final aiResult = await _documentAIService.processPhilippineID(
              imageFile,
            );

            // Store extracted data in verificationData
            // Use safe converter to handle all entity formats consistently
            final entities = DocumentAIService.safeConvertEntities(
              aiResult['entities'],
            );
            final documentType =
                aiResult['documentType']?.toString() ?? 'Government ID';
            final rawText = _documentAIService.getRawText(aiResult) ?? '';

            // Store in verificationData
            if (widget.userData['verificationData'] == null) {
              widget.userData['verificationData'] = {};
            }
            widget.userData['verificationData']['rawOcrText'] = rawText;
            widget.userData['verificationData']['detectedIdType'] =
                documentType;
            widget.userData['verificationData']['extractedFields'] = {
              'fullName': entities['fullName']?.toString() ?? '',
              'firstName': entities['firstName']?.toString() ?? '',
              'middleName': entities['middleName']?.toString() ?? '',
              'lastName': entities['lastName']?.toString() ?? '',
              'dateOfBirth': entities['dateOfBirth']?.toString() ?? '',
              'gender': entities['gender']?.toString() ?? '',
              'address': entities['address']?.toString() ?? '',
              'idNumber': entities['idNumber']?.toString() ?? '',
              'licenseNumber': entities['licenseNumber']?.toString() ?? '',
            };

            debugPrint('✅ Document validated and data extracted');
            debugPrint('   Document Type: $documentType');
            debugPrint('   Extracted Fields: ${entities.keys.length}');
          } catch (e) {
            debugPrint('⚠️ Error extracting data for storage: $e');
            // Don't block user - validation already passed in scanner
          }

          if (backFile != null) {
            debugPrint('Back side image captured: ${backFile.path}');
          }
        }
      }
    } catch (e) {
      // Handle error silently
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _uploadAdditionalDocument(String documentType) async {
    setState(() => _isProcessing = true);

    try {
      // Determine if this document type should only allow PDFs
      final bool pdfOnly =
          documentType == 'BusinessPermit' ||
          documentType == 'SECTRegistration';
      final bool allowsPdf =
          pdfOnly || documentType == 'Resume' || documentType == 'TesdaCert';
      final String acceptedFileTypes = pdfOnly
          ? 'PDF files only'
          : allowsPdf
              ? 'Images (JPG, PNG) or PDF files'
              : 'Images (JPG, PNG)';

      // Show bottom sheet to choose between camera and file upload
      final choice = await showModalBottomSheet<String>(
        context: context,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        builder: (BuildContext context) {
          return Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Upload $documentType',
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF003B73),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  acceptedFileTypes,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    if (!pdfOnly)
                      InkWell(
                        onTap: () => Navigator.pop(context, 'camera'),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF003B73,
                                ).withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.camera_alt,
                                color: Color(0xFF003B73),
                                size: 32,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Camera',
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    InkWell(
                      onTap: () => Navigator.pop(context, 'file'),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFF003B73,
                              ).withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              pdfOnly
                                  ? Icons.picture_as_pdf
                                  : Icons.file_present,
                              color: const Color(0xFF003B73),
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            pdfOnly ? 'PDF File' : 'File',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'Cancel',
                    style: GoogleFonts.poppins(
                      color: Colors.grey[700],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );

      if (choice == null) return;

      if (choice == 'camera') {
        // Use camera (only for non-PDF documents)
        final ImagePicker picker = ImagePicker();
        final XFile? image = await picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 1000,
          maxHeight: 1000,
          imageQuality: 90,
        );

        if (image != null && mounted) {
          setState(() {
            if (documentType == 'BrgyClearance') {
              _brgyClearancePath = image.path;
            } else if (documentType == 'Resume') {
              _resumePath = image.path;
            } else if (documentType == 'TesdaCert') {
              _tesdaCertPath = image.path;
            } else if (documentType == 'ProofOfWork') {
              _proofOfWorkPaths.add(image.path);
            }
          });

          // If this is a proof of work, also save to gallery
          if (documentType == 'ProofOfWork') {
            _saveProofOfWorkToGallery(image.path);
          }
        }
      } else if (choice == 'file') {
        // Use file picker with appropriate extensions
        final FilePickerResult? result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: pdfOnly ? ['pdf'] : ['jpg', 'jpeg', 'png', 'pdf'],
        );

        if (result != null && result.files.single.path != null && mounted) {
          final String filePath = result.files.single.path!;
          final bool isPdf = filePath.toLowerCase().endsWith('.pdf');

          // Validate file type
          if (pdfOnly && !isPdf) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Please select a PDF file for $documentType'),
                backgroundColor: Colors.red,
              ),
            );
            return;
          }

          setState(() {
            if (documentType == 'BrgyClearance') {
              _brgyClearancePath = filePath;
            } else if (documentType == 'Resume') {
              _resumePath = filePath;
            } else if (documentType == 'TesdaCert') {
              _tesdaCertPath = filePath;
            } else if (documentType == 'ProofOfWork') {
              _proofOfWorkPaths.add(filePath);
            }
          });

          // If this is a proof of work and not a PDF, also save to gallery
          if (documentType == 'ProofOfWork' && !isPdf) {
            _saveProofOfWorkToGallery(filePath);
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error uploading document: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Future<void> _saveProofOfWorkToGallery(String imagePath) async {
    try {
      // Get current user
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        debugPrint('No user found, cannot save to gallery');
        return;
      }

      debugPrint('Starting to save proof of work to gallery: $imagePath');

      // Upload image to Firebase Storage
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final storageRef = FirebaseStorage.instance.ref().child(
        'skilled_workers/${user.uid}/gallery/proof_of_work_$timestamp.jpg',
      );

      await storageRef.putFile(File(imagePath));
      final imageUrl = await storageRef.getDownloadURL();

      debugPrint('Image uploaded to storage: $imageUrl');

      // Default caption for proof of work
      String caption = "Proof of Work";

      // Add to Firestore gallery collection
      await FirebaseFirestore.instance
          .collection('skilled_workers')
          .doc(user.uid)
          .collection('gallery')
          .add({
            'imageUrl': imageUrl,
            'caption': caption,
            'timestamp': FieldValue.serverTimestamp(),
            'isProofOfWork': true,
          });

      debugPrint('Added to gallery subcollection');

      // Add to main document's gallery array for easy access
      // Use set with merge:true instead of update() to handle non-existent documents
      // Note: Cannot use FieldValue.serverTimestamp() inside arrayUnion, use Timestamp instead
      await FirebaseFirestore.instance
          .collection('skilled_workers')
          .doc(user.uid)
          .set({
            'gallery': FieldValue.arrayUnion([
              {
                'imageUrl': imageUrl,
                'caption': caption,
                'timestamp': Timestamp.now(),
              },
            ]),
          }, SetOptions(merge: true));

      debugPrint('Proof of work saved to gallery successfully');
    } catch (e) {
      debugPrint('Error saving proof of work to gallery: $e');

      // Show error message to user
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to add proof of work to gallery',
              style: GoogleFonts.poppins(fontSize: 14, color: Colors.white),
            ),
            backgroundColor: Colors.red[700],
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Debug: Print service type
    debugPrint('Full userData: ${widget.userData}');
    final workerType = widget.userData['serviceInfo']?['workerType'];
    debugPrint('Worker Type: $workerType');
    debugPrint('Is Freelancer (class): $_isFreelancer');

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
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
        child: Stack(
          children: [
            Column(
              children: [
                // Progress bar
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24.0,
                    vertical: 16.0,
                  ),
                  child: RegistrationProgress.buildProgressIndicator(
                    SkilledWorkerRegistrationScreen.documentUpload,
                  ),
                ),

                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Document Verification',
                          style: GoogleFonts.poppins(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFF1E1E1E),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Obx(() {
                          final registrationController = Get.find<RegistrationController>();
                          final selectedIdType = registrationController.selectedIdType.value;
                          final displayIdType = selectedIdType.isNotEmpty ? selectedIdType : 'Government ID';
                          return Text(
                            'Please upload your $displayIdType',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              color: Colors.grey[600],
                            ),
                          );
                        }),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF003B73,
                            ).withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(
                                0xFF003B73,
                              ).withValues(alpha: 0.2),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: const Color(0xFF003B73),
                                size: 20,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Obx(() {
                                  final registrationController = Get.find<RegistrationController>();
                                  final selectedIdType = registrationController.selectedIdType.value;
                                  final displayIdType = selectedIdType.isNotEmpty ? selectedIdType : 'Government ID';
                                  return Text(
                                    'Accepted ID: $displayIdType',
                                    style: GoogleFonts.poppins(
                                      fontSize: 14,
                                      color: const Color(0xFF003B73),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  );
                                }),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 32),

                        if (_isFreelancer) ...[
                          // Government ID Section (Freelancer only)
                          Text(
                            'Valid Government ID',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF1A1A1A),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildUploadButton(
                            isUploaded:
                                _licenseFrontPath != null ||
                                _licenseBackPath != null,
                            frontPath: _licenseFrontPath,
                            backPath: _licenseBackPath,
                            onUpload: () => _uploadDocument(true),
                            onChange: () => _uploadDocument(true),
                            documentType: 'License',
                          ),
                          const SizedBox(height: 32),

                          // Barangay Clearance (required)
                          Text(
                            'Barangay Clearance (required)',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF1A1A1A),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildSimpleUploadButton(
                            isUploaded: _brgyClearancePath != null,
                            imagePath: _brgyClearancePath,
                            onUpload: () =>
                                _uploadAdditionalDocument('BrgyClearance'),
                            onChange: () =>
                                _uploadAdditionalDocument('BrgyClearance'),
                            documentType: 'Barangay Clearance',
                          ),
                          const SizedBox(height: 32),

                          // Resume/Biodata (required)
                          Text(
                            'Resume/Biodata (required)',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF1A1A1A),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildSimpleUploadButton(
                            isUploaded: _resumePath != null,
                            imagePath: _resumePath,
                            onUpload: () => _uploadAdditionalDocument('Resume'),
                            onChange: () => _uploadAdditionalDocument('Resume'),
                            documentType: 'Resume/Biodata',
                          ),
                          const SizedBox(height: 32),

                          // TESDA Certifications (optional)
                          Text(
                            'TESDA Certifications (optional)',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF1A1A1A),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildSimpleUploadButton(
                            isUploaded: _tesdaCertPath != null,
                            imagePath: _tesdaCertPath,
                            onUpload: () =>
                                _uploadAdditionalDocument('TesdaCert'),
                            onChange: () =>
                                _uploadAdditionalDocument('TesdaCert'),
                            documentType: 'TESDA Certification',
                          ),
                          const SizedBox(height: 32),

                          // Proof of Work (optional, multiple images)
                          Text(
                            'Proof of Work (optional)',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF1A1A1A),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildProofOfWorkSection(),
                          const SizedBox(height: 32),
                        ],

                        // Business-related sections removed as all workers are Freelancers

                        // Next Button
                        // Continuous check for Freelancer (all workers)
                        FutureBuilder<List<Map<String, dynamic>>>(
                          future: Future.wait([
                            if (_licenseFrontPath != null)
                              _processDocumentWithType(
                                XFile(_licenseFrontPath!),
                              ),
                          ]),
                          builder: (context, snapshot) {
                            final frontResult = snapshot.data?.firstOrNull;
                            final frontValid = frontResult?['isValid'] ?? false;
                            final hasRequiredDocs =
                                _licenseFrontPath != null &&
                                _brgyClearancePath != null &&
                                _resumePath != null;

                            final bool canContinue =
                                hasRequiredDocs && frontValid;

                            return ElevatedButton(
                              onPressed: canContinue
                                  ? () => _uploadDocumentsAndProceed()
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF003B73),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 0,
                                minimumSize: const Size(double.infinity, 56),
                              ),
                              child: Text(
                                'Continue',
                                style: GoogleFonts.poppins(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (_isProcessing)
              Container(
                color: Colors.black.withValues(alpha: 0.6),
                child: Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 40),
                    padding: const EdgeInsets.symmetric(
                      vertical: 32,
                      horizontal: 24,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.2),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: LottieLoading(
                      size: 140,
                      message: 'Uploading documents...',
                      submessage: 'Please wait while we secure your files',
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Upload all documents to Firebase Storage and proceed
  Future<void> _uploadDocumentsAndProceed() async {
    setState(() => _isProcessing = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('No authenticated user found');
      }

      // Upload ID Front
      String? idFrontUrl;
      if (_licenseFrontPath != null) {
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final storageRef = FirebaseStorage.instance.ref().child(
          'skilled_workers/${user.uid}/documents/id_front_$timestamp.jpg',
        );
        await storageRef.putFile(File(_licenseFrontPath!));
        idFrontUrl = await storageRef.getDownloadURL();
        debugPrint('ID Front uploaded: $idFrontUrl');
      }

      // Upload ID Back (optional)
      String? idBackUrl;
      if (_licenseBackPath != null) {
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final storageRef = FirebaseStorage.instance.ref().child(
          'skilled_workers/${user.uid}/documents/id_back_$timestamp.jpg',
        );
        await storageRef.putFile(File(_licenseBackPath!));
        idBackUrl = await storageRef.getDownloadURL();
        debugPrint('ID Back uploaded: $idBackUrl');
      }

      // Upload Barangay Clearance
      String? brgyClearanceUrl;
      if (_brgyClearancePath != null) {
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final storageRef = FirebaseStorage.instance.ref().child(
          'skilled_workers/${user.uid}/documents/brgy_clearance_$timestamp.jpg',
        );
        await storageRef.putFile(File(_brgyClearancePath!));
        brgyClearanceUrl = await storageRef.getDownloadURL();
        debugPrint('Brgy Clearance uploaded: $brgyClearanceUrl');
      }

      // Upload Resume
      String? resumeUrl;
      if (_resumePath != null) {
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final extension = _resumePath!.toLowerCase().endsWith('.pdf') ? 'pdf' : 'jpg';
        final storageRef = FirebaseStorage.instance.ref().child(
              'skilled_workers/${user.uid}/documents/resume_$timestamp.$extension',
            );
        await storageRef.putFile(File(_resumePath!));
        resumeUrl = await storageRef.getDownloadURL();
        debugPrint('Resume uploaded: $resumeUrl');
      }

      // Upload TESDA Certification
      String? tesdaCertUrl;
      if (_tesdaCertPath != null) {
        final timestamp = DateTime.now().millisecondsSinceEpoch;
        final extension = _tesdaCertPath!.toLowerCase().endsWith('.pdf') ? 'pdf' : 'jpg';
        final storageRef = FirebaseStorage.instance.ref().child(
              'skilled_workers/${user.uid}/documents/tesda_cert_$timestamp.$extension',
            );
        await storageRef.putFile(File(_tesdaCertPath!));
        tesdaCertUrl = await storageRef.getDownloadURL();
        debugPrint('TESDA Certification uploaded: $tesdaCertUrl');
      }

      // Upload Proof of Work images
      List<String> proofOfWorkUrls = [];
      if (_proofOfWorkPaths != [] && _proofOfWorkPaths.isNotEmpty) {
        for (int i = 0; i < _proofOfWorkPaths.length; i++) {
          final path = _proofOfWorkPaths[i];
          final timestamp = DateTime.now().millisecondsSinceEpoch;
          final storageRef = FirebaseStorage.instance.ref().child(
            'skilled_workers/${user.uid}/documents/proof_of_work_${timestamp}_$i.jpg',
          );
          await storageRef.putFile(File(path));
          final url = await storageRef.getDownloadURL();
          proofOfWorkUrls.add(url);
          debugPrint('Proof of Work $i uploaded: $url');
        }
      }

      // Save document URLs to RegistrationController
      final regController = Get.find<RegistrationController>();
      regController.setDocuments(
        idFront: idFrontUrl ?? '',
        idBack: idBackUrl ?? '',
        brgyClearance: brgyClearanceUrl ?? '',
        resume: resumeUrl ?? '',
        tesdaCert: tesdaCertUrl ?? '',
        proofOfWork: proofOfWorkUrls,
      );

      // DEBUG: Print what's being passed
      debugPrint('═══════════════════════════════════════');
      debugPrint('📄 DOCUMENT UPLOAD - URLs uploaded:');
      debugPrint('   ID Front URL: $idFrontUrl');
      debugPrint('   ID Back URL: $idBackUrl');
      debugPrint('   Brgy Clearance URL: $brgyClearanceUrl');
      debugPrint('   Resume URL: $resumeUrl');
      debugPrint('   TESDA Certification URL: $tesdaCertUrl');
      debugPrint('   Proof of Work URLs: $proofOfWorkUrls');
      debugPrint('   UserData: ${regController.userData}');
      debugPrint('═══════════════════════════════════════');

      // Navigate to Service Offers screen (Step 8)
      await Get.toNamed('/registration/services');
    } catch (e) {
      debugPrint('❌ Error uploading documents: $e');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to upload documents. Please try again.',
              style: GoogleFonts.poppins(color: Colors.white),
            ),
            backgroundColor: Colors.red[700],
            duration: const Duration(seconds: 4),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  Widget _buildUploadButton({
    required bool isUploaded,
    required String? frontPath,
    required String? backPath,
    required VoidCallback onUpload,
    required VoidCallback onChange,
    required String documentType,
  }) {
    if (frontPath == null && backPath == null) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: MaterialButton(
          onPressed: onUpload,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.upload_file_rounded,
                  color: const Color(0xFF003B73),
                  size: 28,
                ),
                const SizedBox(width: 12),
                Text(
                  'Upload Government ID',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFF003B73),
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        if (frontPath != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[200]!),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(11),
                  ),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.file(File(frontPath), fit: BoxFit.cover),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: FutureBuilder<Map<String, dynamic>>(
                          future: _processDocumentWithType(XFile(frontPath)),
                          builder: (context, snapshot) {
                            final result = snapshot.data;
                            final isValid = result?['isValid'] ?? false;

                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isValid ? Icons.check_circle : Icons.error,
                                  color: isValid ? Colors.green : Colors.red,
                                  size: 18,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    isValid
                                        ? 'Valid Government ID'
                                        : 'Not a valid government ID',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      color: isValid
                                          ? Colors.green
                                          : Colors.red,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (!isValid) ...[
                                  const SizedBox(width: 8),
                                  TextButton.icon(
                                    onPressed: onChange,
                                    icon: const Icon(Icons.refresh, size: 16),
                                    label: Text(
                                      'Retake',
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w500,
                                        fontSize: 12,
                                      ),
                                    ),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      minimumSize: Size.zero,
                                    ),
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Front Side',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
        if (backPath != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[200]!),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(11),
                  ),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.file(File(backPath), fit: BoxFit.cover),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: FutureBuilder<Map<String, dynamic>>(
                          future: _processDocumentWithType(
                            XFile(backPath),
                            isBackSide: true,
                          ),
                          builder: (context, snapshot) {
                            final result = snapshot.data;
                            final isValid = result?['isValid'] ?? false;
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isValid ? Icons.check_circle : Icons.error,
                                  color: isValid ? Colors.green : Colors.red,
                                  size: 18,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    isValid
                                        ? 'Valid ID Back'
                                        : 'Invalid ID Back',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      color: isValid
                                          ? Colors.green
                                          : Colors.red,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (!isValid) ...[
                                  const SizedBox(width: 8),
                                  TextButton.icon(
                                    onPressed: onChange,
                                    icon: const Icon(Icons.refresh, size: 16),
                                    label: Text(
                                      'Retake',
                                      style: GoogleFonts.poppins(
                                        fontWeight: FontWeight.w500,
                                        fontSize: 12,
                                      ),
                                    ),
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      minimumSize: Size.zero,
                                    ),
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Back Side',
                        style: GoogleFonts.poppins(
                          fontSize: 13,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildSimpleUploadButton({
    required bool isUploaded,
    required String? imagePath,
    required VoidCallback onUpload,
    required VoidCallback onChange,
    required String documentType,
  }) {
    if (imagePath == null) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: MaterialButton(
          onPressed: onUpload,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.upload_file_rounded,
                  color: const Color(0xFF003B73),
                  size: 28,
                ),
                const SizedBox(width: 12),
                Text(
                  'Upload $documentType',
                  style: GoogleFonts.poppins(
                    color: const Color(0xFF003B73),
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Check if file is PDF
    final bool isPdf = imagePath.toLowerCase().endsWith('.pdf');

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: isPdf
                  ? Container(
                      color: Colors.grey[100],
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.picture_as_pdf,
                              size: 64,
                              color: Colors.red[700],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'PDF Document',
                              style: GoogleFonts.poppins(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey[800],
                              ),
                            ),
                            Text(
                              imagePath.split('/').last,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    )
                  : Image.file(
                      File(imagePath),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        // Fallback for any image loading errors
                        return Container(
                          color: Colors.grey[100],
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.insert_drive_file,
                                  size: 64,
                                  color: Colors.blue[700],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Document',
                                  style: GoogleFonts.poppins(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.grey[800],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check_circle, color: Colors.green, size: 18),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '$documentType Uploaded',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: Colors.green,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: onChange,
                  icon: const Icon(Icons.refresh, size: 16),
                  label: Text(
                    'Change',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w500,
                      fontSize: 12,
                    ),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: Size.zero,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProofOfWorkSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_proofOfWorkPaths.isNotEmpty)
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
              childAspectRatio: 1,
            ),
            itemCount: _proofOfWorkPaths.length,
            itemBuilder: (context, index) {
              final path = _proofOfWorkPaths[index];
              return Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.file(
                      File(path),
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          _proofOfWorkPaths.removeAt(index);
                        });
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                        ),
                        padding: const EdgeInsets.all(4),
                        child: const Icon(
                          Icons.close,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _uploadAdditionalDocument('ProofOfWork'),
          icon: const Icon(Icons.add_photo_alternate),
          label: Text(
            _proofOfWorkPaths.isEmpty ? 'Add Photos' : 'Add More Photos',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w500),
          ),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            side: BorderSide(color: Colors.grey[300]!),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    super.dispose();
  }
}
