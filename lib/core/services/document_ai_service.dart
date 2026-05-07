import 'dart:convert';
import 'dart:io';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Comprehensive ID validation result
class IDValidationResult {
  final bool isValid;
  final List<String> errors;
  final List<String> warnings;
  final Map<String, dynamic> details;

  IDValidationResult({
    required this.isValid,
    required this.errors,
    required this.warnings,
    required this.details,
  });

  Map<String, dynamic> toMap() {
    return {
      'isValid': isValid,
      'errors': errors,
      'warnings': warnings,
      'details': details,
    };
  }
}

/// Service for processing documents using Google Document AI
/// Specifically designed for Philippine National ID and Driver's License
class DocumentAIService {
  /// Helper function to safely convert entities from any format to
  /// Handles, null, and already converted maps
  /// This ensures consistent entity conversion across all access points
  static Map<String, dynamic> safeConvertEntities(dynamic entitiesRaw) {
    // Return empty map if null
    if (entitiesRaw == null) {
      return <String, dynamic>{};
    }

    // If already a properly typed map, return it
    if (entitiesRaw is Map<String, dynamic>) {
      return entitiesRaw;
    }

    // If it's a Map but not the right type, convert it
    if (entitiesRaw is Map) {
      try {
        final convertedEntities = <String, dynamic>{};
        entitiesRaw.forEach((key, value) {
          final stringKey = key.toString();
          // Convert nested maps if present
          if (value is Map) {
            convertedEntities[stringKey] = Map<String, dynamic>.from(
              value.map((k, v) => MapEntry(k.toString(), v))
            );
          } else {
            convertedEntities[stringKey] = value;
          }
        });
        return convertedEntities;
      } catch (e) {
        debugPrint('⚠️ Error in safeConvertEntities: $e');
        return <String, dynamic>{};
      }
    }

    // If it's not a map at all, return empty
    debugPrint('⚠️ Entities is not a Map, type: ${entitiesRaw.runtimeType}');
    return <String, dynamic>{};
  }

  // Get Firebase Functions instance for the current authenticated app
  FirebaseFunctions get _functions {
    try {
      // Use instanceFor to ensure it uses the same Firebase app as Auth
      return FirebaseFunctions.instanceFor(
        region: 'us-central1',
      );
    } catch (e) {
      debugPrint('⚠️ Error getting Functions instance: $e');
      rethrow;
    }
  }

  /// Process Philippine ID or Driver's License using Document AI
  ///
  /// Returns a map containing:
  /// - success: bool
  /// - confidence: double
  /// - entities: (extracted fields)
  /// - text: String (raw OCR text)
  /// - documentType: String
  Future<Map<String, dynamic>> processPhilippineID(
    File imageFile, {
    String? firstNameHint,
    String? lastNameHint,
    String? middleNameHint,
  }) async {
    try {
      // Check if user is authenticated
      final currentUser = FirebaseAuth.instance.currentUser;

      debugPrint('🔐 Authentication Check:');
      debugPrint('   User ID: ${currentUser?.uid ?? "NOT LOGGED IN"}');
      debugPrint('   Email: ${currentUser?.email ?? "N/A"}');
      debugPrint('   Anonymous: ${currentUser?.isAnonymous ?? false}');
      debugPrint('   Provider: ${currentUser?.providerData.isNotEmpty == true ? currentUser?.providerData.first.providerId : "none"}');

      if (currentUser == null) {
        throw Exception('❌ User must be authenticated. Please sign in first.');
      }

      // Get fresh ID token to ensure auth is valid
      try {
        final idToken = await currentUser.getIdToken(true);
        debugPrint('✅ Got fresh auth token (${idToken?.substring(0, 20)}...)');
      } catch (tokenError) {
        debugPrint('⚠️ Warning: Could not refresh token: $tokenError');
      }

      // Read image file and convert to base64
      final bytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(bytes);

      debugPrint('📤 Sending image to Document AI Cloud Function...');
      debugPrint('📏 Image size: ${bytes.length} bytes (${(bytes.length / 1024).toStringAsFixed(2)} KB)');
      debugPrint('🌍 Region: asia-southeast1');
      debugPrint('⚡ Function: processDocument');
      debugPrint('🔑 Auth: ${currentUser.uid}');

      // Call Cloud Function - Document OCR only
      final result = await _functions.httpsCallable('processDocument').call({
        'imageBase64': base64Image,
        'documentType': 'philippine_id',
        if (firstNameHint != null) 'firstNameHint': firstNameHint,
        if (lastNameHint != null) 'lastNameHint': lastNameHint,
        if (middleNameHint != null) 'middleNameHint': middleNameHint,
      });

      // Convert result.data from _Map<Object?, Object?> to Map<String, dynamic>
      // Firebase Functions returns nullable Object types, need explicit conversion
      final rawData = result.data;
      if (rawData == null) {
        throw Exception('Document AI returned null response');
      }

      // Convert map with proper type conversion
      final data = Map<String, dynamic>.from(rawData as Map);

      debugPrint('✅ Document AI Response:');
      debugPrint('   Success: ${data['success']}');
      final confidenceValue = _getConfidenceValue(data);
      debugPrint('   Extraction Confidence: ${(confidenceValue * 100).toStringAsFixed(1)}%');
      debugPrint('   Document Type: ${data['documentType']}');

      // Check for error response
      if (data['success'] == false && data['error'] != null) {
        debugPrint('❌ Document AI Error: ${data['error']}');
        if (data['errorDetails'] != null) {
          debugPrint('   Error Details: ${data['errorDetails']}');
        }
      }

      // Convert entities map if present - ensure proper type conversion
      // Always use the safe converter to handle all edge cases
      final rawEntities = data['entities'];
      data['entities'] = safeConvertEntities(rawEntities);

      // Entities are already converted by safeConvertEntities, so this is safe
      final entities = data['entities'] as Map<String, dynamic>;
      debugPrint('   Entities Found: ${entities.keys.length}');

      if (entities.isNotEmpty) {
        debugPrint('📋 Extracted Fields:');
        entities.forEach((key, value) {
          debugPrint('   - $key: $value');
        });
      }

      // Ensure the entire response is properly typed by creating a new map
      // This prevents any _Map<dynamic, dynamic> from being returned
      return Map<String, dynamic>.from(data);
    } catch (e, stackTrace) {
      debugPrint('❌ Document AI Error: $e');
      debugPrint('Stack trace: $stackTrace');
      rethrow;
    }
  }

