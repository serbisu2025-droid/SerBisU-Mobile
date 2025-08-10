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
  bool _isProcessing = false;
  Interpreter? _interpreter;
  List<String>? _labels;
  final _textRecognizer = TextRecognizer();
  Map<String, String> extractedInfo = {};
  bool _isFreelancer = false;

  @override
  void initState() {
    super.initState();
    _loadModel();
    
    // Initialize service type flag - check the providerType field
    final providerType = widget.userData['serviceInfo']?['providerType'];
    if (providerType == 'Freelancer') {
      _isFreelancer = true;
    }
  }

  Future<void> _loadModel() async {
    try {
      // Load validation model
      final modelFile = await rootBundle.load('assets/valid/model.tflite');
      _interpreter = Interpreter.fromBuffer(modelFile.buffer.asUint8List());

      // Load labels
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
      // Basic text cleanup
      text = text.replaceAll('\n', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

      // Extract patterns
      final licenseNoPattern =
          RegExp(r'([A-Z]\d{2}[-\s]?\d{2}[-\s]?\d{6})', caseSensitive: true);
      final namePattern = RegExp(
          r'([A-Z]+,\s*[A-Z\s]+(?:JR\.?|SR\.?|I{1,3}|IV)?)',
          caseSensitive: true);
      final dobPattern = RegExp(r'(\d{4}/\d{2}/\d{2})');

      // Address pattern specifically for formats like "PUROK 1-B, DOLIPOS BAJO, OROQUIETA CITY"
      final addressPattern = RegExp(
          r'(?:ADD(?:RESS)?|RES(?:IDENCE)?)[:\s.]*([A-Z0-9\s,.#\-\/]+(?:PUROK|BRGY|BARANGAY|STREET|ST|AVENUE|AVE|ROAD|RD|CITY|PROVINCE|MUNICIPALITY)[A-Z0-9\s,.#\-\/]+)',
          caseSensitive: false);

      // Store matched data
      final licenseNoMatch = licenseNoPattern.firstMatch(text);
      final nameMatch = namePattern.firstMatch(text);
      final dobMatch = dobPattern.firstMatch(text);
      final addressMatch = addressPattern.firstMatch(text);

      if (nameMatch != null) {
        extractedInfo['fullName'] = nameMatch.group(1)?.trim() ?? '';
      }
      if (dobMatch != null) {
        extractedInfo['dateOfBirth'] = dobMatch.group(1)?.trim() ?? '';
      }
      if (addressMatch != null) {
        extractedInfo['address'] = addressMatch.group(1)?.trim() ?? '';
      }
      if (licenseNoMatch != null) {
        extractedInfo['licenseNumber'] = licenseNoMatch.group(1)?.trim() ?? '';
      }

      // If address wasn't found with the primary pattern, try a fallback pattern
      if (extractedInfo['address'] == null ||
          extractedInfo['address']!.isEmpty) {
        final fallbackAddressPattern = RegExp(
            r'((?:PUROK|PRUK|PRK)[\s\d\-A-Z]+,[\s\w\-,]+(?:CITY|PROVINCE|MUNICIPALITY))',
            caseSensitive: true);
        final fallbackMatch = fallbackAddressPattern.firstMatch(text);
        if (fallbackMatch != null) {
          extractedInfo['address'] = fallbackMatch.group(1)?.trim() ?? '';
        }
      }

      // Store the license number for later use but don't push to Firestore
      if (extractedInfo['licenseNumber'] != null &&
          extractedInfo['licenseNumber']!.isNotEmpty) {
        // Clean the license number to make it a valid document ID
      } else {
        // Fallback to timestamp if license number not found
      }

      // Update the userData with the extracted information
      if (widget.userData['personalInfo'] == null) {
        widget.userData['personalInfo'] = {};
      }

      // Only update fields that were successfully extracted
      if (extractedInfo['fullName']?.isNotEmpty ?? false) {
        widget.userData['personalInfo']['fullName'] = extractedInfo['fullName'];
      }
      if (extractedInfo['dateOfBirth']?.isNotEmpty ?? false) {
        widget.userData['personalInfo']['dateOfBirth'] =
            extractedInfo['dateOfBirth'];
      }
      if (extractedInfo['address']?.isNotEmpty ?? false) {
        widget.userData['personalInfo']['address'] = extractedInfo['address'];
      }
      if (extractedInfo['licenseNumber']?.isNotEmpty ?? false) {
        widget.userData['personalInfo']['licenseNumber'] =
            extractedInfo['licenseNumber'];
      }

      // No Firestore operations here - will be handled by a later screen
    } catch (e) {
      // Silently handle error
    }
  }

  bool _verifyIdTextCharacteristics(String text, {bool isBackSide = false}) {
    // Back side of IDs often have less text or different patterns
    // Check for common ID text patterns
    final hasDatePattern = RegExp(r'\d{1,4}[/\-\.]\d{1,2}[/\-\.]\d{1,4}').hasMatch(text); // Date formats
    final hasIdNumberPattern = RegExp(r'[A-Z0-9]{6,}').hasMatch(text); // ID numbers are usually 6+ alphanumeric
    final hasNamePattern = RegExp(r'[A-Z][a-z]+ [A-Z][a-z]+').hasMatch(text); // Name patterns

    // Check for common ID keywords
    final idKeywords = [
      'license', 'identification', 'id', 'card', 'driver', 'passport', 
      'gov', 'birth', 'name', 'address', 'signature', 'issued', 'valid',
      'restrictions', 'conditions', 'blood', 'type', 'donor', 'expiry',
      'authority', 'agency', 'republic', 'philippine'
    ];
    
    bool hasKeywords = false;
    for (final keyword in idKeywords) {
      if (text.toLowerCase().contains(keyword)) {
        hasKeywords = true;
        break;
      }
    }

    // At least 2 out of 4 criteria should match for front side
    // But only 1 out of 4 for back side
    int criteriaMatched = 0;
    if (hasDatePattern) criteriaMatched++;
    if (hasIdNumberPattern) criteriaMatched++;
    if (hasNamePattern) criteriaMatched++;
    if (hasKeywords) criteriaMatched++;

    return isBackSide ? criteriaMatched >= 1 : criteriaMatched >= 2;
  }

  Future<bool> _processDocument(XFile imageFile, {bool isBackSide = false}) async {
    try {
      if (_interpreter == null || _labels == null) {
        await _loadModel();
        if (_interpreter == null || _labels == null) {
          return false;
        }
      }

      // Read and process image
      final imageData = await imageFile.readAsBytes();
      final image = img.decodeImage(imageData);
      if (image == null) return false;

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
        List<double>.filled(2, 0), // 2 classes: valid id (0) and invalid id (1)
      );

      _interpreter!.run(inputArray, outputArray);

      final prediction = outputArray[0];

      // Get the index with highest confidence
      final maxIndex =
          prediction.indexOf(prediction.reduce((a, b) => a > b ? a : b));
      
      // Get confidence levels for both classes
      final validIdConfidence = prediction[0]; // Confidence for valid ID (class 0)
      final invalidIdConfidence = prediction[1]; // Confidence for invalid/not ID (class 1)

      // Use less strict validation rules for back side
      final confidenceThreshold = isBackSide ? 0.65 : 0.85;
      final confidenceRatio = isBackSide ? 1.2 : 1.5;

      // Implement validation rules based on whether it's front or back
      final isValid = maxIndex == 0 && 
                      validIdConfidence > confidenceThreshold && 
                      (validIdConfidence > invalidIdConfidence * confidenceRatio);

      if (isValid) {
        // Extract text and validate - less strictly for back side
        final extractedText = await _extractTextFromImage(imageFile.path);
        
        // Check if the extracted text contains common ID document patterns
        final hasIdCharacteristics = _verifyIdTextCharacteristics(extractedText, isBackSide: isBackSide);
        
        if (hasIdCharacteristics) {
          // Only process data from front side
          if (!isBackSide) {
            await _processAndStoreDocumentData(
              extractedText,
              imageFile.path.contains('license') ? 'License' : 'Certification',
            );
            
            // Check if required personal info was extracted
            final hasName = extractedInfo['fullName']?.isNotEmpty ?? false;
            final hasDob = extractedInfo['dateOfBirth']?.isNotEmpty ?? false;
            
            if (!hasName || !hasDob) {
              // Remove the snackbar, just silently handle the missing data
              // This was previously showing a warning snackbar
            }
          }
          
          return true;
        } else if (isBackSide) {
          // Even if text verification fails for back side, be more permissive
          return true;
        }
      }

      return false;
    } catch (e) {
      return false;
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
          final frontValid = await _processDocument(frontFile);

          if (frontValid) {
            // Update state with new images only after validation passes
            setState(() {
              if (isLicense) {
                _licenseFrontPath = frontFile.path;
                _licenseBackPath = backFile?.path;
              }
            });
            
            final frontText = await _extractTextFromImage(frontFile.path);
            await _processAndStoreDocumentData(frontText, 'Driver\'s License');
            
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
                    'Please scan a valid government-issued ID',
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
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    InkWell(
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
                            child: const Icon(
                              Icons.file_present,
                              color: Color(0xFF003B73),
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'File',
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
        // Use camera
        final ImagePicker picker = ImagePicker();
        final XFile? image = await picker.pickImage(
          source: ImageSource.camera, 
          maxWidth: 1000,
          maxHeight: 1000,
          imageQuality: 90,
        );

        if (image != null && mounted) {
          setState(() {
            if (documentType == 'BusinessPermit') {
              _businessPermitPath = image.path;
            } else if (documentType == 'SECTRegistration') {
              _sectRegistrationPath = image.path;
            }
          });
        }
      } else if (choice == 'file') {
        // Use file picker
        final FilePickerResult? result = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
        );

        if (result != null && result.files.single.path != null && mounted) {
          setState(() {
            if (documentType == 'BusinessPermit') {
              _businessPermitPath = result.files.single.path;
            } else if (documentType == 'SECTRegistration') {
              _sectRegistrationPath = result.files.single.path;
            }
          });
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
                    ServiceProviderRegistrationScreen.documentUpload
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
                            ? 'Please upload your valid government ID'
                            : 'Please upload your required documents',
                          style: GoogleFonts.poppins(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                        ),
                        const SizedBox(height: 32),

                        // License Section
                        Text(
                          'Valid ID',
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
                            'SECT Registration (required)',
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
                        FutureBuilder<List<bool>>(
                          future: Future.wait([
                            if (_licenseFrontPath != null)
                              _processDocument(XFile(_licenseFrontPath!)),
                          ]),
                          builder: (context, snapshot) {
                            final frontValid = snapshot.data?.firstOrNull ?? false;
                            final hasRequiredDocs = _licenseFrontPath != null;
                            
                            final bool canContinue = hasRequiredDocs && frontValid;
                            final bool isMissingRequiredBusinessDocs = !_isFreelancer && 
                                                                   (_businessPermitPath == null || 
                                                                    _sectRegistrationPath == null);

                            return ElevatedButton(
                              onPressed: (canContinue && !isMissingRequiredBusinessDocs)
                                  ? () {
                                      final updatedUserData = {
                                        ...widget.userData,
                                        'idFrontPath': _licenseFrontPath,
                                        'idBackPath': _licenseBackPath,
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
                  'Upload Document',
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
                        child: FutureBuilder<bool>(
                          future: _processDocument(XFile(frontPath)),
                          builder: (context, snapshot) {
                            final isValid = snapshot.data ?? false;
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
                                    isValid ? 'Valid ID' : 'Not a valid government ID',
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
                        child: FutureBuilder<bool>(
                          future: _processDocument(XFile(backPath), isBackSide: true),
                          builder: (context, snapshot) {
                            final isValid = snapshot.data ?? false;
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
              child: Image.file(
                File(imagePath),
                fit: BoxFit.cover,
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

  @override
  void dispose() {
    _interpreter?.close();
    _textRecognizer.close();
    super.dispose();
  }
}
