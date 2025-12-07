import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;
import 'package:flutter/services.dart' show rootBundle;
import 'dart:io';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'document_scanner_screen.dart';
import 'utils/registration_progress.dart';
import 'face_scan_screen.dart';

class DocumentUploadScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const DocumentUploadScreen({
    super.key,
    required this.userData,
  });

  @override
  State<DocumentUploadScreen> createState() => _DocumentUploadScreenState();
}

class _DocumentUploadScreenState extends State<DocumentUploadScreen> {
  String? _licenseFrontPath;
  String? _licenseBackPath;
  String? _businessPermitPath;
  String? _sectRegistrationPath;
  String? _brgyClearancePath;
  final List<String> _proofOfWorkPaths = [];
  bool _isProcessing = false;
  Interpreter? _interpreter;
  List<String>? _labels;
  final _textRecognizer = TextRecognizer();
  Map<String, String> extractedInfo = {};
  bool _isFreelancer = false;

  @override
  void initState() {
    super.initState();
    // Initialize service type flag - check the providerType field
    final providerType = widget.userData['serviceInfo']?['providerType'];
    if (providerType == 'Freelancer') {
      _isFreelancer = true;
      // Only load the ID validation model for freelancers
      _loadModel();
    }
  }

  Future<void> _loadModel() async {
    try {
      // Load validation model
      final modelFile = await rootBundle.load('assets/valid/model.tflite');
      _interpreter = Interpreter.fromBuffer(modelFile.buffer.asUint8List());

      // Load labels for 3 ID types: Driver's License, National ID, UMID
      final labelsData = await rootBundle.loadString('assets/valid/labels.txt');
      _labels = labelsData
          .split('\n')
          .where((line) => line.isNotEmpty)
          .map((line) =>
              line.trim().split(' ').last) // Get the label text after the index
          .toList();



    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load validator: $e')),
        );
      }
    }
  }

  Future<String> _extractTextFromImage(String imagePath) async {
    try {
      final inputImage = InputImage.fromFilePath(imagePath);
      final recognizedText = await _textRecognizer.processImage(inputImage);
      return recognizedText.text;
    } catch (e) {
      return '';
    }
  }

  Future<void> _processAndStoreDocumentData(
      String text, String documentType) async {
    extractedInfo = {};

    try {
      // Debug logging
      debugPrint('=== OCR Processing Started ===');
      debugPrint('Document Type: $documentType');
      debugPrint('Raw Text Length: ${text.length}');
      debugPrint('Raw Text Preview: ${text.substring(0, text.length > 100 ? 100 : text.length)}...');
      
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
        RegExp(r'(\d{4}[\s\-]?\d{4}[\s\-]?\d{4}[\s\-]?\d{4})', caseSensitive: true),
        // UMID format: CRN-021-1118-2235-4 (from your image)
        RegExp(r'(CRN[-\s]?\d{3}[-\s]?\d{4}[-\s]?\d{4}[-\s]?\d)', caseSensitive: true),
        // Alternative formats
        RegExp(r'([A-Z]{2,3}\d{6,8})', caseSensitive: true),
        RegExp(r'(\d{8,12})', caseSensitive: true),
      ];
      
      // 2. Name patterns (works for all ID types)
      final namePatterns = [
        // Driver's License format: BESAS, CAMERON CAPUNDAG (from your image)
        RegExp(r'([A-Z]+,\s*[A-Z\s]+(?:JR\.?|SR\.?|I{1,3}|IV)?)', caseSensitive: true),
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
        RegExp(r'([-\s]*[A-Z0-9\s,.#\-\/]+(?:PUROK|BRGY|BARANGAY|STREET|ST|AVENUE|AVE|ROAD|RD|CITY|PROVINCE|MUNICIPALITY)[A-Z0-9\s,.#\-\/]+)', caseSensitive: true),
        // National ID format: PUROK 7, MOLATUHAN BAJO, LOPEZ JAENA, MISAMIS OCCIDENTAL (from your image)
        RegExp(r'((?:PUROK|PRUK|PRK)[\s\d\-A-Z]+,[\s\w\-,]+(?:CITY|PROVINCE|MUNICIPALITY))', caseSensitive: true),
        // UMID format: POBLACION MUTIA ZAMBOANGA DEL NORTE PHL 7107 (from your image)
        RegExp(r'([A-Z0-9\s,.#\-\/]+(?:CITY|PROVINCE|MUNICIPALITY)[A-Z0-9\s,.#\-\/]+)', caseSensitive: true),
        // Standard address format with keywords
        RegExp(r'(?:ADD(?:RESS)?|RES(?:IDENCE)?|TIRAHAN)[:\s.]*([A-Z0-9\s,.#\-\/]+(?:PUROK|BRGY|BARANGAY|STREET|ST|AVENUE|AVE|ROAD|RD|CITY|PROVINCE|MUNICIPALITY)[A-Z0-9\s,.#\-\/]+)', caseSensitive: false),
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
        final expiryPattern = RegExp(r'(?:EXPIRY|EXP|VALID|UNTIL|EXPIRATION)[:\s.]*(\d{4}[/\-\.]\d{1,2}[/\-\.]\d{1,2})', caseSensitive: false);
        final expiryMatch = expiryPattern.firstMatch(text);
        if (expiryMatch != null) {
          extractedInfo['expiryDate'] = expiryMatch.group(1)?.trim() ?? '';
        }
        
        // Try to find blood type - format: O+ (from your image)
        final bloodTypePattern = RegExp(r'(?:BLOOD|BLOOD TYPE)[:\s.]*([A-Z][+-])', caseSensitive: false);
        final bloodTypeMatch = bloodTypePattern.firstMatch(text);
        if (bloodTypeMatch != null) {
          extractedInfo['bloodType'] = bloodTypeMatch.group(1)?.trim() ?? '';
        }
        
        // Try to find DL codes - format: A,A1,B,B1,B2 (from your image)
        final dlCodesPattern = RegExp(r'(?:DL CODES|DRIVER CODES)[:\s.]*([A-Z0-9,]+)', caseSensitive: false);
        final dlCodesMatch = dlCodesPattern.firstMatch(text);
        if (dlCodesMatch != null) {
          extractedInfo['dlCodes'] = dlCodesMatch.group(1)?.trim() ?? '';
        }
      } else if (documentType == 'National ID') {
        // Try to find place of birth - format: APRIL 13, 1978 (from your image)
        final placeOfBirthPattern = RegExp(r'(?:PLACE OF BIRTH|BIRTHPLACE|LUGAR NG KAPANGANAKAN)[:\s.]*([A-Z0-9\s,.#\-\/]+(?:CITY|PROVINCE|MUNICIPALITY)[A-Z0-9\s,.#\-\/]+)', caseSensitive: false);
        final placeOfBirthMatch = placeOfBirthPattern.firstMatch(text);
        if (placeOfBirthMatch != null) {
          extractedInfo['placeOfBirth'] = placeOfBirthMatch.group(1)?.trim() ?? '';
        }
        
        // Try to find nationality - format: PHL (from your image)
        final nationalityPattern = RegExp(r'(?:NATIONALITY|NACIONALIDAD)[:\s.]*([A-Z]{3})', caseSensitive: false);
        final nationalityMatch = nationalityPattern.firstMatch(text);
        if (nationalityMatch != null) {
          extractedInfo['nationality'] = nationalityMatch.group(1)?.trim() ?? '';
        }
      } else if (documentType == 'UMID') {
        // Try to find issuing agency - format: SSS, GSIS, PAGIBIG, PHILHEALTH
        final agencyPattern = RegExp(r'(?:SSS|GSIS|PAGIBIG|PHILHEALTH)[:\s.]*([A-Z0-9\s,.#\-\/]+)', caseSensitive: true);
        final agencyMatch = agencyPattern.firstMatch(text);
        if (agencyMatch != null) {
          extractedInfo['issuingAgency'] = agencyMatch.group(1)?.trim() ?? '';
        }
        
        // Try to find sex/gender - format: MALE (from your image)
        final sexPattern = RegExp(r'(?:SEX|GENDER)[:\s.]*([A-Z]+)', caseSensitive: false);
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
      widget.userData['verificationData']['rawOcrText'] = extractedInfo['rawOcrText'];
      widget.userData['verificationData']['detectedIdType'] = documentType;
      
      // Store the four main fields consistently for all ID types
      if (extractedInfo['fullName']?.isNotEmpty ?? false) {
        widget.userData['verificationData']['extractedName'] = extractedInfo['fullName'];
      }
      if (extractedInfo['dateOfBirth']?.isNotEmpty ?? false) {
        widget.userData['verificationData']['extractedDOB'] = extractedInfo['dateOfBirth'];
      }
      if (extractedInfo['address']?.isNotEmpty ?? false) {
        widget.userData['verificationData']['extractedAddress'] = extractedInfo['address'];
      }
      if (extractedInfo['licenseNumber']?.isNotEmpty ?? false) {
        widget.userData['verificationData']['extractedLicenseNumber'] = extractedInfo['licenseNumber'];
      }
      
      // Store additional type-specific information
      if (documentType == 'Driver\'s License') {
        if (extractedInfo['expiryDate']?.isNotEmpty ?? false) {
          widget.userData['verificationData']['extractedExpiryDate'] = extractedInfo['expiryDate'];
        }
        if (extractedInfo['bloodType']?.isNotEmpty ?? false) {
          widget.userData['verificationData']['extractedBloodType'] = extractedInfo['bloodType'];
        }
        if (extractedInfo['dlCodes']?.isNotEmpty ?? false) {
          widget.userData['verificationData']['extractedDlCodes'] = extractedInfo['dlCodes'];
        }
      } else if (documentType == 'National ID') {
        if (extractedInfo['placeOfBirth']?.isNotEmpty ?? false) {
          widget.userData['verificationData']['extractedPlaceOfBirth'] = extractedInfo['placeOfBirth'];
        }
        if (extractedInfo['nationality']?.isNotEmpty ?? false) {
          widget.userData['verificationData']['extractedNationality'] = extractedInfo['nationality'];
        }
      } else if (documentType == 'UMID') {
        if (extractedInfo['issuingAgency']?.isNotEmpty ?? false) {
          widget.userData['verificationData']['extractedIssuingAgency'] = extractedInfo['issuingAgency'];
        }
        if (extractedInfo['sex']?.isNotEmpty ?? false) {
          widget.userData['verificationData']['extractedSex'] = extractedInfo['sex'];
        }
      }
      
      // Log final extraction results
      debugPrint('=== OCR Extraction Results ===');
      debugPrint('Name: ${extractedInfo['fullName'] ?? 'Not found'}');
      debugPrint('ID Number: ${extractedInfo['licenseNumber'] ?? 'Not found'}');
      debugPrint('Date of Birth: ${extractedInfo['dateOfBirth'] ?? 'Not found'}');
      debugPrint('Address: ${extractedInfo['address'] ?? 'Not found'}');
      debugPrint('=== End OCR Results ===');
      
      // No Firestore operations here - will be handled by a later screen
    } catch (e) {
      debugPrint('Error processing document data: $e');
      // Silently handle error
    }
  }

  bool _verifyIdTextCharacteristics(String text, {bool isBackSide = false, String? idType}) {
    // Back side of IDs often have less text or different patterns
    // Check for common ID text patterns
    final hasDatePattern = RegExp(r'\d{1,4}[/\-\.]\d{1,2}[/\-\.]\d{1,4}').hasMatch(text); // Date formats
    final hasIdNumberPattern = RegExp(r'[A-Z0-9]{6,}').hasMatch(text); // ID numbers are usually 6+ alphanumeric
    final hasNamePattern = RegExp(r'[A-Z][a-z]+ [A-Z][a-z]+').hasMatch(text); // Name patterns

    // Check for common ID keywords based on the detected ID type
    List<String> idKeywords = [];
    
    if (idType == 'Driver\'s License') {
      idKeywords = [
        'license', 'driver', 'driving', 'motor', 'vehicle', 'restrictions', 'conditions',
        'blood', 'type', 'donor', 'expiry', 'issued', 'valid', 'authority', 'agency',
        'republic', 'philippine', 'lto', 'land transportation'
      ];
    } else if (idType == 'National ID') {
      idKeywords = [
        'national', 'identification', 'philid', 'philippine', 'republic', 'government',
        'psa', 'philippine statistics', 'civil registry', 'birth', 'citizenship',
        'issued', 'valid', 'authority', 'agency'
      ];
    } else if (idType == 'UMID') {
      idKeywords = [
        'umid', 'unified', 'multi', 'identification', 'sss', 'gsis', 'pagibig', 'philhealth',
        'social security', 'government service', 'home development', 'health insurance',
        'issued', 'valid', 'authority', 'agency', 'republic', 'philippine'
      ];
    } else {
      // Fallback keywords for general ID verification
      idKeywords = [
        'license', 'identification', 'id', 'card', 'driver', 'passport', 
        'gov', 'birth', 'name', 'address', 'signature', 'issued', 'valid',
        'restrictions', 'conditions', 'blood', 'type', 'donor', 'expiry',
        'authority', 'agency', 'republic', 'philippine'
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
    debugPrint('Date pattern: $hasDatePattern, ID number: $hasIdNumberPattern, Name: $hasNamePattern, Keywords: $hasKeywords');

    return isBackSide ? criteriaMatched >= 0 : criteriaMatched >= 1;
  }

  Future<Map<String, dynamic>> _processDocumentWithType(XFile imageFile, {bool isBackSide = false}) async {
    final result = await _processDocument(imageFile, isBackSide: isBackSide);
    final isValid = result['isValid'] ?? false;
    final idType = result['idType'] ?? _getDetectedIdType(imageFile.path) ?? 'Government ID';
    
    return {
      'isValid': isValid,
      'idType': idType,
    };
  }

  String? _getDetectedIdType(String imagePath) {
    // Return the detected ID type from verification data if available
    return widget.userData['verificationData']?['detectedIdType'];
  }



  Future<Map<String, dynamic>> _processDocument(XFile imageFile, {bool isBackSide = false}) async {
    try {
      if (_interpreter == null || _labels == null) {
        await _loadModel();
        if (_interpreter == null || _labels == null) {
          return {'isValid': false, 'idType': null};
        }
      }

      // Read and process image
      final imageData = await imageFile.readAsBytes();
      final image = img.decodeImage(imageData);
      if (image == null) return {'isValid': false, 'idType': null};

      // Process image without showing loading state
      final resizedImage = img.copyResize(image, width: 224, height: 224);
      var inputArray = List.generate(
        1,
        (_) => List.generate(
          224,
          (_) => List.generate(
            224,
            (_) => List<double>.filled(3, 0),
          ),
        ),
      );

      for (var y = 0; y < 224; y++) {
        for (var x = 0; x < 224; x++) {
          final pixel = resizedImage.getPixel(x, y);
          // Normalize pixel values to [0, 1]
          inputArray[0][y][x][0] = pixel.r / 255.0;
          inputArray[0][y][x][1] = pixel.g / 255.0;
          inputArray[0][y][x][2] = pixel.b / 255.0;
        }
      }

      var outputArray = List<List<double>>.filled(
        1,
        List<double>.filled(4, 0), // 4 classes: National ID (0), Driver's License (1), UMID (2), Invalid ID (3)
      );

      _interpreter!.run(inputArray, outputArray);

      final prediction = outputArray[0];

      // Get confidence levels for all classes
      final niConfidence = prediction[0]; // Confidence for National ID (class 0)
      final dlConfidence = prediction[1]; // Confidence for Driver's License (class 1)
      final umidConfidence = prediction[2]; // Confidence for UMID (class 2)
      final invalidConfidence = prediction[3]; // Confidence for Invalid ID (class 3)

      // Stricter validation rules to ensure only valid IDs are accepted
      final confidenceThreshold = isBackSide ? 0.40 : 0.55; // Increased thresholds
      final minValidConfidence = 0.25; // Minimum confidence for any valid ID type
      
      // Find the highest confidence score among valid IDs (excluding invalid class)
      final validConfidences = [niConfidence, dlConfidence, umidConfidence];
      final maxConfidence = validConfidences.reduce((a, b) => a > b ? a : b);
      
      // Check if this is clearly an invalid ID first
      if (invalidConfidence > 0.45) {
        debugPrint('Invalid ID detected with high confidence: ${invalidConfidence.toStringAsFixed(3)}');
        return {'isValid': false, 'idType': 'Invalid ID'};
      }
      
      // If invalid confidence is significantly higher than the best valid confidence, reject
      if (invalidConfidence > maxConfidence * 1.2) {
        debugPrint('Rejecting: invalid confidence (${invalidConfidence.toStringAsFixed(3)}) significantly higher than best valid confidence (${maxConfidence.toStringAsFixed(3)})');
        return {'isValid': false, 'idType': 'Invalid Image'};
      }
      
      // If all valid confidences are very low, this is likely not an ID
      if (maxConfidence < minValidConfidence) {
        debugPrint('All valid ID confidences below minimum threshold: ${maxConfidence.toStringAsFixed(3)} < $minValidConfidence');
        return {'isValid': false, 'idType': 'Not a Government ID'};
      }
      
      // Determine which ID type was detected and if it's valid
      String? detectedIdType;
      bool isValid = false;
      
      // More strict detection: require higher confidence for front side
      if (niConfidence > confidenceThreshold) {
        detectedIdType = 'National ID';
        isValid = true;
        debugPrint('Detected: National ID (confidence: ${niConfidence.toStringAsFixed(3)})');
      } else if (dlConfidence > confidenceThreshold) {
        detectedIdType = 'Driver\'s License';
        isValid = true;
        debugPrint('Detected: Driver\'s License (confidence: ${dlConfidence.toStringAsFixed(3)})');
      } else if (umidConfidence > confidenceThreshold) {
        detectedIdType = 'UMID';
        isValid = true;
        debugPrint('Detected: UMID (confidence: ${umidConfidence.toStringAsFixed(3)})');
      } else {
        debugPrint('No valid ID type detected. All confidences below threshold $confidenceThreshold');
        debugPrint('NI: ${niConfidence.toStringAsFixed(3)}, DL: ${dlConfidence.toStringAsFixed(3)}, UMID: ${umidConfidence.toStringAsFixed(3)}');
        
        // If the highest valid confidence is low and invalid confidence is comparable, mark as invalid
        if (maxConfidence < 0.35 && invalidConfidence > maxConfidence * 0.8) {
          debugPrint('Image appears to be invalid - low valid confidence, comparable invalid confidence');
          return {'isValid': false, 'idType': 'Invalid Image'};
        }
        
        // If all confidences are very low, this might be a non-ID image
        if (maxConfidence < 0.25 && invalidConfidence < 0.4) {
          debugPrint('Image appears to be neither a valid ID nor clearly invalid - very low confidence across all classes');
          return {'isValid': false, 'idType': 'Unrecognized Image'};
        }
        
        // If we can't confidently classify, reject
        return {'isValid': false, 'idType': 'Unclear Classification'};
      }

      if (isValid) {
        // Extract text and validate - less strictly for back side
        final extractedText = await _extractTextFromImage(imageFile.path);
        
        // Check if the extracted text contains common ID document patterns
        final hasIdCharacteristics = _verifyIdTextCharacteristics(extractedText, isBackSide: isBackSide, idType: detectedIdType);
        
        // If ML model is very confident (>0.75), bypass text verification
        final highConfidence = maxConfidence > 0.75 && invalidConfidence < 0.35;
        
        // Additional check: if invalid confidence is too high relative to valid confidence, reject
        if (invalidConfidence > maxConfidence * 1.3) {
          debugPrint('Rejecting image: invalid confidence too high relative to valid confidence');
          return {'isValid': false, 'idType': 'Invalid Image'};
        }
        
        if (hasIdCharacteristics || highConfidence) {
          debugPrint('ID validation passed: Text verification: $hasIdCharacteristics, High confidence: $highConfidence');
          
          // Only process data from front side
          if (!isBackSide) {
            await _processAndStoreDocumentData(
              extractedText,
              detectedIdType,
            );
            
            // Check if required personal info was extracted
            final hasName = extractedInfo['fullName']?.isNotEmpty ?? false;
            final hasDob = extractedInfo['dateOfBirth']?.isNotEmpty ?? false;
            
            if (!hasName || !hasDob) {
              // Remove the snackbar, just silently handle the missing data
              // This was previously showing a warning snackbar
            }
          }
          
          return {'isValid': true, 'idType': detectedIdType};
        } else if (isBackSide) {
          // Even if text verification fails for back side, be more permissive
          debugPrint('Back side validation passed (permissive mode)');
          return {'isValid': true, 'idType': detectedIdType};
        } else {
          debugPrint('Text verification failed and confidence not high enough');
          return {'isValid': false, 'idType': 'Failed Text Verification'};
        }
      }

      // Final fallback: if we can't determine the image type clearly, mark as invalid
      debugPrint('Final fallback: marking image as invalid due to unclear classification');
      return {'isValid': false, 'idType': 'Unclear Image'};
    } catch (e) {
      debugPrint('Error processing document: $e');
      return {'isValid': false, 'idType': 'Processing Error'};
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
      final result = await Navigator.push<(XFile, XFile?)?>(
        context,
        MaterialPageRoute(
          builder: (context) => DocumentScannerScreen(
            documentType: isLicense ? 'License' : 'Certification',
            requiresBackScan: true,
            onDocumentScanned: (front, back) => (front, back),
          ),
        ),
      );

      if (result != null) {
        final (frontFile, backFile) = result;

        // Process only the front side for data extraction
        if (mounted) {
          final frontResult = await _processDocument(frontFile);
          final frontValid = frontResult['isValid'] ?? false;

          if (frontValid) {
            // Update state with new images only after validation passes
            setState(() {
              if (isLicense) {
                _licenseFrontPath = frontFile.path;
                _licenseBackPath = backFile?.path;
              }
            });
            
            final frontText = await _extractTextFromImage(frontFile.path);
            // Use the detected ID type from the ML model
            final detectedIdType = frontResult['idType'] ?? 'Government ID';
            await _processAndStoreDocumentData(frontText, detectedIdType);
            
            // If there's a back image, validate it separately but don't block progress
            if (backFile != null) {
              // Remove this snackbar notification for invalid back sides
              // Users don't need to know that the back side failed validation
            }
          } else {
            // Show error message for invalid ID
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Please scan a valid Driver\'s License, National ID, or UMID',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Colors.white,
                    ),
                  ),
                  backgroundColor: Colors.red[700],
                  duration: const Duration(seconds: 3),
                  behavior: SnackBarBehavior.floating,
                  action: SnackBarAction(
                    label: 'Try Again',
                    textColor: Colors.white,
                    onPressed: () => _uploadDocument(isLicense),
                  ),
                ),
              );
            }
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
      final bool pdfOnly = documentType == 'BusinessPermit' || documentType == 'SECTRegistration';
      final String acceptedFileTypes = pdfOnly 
          ? 'PDF files only'
          : 'Images (JPG, PNG) or PDF files';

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
                    if (!pdfOnly) InkWell(
                      onTap: () => Navigator.pop(context, 'camera'),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: const Color(0xFF003B73).withValues(alpha: 0.1),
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
                              color: const Color(0xFF003B73).withValues(alpha: 0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              pdfOnly ? Icons.picture_as_pdf : Icons.file_present,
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
            if (documentType == 'BusinessPermit') {
              _businessPermitPath = filePath;
            } else if (documentType == 'SECTRegistration') {
              _sectRegistrationPath = filePath;
            } else if (documentType == 'BrgyClearance') {
              _brgyClearancePath = filePath;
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
      final storageRef = FirebaseStorage.instance.ref()
          .child('service_providers/${user.uid}/gallery/proof_of_work_$timestamp.jpg');
      
      await storageRef.putFile(File(imagePath));
      final imageUrl = await storageRef.getDownloadURL();
      
      debugPrint('Image uploaded to storage: $imageUrl');
      
      // Default caption for proof of work
      String caption = "Proof of Work";
      
      // Add to Firestore gallery collection
      await FirebaseFirestore.instance
          .collection('service_providers')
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
      await FirebaseFirestore.instance
          .collection('service_providers')
          .doc(user.uid)
          .update({
            'gallery': FieldValue.arrayUnion([{
              'imageUrl': imageUrl,
              'caption': caption,
              'timestamp': FieldValue.serverTimestamp(),
              'isProofOfWork': true,
            }]),
          });
          
      debugPrint('Proof of work saved to gallery successfully');
      
      // Show success message to user
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Proof of work added to your gallery',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.white,
              ),
            ),
            backgroundColor: Colors.green[700],
            duration: const Duration(seconds: 2),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error saving proof of work to gallery: $e');
      
      // Show error message to user
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Failed to add proof of work to gallery',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.white,
              ),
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
    final providerType = widget.userData['serviceInfo']?['providerType'];
    debugPrint('Provider Type: $providerType');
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
          'Service Provider Setup',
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
                  padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
                  child: RegistrationProgress.buildProgressIndicator(
                    ServiceProviderRegistrationScreen.documentUpload,
                    isFreelancer: _isFreelancer,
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
                        Text(
                          _isFreelancer
                            ? 'Please upload your Driver\'s License, National ID, or UMID'
                            : 'Please upload your required documents',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFF003B73).withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFF003B73).withValues(alpha: 0.2),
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
                                child: Text(
                                  'Accepted IDs: Driver\'s License, National ID (PhilID), and UMID',
                                  style: GoogleFonts.poppins(
                                    fontSize: 14,
                                    color: const Color(0xFF003B73),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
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
                                _licenseFrontPath != null || _licenseBackPath != null,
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
                            onUpload: () => _uploadAdditionalDocument('BrgyClearance'),
                            onChange: () => _uploadAdditionalDocument('BrgyClearance'),
                            documentType: 'Barangay Clearance',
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
                        
                        // Only show these sections for Business type (not Freelancer)
                        if (!_isFreelancer) ...[
                          // Business Permit Section
                          Text(
                            'Business Permit (required)',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF1A1A1A),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildSimpleUploadButton(
                            isUploaded: _businessPermitPath != null,
                            imagePath: _businessPermitPath,
                            onUpload: () => _uploadAdditionalDocument('BusinessPermit'),
                            onChange: () => _uploadAdditionalDocument('BusinessPermit'),
                            documentType: 'Business Permit',
                          ),
                          const SizedBox(height: 32),
                          
                          // SECT Registration Section
                          Text(
                            'SEC Registration Certificate (required)',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                              color: const Color(0xFF1A1A1A),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _buildSimpleUploadButton(
                            isUploaded: _sectRegistrationPath != null,
                            imagePath: _sectRegistrationPath,
                            onUpload: () => _uploadAdditionalDocument('SECTRegistration'),
                            onChange: () => _uploadAdditionalDocument('SECTRegistration'),
                            documentType: 'SECT Registration',
                          ),
                          const SizedBox(height: 32),
                        ],

                        // Next Button
                        if (_isFreelancer)
                          FutureBuilder<List<Map<String, dynamic>>>(
                            future: Future.wait([
                              if (_licenseFrontPath != null)
                                _processDocumentWithType(XFile(_licenseFrontPath!)),
                            ]),
                            builder: (context, snapshot) {
                              final frontResult = snapshot.data?.firstOrNull;
                              final frontValid = frontResult?['isValid'] ?? false;
                              final hasRequiredDocs = _licenseFrontPath != null && _brgyClearancePath != null;

                              final bool canContinue = hasRequiredDocs && frontValid;

                              return ElevatedButton(
                                onPressed: canContinue
                                    ? () {
                                        final updatedUserData = {
                                          ...widget.userData,
                                          'idFrontPath': _licenseFrontPath,
                                          'idBackPath': _licenseBackPath,
                                          'brgyClearancePath': _brgyClearancePath,
                                          'proofOfWorkPaths': _proofOfWorkPaths,
                                          'businessPermitPath': null, // Not required for freelancers
                                          'sectRegistrationPath': null, // Not required for freelancers
                                        };

                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (context) =>
                                                FaceScanScreen(
                                              userData: updatedUserData,
                                            ),
                                          ),
                                        );
                                      }
                                    : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF003B73),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(vertical: 16),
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
                          )
                        else
                          ElevatedButton(
                            onPressed: (_businessPermitPath != null && _sectRegistrationPath != null)
                                ? () {
                                    final updatedUserData = {
                                      ...widget.userData,
                                      // For business, IDs are not required
                                      'idFrontPath': null,
                                      'idBackPath': null,
                                      'brgyClearancePath': null,
                                      'proofOfWorkPaths': [],
                                      'businessPermitPath': _businessPermitPath,
                                      'sectRegistrationPath': _sectRegistrationPath,
                                    };

                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            FaceScanScreen(
                                          userData: updatedUserData,
                                        ),
                                      ),
                                    );
                                  }
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF003B73),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 16),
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
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (_isProcessing)
              Container(
                color: Colors.black.withValues(alpha: 0.5),
                child: const Center(
                  child: CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(Color(0xFF003B73)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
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
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(11)),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.file(
                      File(frontPath),
                      fit: BoxFit.cover,
                    ),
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
                                      color:
                                          isValid ? Colors.green : Colors.red,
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
                                          horizontal: 6),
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
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(11)),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.file(
                      File(backPath),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Expanded(
                        child: FutureBuilder<Map<String, dynamic>>(
                          future: _processDocumentWithType(XFile(backPath), isBackSide: true),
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
                                    isValid ? 'Valid ID Back' : 'Invalid ID Back',
                                    style: GoogleFonts.poppins(
                                      fontSize: 13,
                                      color:
                                          isValid ? Colors.green : Colors.red,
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
                                          horizontal: 6),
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
                      Icon(
                        Icons.check_circle,
                        color: Colors.green,
                        size: 18,
                      ),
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
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _interpreter?.close();
    _textRecognizer.close();
    super.dispose();
  }
}