  /// Extract specific field from Document AI response
  /// Returns null if field doesn't exist or response failed
  String? extractField(Map<String, dynamic> response, String fieldName) {
    // Ensure response is properly typed
    final typedResponse = Map<String, dynamic>.from(response);

    if (typedResponse['success'] != true) return null;

    // Use safe converter to handle all entity formats
    final entities = safeConvertEntities(typedResponse['entities']);
    return entities[fieldName]?.toString();
  }

  /// Extract all common fields as a structured object
  Map<String, String?> extractAllFields(Map<String, dynamic> response) {
    return {
      'fullName': extractField(response, 'fullName'),
      'firstName': extractField(response, 'firstName'),
      'middleName': extractField(response, 'middleName'),
      'lastName': extractField(response, 'lastName'),
      'dateOfBirth': extractField(response, 'dateOfBirth'),
      'gender': extractField(response, 'gender'),
      'address': extractField(response, 'address'),
      'idNumber': extractField(response, 'idNumber'),
      'licenseNumber': extractField(response, 'licenseNumber'),
      'bloodType': extractField(response, 'bloodType'),
      'placeOfBirth': extractField(response, 'placeOfBirth'),
      'nationality': extractField(response, 'nationality'),
      'expiryDate': extractField(response, 'expiryDate'),
      'issueDate': extractField(response, 'issueDate'),
    };
  }

  /// Safely convert confidence value from JSON (can be int or double)
  double _getConfidenceValue(Map<String, dynamic> response) {
    final confidenceValue = response['confidence'];
    if (confidenceValue == null) return 0.0;
    if (confidenceValue is int) return confidenceValue.toDouble();
    if (confidenceValue is double) return confidenceValue;
    return double.tryParse(confidenceValue.toString()) ?? 0.0;
  }

  /// Check if document processing was successful
  /// Considers both success flag and minimum confidence threshold
  bool isValid(Map<String, dynamic> response, {double minConfidence = 0.70}) {
    // Ensure response is properly typed
    final typedResponse = Map<String, dynamic>.from(response);

    final success = typedResponse['success'] == true;
    final confidence = _getConfidenceValue(typedResponse);
    // Use safe converter to check for entities instead of direct cast
    final entities = safeConvertEntities(typedResponse['entities']);
    final hasEntities = entities.isNotEmpty;

    return success && confidence >= minConfidence && hasEntities;
  }

  /// Get confidence level as percentage string
  String getConfidenceString(Map<String, dynamic> response) {
    final confidence = _getConfidenceValue(response);
    return '${(confidence * 100).toStringAsFixed(1)}%';
  }

  /// Get confidence level as a rating (Low, Medium, High, Very High)
  String getConfidenceRating(Map<String, dynamic> response) {
    final confidence = _getConfidenceValue(response);

    if (confidence >= 0.95) return 'Very High';
    if (confidence >= 0.85) return 'High';
    if (confidence >= 0.70) return 'Medium';
    return 'Low';
  }

