import 'dart:convert';
import 'dart:io';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Service for processing documents using Google Document AI
/// Specifically designed for Philippine National ID and Driver's License
class DocumentAIService {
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
  /// - entities: Map<String, dynamic> (extracted fields)
  /// - text: String (raw OCR text)
  /// - documentType: String
  Future<Map<String, dynamic>> processPhilippineID(File imageFile) async {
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

      // Call Cloud Function
      final result = await _functions
          .httpsCallable('processDocument')
          .call({
        'imageBase64': base64Image,
        'documentType': 'philippine_id',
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
      debugPrint('   Confidence: ${(confidenceValue * 100).toStringAsFixed(1)}%');
      debugPrint('   Document Type: ${data['documentType']}');
      
      // Check for error response
      if (data['success'] == false && data['error'] != null) {
        debugPrint('❌ Document AI Error: ${data['error']}');
        if (data['errorDetails'] != null) {
          debugPrint('   Error Details: ${data['errorDetails']}');
        }
      }
      
      // Convert entities map if present - ensure proper type conversion
      if (data['entities'] != null) {
        final rawEntities = data['entities'];
        if (rawEntities is Map) {
          // Convert from _Map<Object?, Object?> to Map<String, dynamic>
          data['entities'] = Map<String, dynamic>.from(
            rawEntities.map((key, value) => MapEntry(key.toString(), value))
          );
          final entities = data['entities'] as Map<String, dynamic>;
          debugPrint('   Entities Found: ${entities.keys.length}');
          
          if (entities.isNotEmpty) {
            debugPrint('📋 Extracted Fields:');
            entities.forEach((key, value) {
              debugPrint('   - $key: $value');
            });
          }
        } else {
          debugPrint('   Entities Found: 0 (invalid format)');
          data['entities'] = <String, dynamic>{};
        }
      } else {
        debugPrint('   Entities Found: 0');
        data['entities'] = <String, dynamic>{};
      }

      return data;
    } catch (e) {
      debugPrint('❌ Document AI Error: $e');
      rethrow;
    }
  }

  /// Extract specific field from Document AI response
  /// Returns null if field doesn't exist or response failed
  String? extractField(Map<String, dynamic> response, String fieldName) {
    if (response['success'] != true) return null;
    
    final entities = response['entities'] as Map<String, dynamic>?;
    return entities?[fieldName]?.toString();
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
    final success = response['success'] == true;
    final confidence = _getConfidenceValue(response);
    final hasEntities = (response['entities'] as Map?)?.isNotEmpty ?? false;
    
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
    
    // Philippine License format: N01-12-345678 (varies by region)
    final licensePattern = RegExp(r'^[A-Z]\d{2}-\d{2}-\d{6}$');
    return licensePattern.hasMatch(license);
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
}