  /// Check if the response indicates a specific document type
  bool isNationalID(Map<String, dynamic> response) {
    final docType = response['documentType']?.toString().toLowerCase() ?? '';
    return docType.contains('national') || docType.contains('id');
  }

  bool isDriverLicense(Map<String, dynamic> response) {
    final docType = response['documentType']?.toString().toLowerCase() ?? '';
    return docType.contains('license') || docType.contains('driver');
  }

  /// Get the raw OCR text from the document
  String? getRawText(Map<String, dynamic> response) {
    return response['text']?.toString();
  }

  /// Get fraud detection signals from Identity Document Proofing
  /// Returns null if fraud signals are not available
  Map<String, dynamic>? getFraudSignals(Map<String, dynamic> response) {
    final fraudSignalsRaw = response['fraudSignals'];
    if (fraudSignalsRaw == null) return null;

    try {
      return Map<String, dynamic>.from(fraudSignalsRaw as Map);
    } catch (e) {
      debugPrint('⚠️ Error converting fraudSignals in getFraudSignals: $e');
      return null;
    }
  }

  /// Check if document passed fraud detection/verification
  /// Returns true if verification status is PASSED or PASSED_WITH_WARNINGS
  bool passedFraudDetection(Map<String, dynamic> response) {
    // Check new verification object first
    Map<String, dynamic>? verification;
    try {
      final verificationRaw = response['verification'];
      if (verificationRaw != null) {
        verification = Map<String, dynamic>.from(verificationRaw as Map);
      }
    } catch (e) {
      verification = null;
    }

    if (verification != null) {
      final verified = verification['verified'] as bool?;
      if (verified != null) {
        return verified;
      }
      final status = verification['status']?.toString().toUpperCase();
      return status == 'PASSED' || status == 'PASSED_WITH_WARNINGS';
    }

    // Fallback to old verificationStatus field
    final status = response['verificationStatus']?.toString().toUpperCase();
    return status == 'PASSED' || status == 'PASSED_WITH_WARNINGS';
  }

  /// Get verification status from Identity Document Proofing
  /// Returns: PASSED, PASSED_WITH_WARNINGS, REVIEW_REQUIRED, FAILED, NOT_VERIFIED, NOT_AVAILABLE, or null
  String? getVerificationStatus(Map<String, dynamic> response) {
    // Check new verification object first
    Map<String, dynamic>? verification;
    try {
      final verificationRaw = response['verification'];
      if (verificationRaw != null) {
        verification = Map<String, dynamic>.from(verificationRaw as Map);
      }
    } catch (e) {
      debugPrint('⚠️ Error converting verification in getVerificationStatus: $e');
      verification = null;
    }

    if (verification != null) {
      return verification['status']?.toString();
    }

    // Fallback to old verificationStatus field
    return response['verificationStatus']?.toString();
  }

  /// Get fraud risk level
  /// Returns: MINIMAL, LOW, MEDIUM, HIGH, or null
  String? getFraudRiskLevel(Map<String, dynamic> response) {
    final fraudSignals = getFraudSignals(response);
    return fraudSignals?['riskLevel']?.toString();
  }

  /// Get fraud risk score (0.0 to 1.0, where 1.0 is highest risk)
  double getFraudRiskScore(Map<String, dynamic> response) {
    final fraudSignals = getFraudSignals(response);
    if (fraudSignals == null) return 0.0;
    final score = fraudSignals['fraudRiskScore'];
    if (score is num) return score.toDouble();
    return 0.0;
  }

  /// Check if document is detected as an identity document
  bool isIdentityDocument(Map<String, dynamic> response) {
    final fraudSignals = getFraudSignals(response);
    return fraudSignals?['isIdentityDocument'] == true;
  }

  /// Check if document has suspicious words
  bool hasSuspiciousWords(Map<String, dynamic> response) {
    final fraudSignals = getFraudSignals(response);
    return fraudSignals?['hasSuspiciousWords'] == true;
  }

  /// Get list of suspicious words found
  List<String> getSuspiciousWords(Map<String, dynamic> response) {
    final fraudSignals = getFraudSignals(response);
    final words = fraudSignals?['suspiciousWords'];
    if (words is List) {
      return words.map((w) => w.toString()).toList();
    }
    return [];
  }

  /// Check if image was manipulated
  bool isImageManipulated(Map<String, dynamic> response) {
    final fraudSignals = getFraudSignals(response);
    return fraudSignals?['isManipulated'] == true;
  }

  /// Check if document is an online duplicate (US only)
  bool isOnlineDuplicate(Map<String, dynamic> response) {
    final fraudSignals = getFraudSignals(response);
    return fraudSignals?['isOnlineDuplicate'] == true;
  }

  /// Validate extracted Philippine National ID number format
  bool isValidPCNNumber(String? pcn) {
    if (pcn == null) return false;

    // Philippine PCN format: 1234-5678-9012-3456 (16 digits with dashes)
    final pcnPattern = RegExp(r'^\d{4}-\d{4}-\d{4}-\d{4}$');
    return pcnPattern.hasMatch(pcn);
  }

  /// Validate extracted Philippine Driver's License number format
  bool isValidLicenseNumber(String? license) {
    if (license == null) return false;

    // Clean the input: trim and normalize separators
    final cleanedLicense = license.trim().toUpperCase();

    // Philippine License format: [Letter]NN-NN-NNNNNN (11 characters)
    // We use a broader pattern (8-15 chars) to handle diverse OCR results and extra trailing digits
    final licensePattern = RegExp(r'^[A-Z][0-9A-Z\s.-]{8,15}$');
    return licensePattern.hasMatch(cleanedLicense);
  }

  /// Format date string to a standard format
  String? formatDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) return null;

    try {
      final date = DateTime.parse(dateString);
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    } catch (e) {
      debugPrint('⚠️ Failed to parse date: $dateString');
      return dateString; // Return original if parsing fails
    }
  }

  /// Get user-friendly field name
  String _getFieldDisplayName(String fieldName) {
    const fieldNames = {
      'fullName': 'Full Name',
      'firstName': 'First Name',
      'lastName': 'Last Name',
      'middleName': 'Middle Name',
      'dateOfBirth': 'Date of Birth',
      'idNumber': 'ID Number',
      'licenseNumber': 'License Number',
      'address': 'Address',
    };
    return fieldNames[fieldName] ?? fieldName;
  }

  /// Attempt to recover missing fields from raw text using regex fallbacks
  /// This is useful when the AI model fails to identify a field as a structured entity
  Map<String, String> _attemptToRecoverMissingFields(String rawText, Map<String, dynamic> existingEntities) {
    final recovered = <String, String>{};

    // 1. Recover Date of Birth
    if (existingEntities['dateOfBirth'] == null || existingEntities['dateOfBirth'].toString().trim().isEmpty) {
      // Look for YYYY/MM/DD or YYYY-MM-DD or MM/DD/YYYY
      final dobPatterns = [
        RegExp(r'(\d{4}[/\-]\d{2}[/\-]\d{2})'), // 2003/11/03
        RegExp(r'(\d{2}[/\-]\d{2}[/\-]\d{4})'), // 11/03/2003
        RegExp(r'(?:BIRTH|DOB|DATE OF BIRTH)[:\s]*([A-Z]+\s+\d{1,2},?\s+\d{4})', caseSensitive: false), // MARCH 09, 2003
      ];

      for (final pattern in dobPatterns) {
        final match = pattern.firstMatch(rawText);
        if (match != null) {
          recovered['dateOfBirth'] = match.group(match.groupCount > 0 ? 1 : 0)!.trim();
          debugPrint('🩹 Recovered Date of Birth from raw text: ${recovered['dateOfBirth']}');
          break;
        }
      }
    }

    // 1.5. Recover License Number
    if (existingEntities['licenseNumber'] == null || existingEntities['licenseNumber'].toString().trim().isEmpty) {
      // Hyper-fuzzy matching: handle variable digit counts (missing leading zeros) and common OCR errors
      // Matches [Letter][1-3 digits][any non-digit junk][1-3 digits][junk][5-8 digits]
      final licensePattern = RegExp(r'([A-Z]\d{1,3}[^0-9A-Z]*\d{1,3}[^0-9A-Z]*\d{5,8})', caseSensitive: false);
      final match = licensePattern.firstMatch(rawText);
      if (match != null) {
        final raw = match.group(1)!.replaceAll(RegExp(r'[^A-Z0-9]'), '').toUpperCase();
        if (raw.length >= 10) {
           // Standardize format if possible
           final letter = raw[0];
           final rest = raw.substring(1);
           if (rest.length == 10) {
             recovered['licenseNumber'] = '$letter${rest.substring(0, 2)}-${rest.substring(2, 4)}-${rest.substring(4)}';
           } else {
             recovered['licenseNumber'] = raw;
           }
           debugPrint('🩹 Recovered License Number (fuzzy) from raw text: ${recovered['licenseNumber']}');
        }
      }
    }

    // 2. Recover Name if components are missing
    final hasFirstName = existingEntities['firstName'] != null && existingEntities['firstName'].toString().trim().isNotEmpty;
    final hasLastName = existingEntities['lastName'] != null && existingEntities['lastName'].toString().trim().isNotEmpty;

    if (!hasFirstName || !hasLastName) {
      // Look for format: "LASTNAME, FIRSTNAME MIDDLENAME"
      final namePattern = RegExp(r'([A-Z]+),\s*([A-Z\s]+)', caseSensitive: true);
      final match = namePattern.firstMatch(rawText);
      if (match != null) {
        final lastName = match.group(1)?.trim();
        final firstAndMiddle = match.group(2)!.trim().split(' ');

        if (lastName != null && firstAndMiddle.isNotEmpty) {
          if (!hasLastName) recovered['lastName'] = lastName;
          if (!hasFirstName) recovered['firstName'] = firstAndMiddle[0];
          if (firstAndMiddle.length > 1 && (existingEntities['middleName'] == null || existingEntities['middleName'].toString().isEmpty)) {
            recovered['middleName'] = firstAndMiddle.sublist(1).join(' ');
          }
          debugPrint('🩹 Recovered Name components from raw text: ${recovered['firstName']} ${recovered['lastName']}');
        }
      }
    }

    return recovered;
  }

  /// Comprehensive validation of ID document
  /// Validates format, required fields, fraud detection, and confidence
  /// Required fields for Skilled Worker registration: all must be extracted or flow does not proceed.
  static const List<String> skilledWorkerRequiredFields = [
    'firstName',
    'middleName',
    'lastName',
    'dateOfBirth',
    'idNumber',
  ];

  IDValidationResult validateID(Map<String, dynamic> response, {
    double minConfidence = 0.65,
    String? expectedDocumentType,
    List<String>? requiredFields,
  }) {
    final effectiveRequiredFields =
        requiredFields ?? skilledWorkerRequiredFields;
    // Ensure response is properly typed (handle _Map<dynamic, dynamic>)
    // Always convert to ensure type safety, even if it's already Map<String, dynamic>
    final typedResponse = Map<String, dynamic>.from(response);

    final errors = <String>[];
    final warnings = <String>[];
    final details = <String, dynamic>{};

    // 0. Extract raw text early for recovery
    final rawText = typedResponse['text']?.toString() ?? '';

    // 1. Basic processing validation
    if (typedResponse['success'] != true) {
      errors.add('Unable to process your document. Please ensure:\n'
          '• The image is clear and well-lit\n'
          '• The entire document is visible\n'
          '• You\'re scanning a valid Philippine ID or Driver\'s License\n'
          '• Try capturing the image again');
      return IDValidationResult(
        isValid: false,
        errors: errors,
        warnings: warnings,
        details: details,
      );
    }

    // 2. Confidence check
    final confidence = _getConfidenceValue(typedResponse);
    details['confidence'] = confidence;
    details['confidencePercentage'] = '${(confidence * 100).toStringAsFixed(1)}%';
    details['confidenceRating'] = getConfidenceRating(typedResponse);

    if (confidence < minConfidence) {
      final confidencePercent = (confidence * 100).toStringAsFixed(0);
      errors.add('Document quality is too low to verify ($confidencePercent% readable).\n\n'
          'Please try:\n'
          '• Ensuring good lighting (avoid shadows and glare)\n'
          '• Holding the camera steady\n'
          '• Making sure the entire document is in frame\n'
          '• Cleaning the camera lens\n'
          '• Capturing a new photo');
    } else if (confidence < 0.85) {
      warnings.add('Document quality is moderate. For best results, ensure good lighting and a clear image.');
    }

    // 3. Entities validation
    // Always use safe converter to handle all entity formats consistently
    final entities = safeConvertEntities(typedResponse['entities']);

    // 3.5. Try to recover missing fields from raw text
    final recovered = _attemptToRecoverMissingFields(rawText, entities);
    recovered.forEach((key, value) {
      if (entities[key] == null || entities[key].toString().trim().isEmpty) {
        entities[key] = value;
        debugPrint('🩹 Patched missing field "$key" with "$value"');
      }
    });

    details['entitiesCount'] = entities.length;
    details['extractedFields'] = entities.keys.toList();

    if (entities.isEmpty) {
      errors.add('Could not read any information from your document.\n\n'
          'This may be due to:\n'
          '• Poor image quality or lighting\n'
          '• Document is damaged or worn\n'
          '• Camera focus issues\n\n'
          'Please try capturing a clearer image.');
    }

    // 4. Required fields validation
    // For Skilled Worker registration we require: First Name, Middle Name, Last Name, Date of Birth, ID Number.
    // ID Number is satisfied by either idNumber (National ID) or licenseNumber (Driver's License).
    final missingFields = <String>[];
    for (final field in effectiveRequiredFields) {
      Object? value;
      if (field == 'idNumber') {
        // For Philippine IDs, the ID number might be labeled as idNumber or licenseNumber
        value = entities['idNumber'] ?? entities['licenseNumber'];
      } else {
        value = entities[field];
      }
      if (value == null || value.toString().trim().isEmpty) {
        missingFields.add(field);
      }
    }

    if (missingFields.isNotEmpty) {
      final missingFieldNames = missingFields.map(_getFieldDisplayName).join(', ');
      errors.add('Unable to read ${missingFieldNames.toLowerCase()} from your document.\n\n'
          'All of the following must be clearly visible and readable:\n'
          '• First Name, Middle Name, Last Name\n'
          '• Date of Birth\n'
          '• ID Number (or License Number for Driver\'s License)\n\n'
          'Please ensure:\n'
          '• The document is clearly visible\n'
          '• All text is readable (not blurry or cut off)\n'
          '• You\'re scanning the correct side of the ID\n'
          '• Try repositioning the document in better light');
    }
    details['missingFields'] = missingFields;

    // 5. Document type validation
    final documentType = typedResponse['documentType']?.toString() ?? 'unknown';
    details['documentType'] = documentType;

    if (documentType == 'unknown') {
      warnings.add('Could not automatically identify the document type. Please verify you\'re scanning a valid Philippine ID or Driver\'s License.');
    }

    // 6. ID number format validation
    final idNumber = entities['idNumber']?.toString();
    final licenseNumber = entities['licenseNumber']?.toString();

    if (isNationalID(typedResponse)) {
      if (idNumber != null && idNumber.isNotEmpty) {
        if (isValidPCNNumber(idNumber)) {
          details['idNumberValid'] = true;
        } else {
          errors.add('The National ID number format appears incorrect.\n\n'
              'Expected format: XXXX-XXXX-XXXX-XXXX (16 digits)\n'
              'Found: $idNumber\n\n'
              'Please check that you scanned the correct side of the National ID.');
          details['idNumberValid'] = false;
        }
      } else {
        warnings.add('National ID number could not be found. Please ensure the PCN is clearly visible.');
      }
    } else if (isDriverLicense(typedResponse)) {
      if (licenseNumber != null && licenseNumber.isNotEmpty) {
        if (isValidLicenseNumber(licenseNumber)) {
          details['licenseNumberValid'] = true;
        } else {
          errors.add('The Driver\'s License number format appears incorrect.\n\n'
              'Expected format: XNN-NN-NNNNNN (where X is a letter)\n'
              'Example: N01-12-345678 or K04-22-304105\n\n'
              'Please ensure your license number is clearly visible and try again.');
          details['licenseNumberValid'] = false;
        }
      } else {
        warnings.add('Driver\'s License number could not be found. Please ensure the license number is clearly visible.');
      }
    }

    // 7. Document type matching validation
    if (expectedDocumentType != null && expectedDocumentType.isNotEmpty) {
      final expectedTypeLower = expectedDocumentType.toLowerCase().trim();
      final detectedTypeLower = documentType.toLowerCase().trim();

      // Check if detected type matches expected type
      bool typeMatches = false;

      // Normalize expected type for matching
      // Handle "Driver's License" -> "driver license" or "license"
      final normalizedExpected = expectedTypeLower
          .replaceAll("'s", '')
          .replaceAll("'", '')
          .replaceAll(' ', '');

      // Normalize detected type
      final normalizedDetected = detectedTypeLower
          .replaceAll("'s", '')
          .replaceAll("'", '')
          .replaceAll(' ', '')
          .replaceAll('_', '');

      // Handle common variations and aliases
      if (normalizedExpected.contains('national') ||
          normalizedExpected.contains('philid') ||
          (normalizedExpected.contains('id') && !normalizedExpected.contains('driver'))) {
        // National ID variations
        typeMatches = normalizedDetected.contains('national') ||
            normalizedDetected.contains('philid') ||
            normalizedDetected.contains('philippineid') ||
            (normalizedDetected.contains('id') && !normalizedDetected.contains('driver') && !normalizedDetected.contains('license'));
      } else if (normalizedExpected.contains('driver') || normalizedExpected.contains('license')) {
        // Driver's License variations
        typeMatches = normalizedDetected.contains('driver') ||
            normalizedDetected.contains('license') ||
            normalizedDetected.contains('dl');
      } else if (normalizedExpected.contains('umid')) {
        // UMID variations
        typeMatches = normalizedDetected.contains('umid') ||
            normalizedDetected.contains('unified');
      } else {
        // Direct match or partial match
        typeMatches = normalizedDetected == normalizedExpected ||
            normalizedDetected.contains(normalizedExpected) ||
            normalizedExpected.contains(normalizedDetected);
      }

      if (!typeMatches) {
        final expectedDisplay = expectedDocumentType == 'Driver\'s License'
            ? 'Driver\'s License'
            : expectedDocumentType == 'National ID'
                ? 'National ID'
                : expectedDocumentType;
        final detectedDisplay = documentType == 'drivers_license' || documentType.toLowerCase().contains('license')
            ? 'Driver\'s License'
            : documentType == 'national_id' || documentType.toLowerCase().contains('national')
                ? 'National ID'
                : documentType;

        errors.add('Document type mismatch detected.\n\n'
            'You selected: $expectedDisplay\n'
            'Document detected: $detectedDisplay\n\n'
            'Please ensure you:\n'
            '• Selected the correct document type\n'
            '• Are scanning the correct ID\n'
            '• The document is clearly visible');
        details['typeMatch'] = false;
        debugPrint('🔍 Document Type Matching:');
        debugPrint('   Expected (normalized): $normalizedExpected');
        debugPrint('   Detected (normalized): $normalizedDetected');
        debugPrint('   Match: $typeMatches');
      } else {
        details['typeMatch'] = true;
        debugPrint('✅ Document type matches: "$expectedDocumentType" = "$documentType"');
      }
    }

    // 8. Legitimacy checks (custom validation logic)
    // 8.1. Check for required document-specific fields
    if (isNationalID(typedResponse)) {
      // National ID should have PCN number
      if (idNumber == null || idNumber.isEmpty) {
        warnings.add('National ID should contain a PCN (Philippine Card Number)');
      }
      // National ID should have full name
      if (entities['fullName'] == null || entities['fullName'].toString().trim().isEmpty) {
        warnings.add('National ID should contain full name');
      }
    } else if (isDriverLicense(typedResponse)) {
      // Driver's License should have license number
      if (licenseNumber == null || licenseNumber.isEmpty) {
        warnings.add('Driver\'s License should contain a license number');
      }
      // Driver's License should have full name
      if (entities['fullName'] == null || entities['fullName'].toString().trim().isEmpty) {
        warnings.add('Driver\'s License should contain full name');
      }
    }

    // 8.2. Consistency checks
    // Check if name components are consistent
    final fullName = entities['fullName']?.toString().trim() ?? '';
    final firstName = entities['firstName']?.toString().trim() ?? '';
    final lastName = entities['lastName']?.toString().trim() ?? '';

    if (fullName.isNotEmpty && (firstName.isNotEmpty || lastName.isNotEmpty)) {
      // Check if full name contains first/last name components
      final fullNameLower = fullName.toLowerCase();
      bool nameConsistent = true;

      if (firstName.isNotEmpty && !fullNameLower.contains(firstName.toLowerCase())) {
        nameConsistent = false;
      }
      if (lastName.isNotEmpty && !fullNameLower.contains(lastName.toLowerCase())) {
        nameConsistent = false;
      }

      if (!nameConsistent) {
        warnings.add('Name information appears inconsistent. This may be due to OCR errors. Please verify the name is correctly extracted.');
        details['nameConsistency'] = false;
      } else {
        details['nameConsistency'] = true;
      }
    }

    // 8.3. Text quality and completeness checks
    if (rawText.length < 50) {
      warnings.add('Very little text was extracted from the document. Please ensure the image is clear and all text is visible.');
      details['textQuality'] = 'low';
    } else if (rawText.length < 100) {
      warnings.add('Limited text was extracted. For best results, ensure good lighting and a clear image.');
      details['textQuality'] = 'moderate';
    } else {
      details['textQuality'] = 'good';
    }

    // 8.4. Field completeness check
    final expectedFields = isNationalID(typedResponse)
        ? ['fullName', 'idNumber', 'dateOfBirth', 'address']
        : ['fullName', 'licenseNumber', 'dateOfBirth', 'address'];

    final extractedExpectedFields = expectedFields.where((field) =>
      entities[field] != null && entities[field].toString().trim().isNotEmpty
    ).length;

    final completenessScore = extractedExpectedFields / expectedFields.length;
    details['fieldCompleteness'] = completenessScore;

    if (completenessScore < 0.5) {
      final percent = (completenessScore * 100).toStringAsFixed(0);
      errors.add('Unable to read most information from your document (only $percent% readable).\n\n'
          'This usually means:\n'
          '• The image is too blurry or dark\n'
          '• Important parts of the document are cut off\n'
          '• The document is damaged or worn\n\n'
          'Please try:\n'
          '• Improving lighting conditions\n'
          '• Ensuring the entire document is in frame\n'
          '• Capturing a new, clearer photo');
    } else if (completenessScore < 0.75) {
      final percent = (completenessScore * 100).toStringAsFixed(0);
      warnings.add('Some information could not be read from your document ($percent% complete). '
          'For best results, ensure good lighting and a clear image.');
    }

    // 8.5. Format validation for critical fields
    // Date of Birth format check (already done in section 9, but add format validation here)
    final dobValue = entities['dateOfBirth']?.toString() ?? '';
    if (dobValue.isNotEmpty) {
      // Check for common invalid patterns
      if (dobValue.toLowerCase().contains('phl') || dobValue.toLowerCase().contains('xxx')) {
        errors.add('The date of birth field contains invalid characters.\n\n'
            'This may be due to:\n'
            '• Poor image quality causing misread text\n'
            '• Background text being mistaken for the date\n\n'
            'Please try capturing a clearer image of the date of birth section.');
        details['dobFormatValid'] = false;
      } else {
        details['dobFormatValid'] = true;
      }
    }

    // 8.6. Address validation (basic check)
    final address = entities['address']?.toString().trim() ?? '';
    if (address.isNotEmpty && address.length < 10) {
      warnings.add('The address appears incomplete. Please ensure the full address is clearly visible in the image.');
    }

    details['legitimacyChecks'] = {
      'typeMatch': details['typeMatch'] ?? true,
      'nameConsistency': details['nameConsistency'] ?? true,
      'textQuality': details['textQuality'] ?? 'unknown',
      'fieldCompleteness': completenessScore,
      'dobFormatValid': details['dobFormatValid'] ?? true,
    };

    // 9. Date of Birth validation
    final dob = entities['dateOfBirth']?.toString() ?? '';
    if (dob.isNotEmpty) {
      // Try to parse the date to ensure it's valid
      try {
        // Handle various date formats
        String? dateStr = dob;
        if (dob.contains(',')) {
          // Format: "MARCH 09, 2003"
          final parts = dob.split(',');
          if (parts.length == 2) {
            final monthDay = parts[0].trim().split(' ');
            if (monthDay.length >= 2) {
              final month = monthDay[0];
              final day = monthDay[1];
              final year = parts[1].trim();
              // Try to create a date string that can be parsed
              final monthMap = {
                'JANUARY': '01', 'FEBRUARY': '02', 'MARCH': '03', 'APRIL': '04',
                'MAY': '05', 'JUNE': '06', 'JULY': '07', 'AUGUST': '08',
                'SEPTEMBER': '09', 'OCTOBER': '10', 'NOVEMBER': '11', 'DECEMBER': '12',
              };
              final monthNum = monthMap[month.toUpperCase()] ?? month;
              dateStr = '$year-$monthNum-${day.padLeft(2, '0')}';
            }
          }
        } else if (dob.contains('/')) {
          // Format: "03/09/2003" or "2003/03/09"
          final parts = dob.split('/');
          if (parts.length == 3) {
            String year, month, day;
            if (parts[0].length == 4) {
              // YYYY/MM/DD
              year = parts[0];
              month = parts[1].padLeft(2, '0');
              day = parts[2].padLeft(2, '0');
              dateStr = '$year-$month-$day';
            } else {
              // MM/DD/YYYY or DD/MM/YYYY - try both
              try {
                final testDate1 = DateTime(int.parse(parts[2]), int.parse(parts[0]), int.parse(parts[1]));
                if (testDate1.year >= 1900 && testDate1.year <= DateTime.now().year + 1) {
                  dateStr = '${parts[2]}-${parts[0].padLeft(2, '0')}-${parts[1].padLeft(2, '0')}';
                }
              } catch (_) {
                try {
                  final testDate2 = DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
                  if (testDate2.year >= 1900 && testDate2.year <= DateTime.now().year + 1) {
                    dateStr = '${parts[2]}-${parts[1].padLeft(2, '0')}-${parts[0].padLeft(2, '0')}';
                  }
                } catch (_) {}
              }
            }
          }
        }

        if (dateStr != null) {
          final parsedDate = DateTime.parse(dateStr);
          final currentDate = DateTime.now();
          final age = currentDate.year - parsedDate.year;

          // Validate age is reasonable (between 0 and 150)
          if (age < 0 || age > 150) {
            warnings.add('The date of birth appears invalid (calculated age: $age years). Please verify the date is correctly extracted.');
          } else if (age < 18) {
            warnings.add('The person appears to be under 18 years old. Please verify the date of birth is correct.');
          }

          details['dateOfBirthValid'] = true;
          details['age'] = age;
        }
      } catch (e) {
        warnings.add('Could not validate the date of birth format. Please ensure the date is clearly visible and try again.');
        details['dateOfBirthValid'] = false;
      }
    }

    // 10. Overall validation result
    final isValid = errors.isEmpty && confidence >= minConfidence && entities.isNotEmpty;

    details['validationSummary'] = {
      'totalErrors': errors.length,
      'totalWarnings': warnings.length,
      'isValid': isValid,
    };

    return IDValidationResult(
      isValid: isValid,
      errors: errors,
      warnings: warnings,
      details: details,
    );
  }
}
