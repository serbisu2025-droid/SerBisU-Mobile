import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:camera/camera.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:serbisu/core/constants/app_animations.dart';
import 'package:serbisu/core/services/document_ai_service.dart';
import 'package:serbisu/core/widgets/lottie_loading.dart';
import 'package:serbisu/features/skilled_worker/registration/controllers/document_scanner_controller.dart';
import 'package:serbisu/features/skilled_worker/registration/controllers/registration_controller.dart';

class DocumentScannerScreen extends StatefulWidget {
  final Function(XFile frontFile, XFile? backFile) onDocumentScanned;
  final bool requiresBackScan;
  final String documentType;

  const DocumentScannerScreen({
    super.key,
    required this.onDocumentScanned,
    this.requiresBackScan = true,
    required this.documentType,
  });

  @override
  State<DocumentScannerScreen> createState() => _DocumentScannerScreenState();
}

class _DocumentScannerScreenState extends State<DocumentScannerScreen> {
  CameraController? _controller;
  bool _isCameraInitialized = false;
  bool _isProcessing = false;
  String? _validationMessage;
  bool? _isValid;
  XFile? _frontImage;
  XFile? _backImage;
  final DocumentAIService _documentAIService = DocumentAIService();
  RegistrationController? _registrationController;
  late final DocumentScannerController _scannerController;

  bool _isWebMode = false;

  @override
  void initState() {
    super.initState();
    _scannerController = Get.put(DocumentScannerController(), permanent: false);
    if (kIsWeb) {
      _isWebMode = true;
      _isCameraInitialized = true;
    } else {
      _initializeCamera();
    }
    try {
      _registrationController = Get.find<RegistrationController>();
    } catch (e) {
      debugPrint('RegistrationController not found: $e');
      _registrationController = null;
    }
  }

  Future<void> _initializeCamera() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) return;

    _controller = CameraController(
      cameras.first,
      ResolutionPreset.high,
      enableAudio: false,
    );

    try {
      await _controller!.initialize();
      if (mounted) {
        setState(() => _isCameraInitialized = true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Camera initialization failed: $e')),
        );
      }
    }
  }

  Widget _buildValidationOverlay() {
    if (!_isProcessing && _validationMessage == null) {
      return const SizedBox.shrink();
    }

    return Container(
      color: Colors.black.withValues(alpha: 0.7),
      child: Center(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 32),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_isProcessing) ...[
                LottieLoading(size: 80, message: 'Processing...'),
                const SizedBox(height: 24),
              ],
              if (_validationMessage != null)
                Text(
                  _validationMessage!,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    color: _isValid == null
                        ? Colors.black87
                        : _isValid!
                            ? Colors.green
                            : Colors.red,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFlipIdOverlay() {
    return Container(
      color: Colors.black.withValues(alpha: 0.85),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 200,
              height: 200,
              child: AppLottie.asset(AppAnimations.flipId, repeat: false),
            ),
            const SizedBox(height: 24),
            Text(
              'Now scan the back side',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Flip your ID and position it in the frame',
              style: GoogleFonts.poppins(color: Colors.white70, fontSize: 16),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScanOverlay() {
    return Stack(
      children: [
        // Dark overlay with cutout for scanning area
        ClipPath(
          clipper: ScanAreaClipper(),
          child: Container(color: Colors.black.withValues(alpha: 0.7)),
        ),

        // Header text (reactive via GetX)
        Positioned(
          top: MediaQuery.of(context).padding.top + 60,
          left: 24,
          right: 24,
          child: Obx(() {
            final isFront = _scannerController.isScanningFront.value;
            return Column(
              children: [
                Text(
                  isFront
                      ? 'Please scan the front side'
                      : 'Please scan the back side',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Place your document in the rectangle',
                  style:
                      GoogleFonts.poppins(color: Colors.white70, fontSize: 16),
                  textAlign: TextAlign.center,
                ),
              ],
            );
          }),
        ),

        // Scanning area outline
        Center(
          child: Container(
            height: MediaQuery.of(context).size.width * 0.65,
            width: MediaQuery.of(context).size.width * 0.9,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.transparent),
            ),
            child: Stack(
              children: [
                CustomPaint(
                  size: Size.infinite,
                  painter: DashedRectanglePainter(),
                ),
                ...buildCornerIndicators(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> buildCornerIndicators() {
    return [
      Positioned(top: 0, left: 0, child: _buildCorner(true, true)),
      Positioned(top: 0, right: 0, child: _buildCorner(true, false)),
      Positioned(bottom: 0, left: 0, child: _buildCorner(false, true)),
      Positioned(bottom: 0, right: 0, child: _buildCorner(false, false)),
    ];
  }

  Widget _buildCorner(bool isTop, bool isLeft) {
    return SizedBox(
      width: 20,
      height: 20,
      child: CustomPaint(
        painter: CornerPainter(
          isTop: isTop,
          isLeft: isLeft,
          color: Colors.white,
        ),
      ),
    );
  }

  /// Web: file picker UI for front and back ID images.
  Widget _buildWebBody(BuildContext context) {
    final needsBack = widget.requiresBackScan && _backImage == null;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: const Color(0xFF003B73),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          _frontImage == null
              ? 'Select Front Side'
              : needsBack
                  ? 'Select Back Side'
                  : 'Document Scan',
          style: GoogleFonts.poppins(color: Colors.white),
        ),
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_frontImage == null) ...[
                  Text(
                    'Upload the front side of your ${widget.documentType}',
                    style: GoogleFonts.poppins(fontSize: 16),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _isProcessing
                        ? null
                        : () => _pickWebImage(isFront: true),
                    icon: const Icon(Icons.upload_file),
                    label: Text('Select front image',
                        style: GoogleFonts.poppins()),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF003B73),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ] else if (needsBack) ...[
                  Text(
                    'Now upload the back side',
                    style: GoogleFonts.poppins(fontSize: 16),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _isProcessing
                        ? null
                        : () => _pickWebImage(isFront: false),
                    icon: const Icon(Icons.upload_file),
                    label:
                        Text('Select back image', style: GoogleFonts.poppins()),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF003B73),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (_isProcessing || _validationMessage != null)
            _buildValidationOverlay(),
        ],
      ),
    );
  }

  Future<void> _pickWebImage({required bool isFront}) async {
    if (_isProcessing) return;
    final picker = ImagePicker();
    final source = await showDialog<ImageSource>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isFront ? 'Front image' : 'Back image',
            style: GoogleFonts.poppins()),
        content: Text(
          'Choose from camera or gallery.',
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, ImageSource.camera),
            child: const Text('Camera'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ImageSource.gallery),
            child: const Text('Gallery'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (source == null || !mounted) return;
    final file = await picker.pickImage(source: source, imageQuality: 85);
    if (file == null || !mounted) return;
    if (isFront) {
      setState(() {
        _frontImage = file;
      });
      if (!widget.requiresBackScan) {
        setState(() {
          _isProcessing = true;
          _validationMessage = 'Validating document...';
        });
        await _validateAndCompare(file, null);
      }
    } else {
      setState(() {
        _backImage = file;
        _isProcessing = true;
        _validationMessage = 'Validating document...';
      });
      await _validateAndCompare(_frontImage!, file);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isWebMode) {
      return _buildWebBody(context);
    }
    if (!_isCameraInitialized) {
      return Scaffold(
        body: Center(
          child: LottieLoading(size: 120, message: 'Loading camera...'),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        title: Obx(() => Text(
              _scannerController.isScanningFront.value
                  ? 'Scan Front Side'
                  : 'Scan Back Side',
              style: GoogleFonts.poppins(),
            )),
      ),
      body: Stack(
        children: [
          if (_controller != null) CameraPreview(_controller!),

          // Scanning overlay
          _buildScanOverlay(),

          // Flip ID animation overlay (after front scan, before back scan) — GetX
          Obx(() => _scannerController.showFlipIdAnimation.value
              ? _buildFlipIdOverlay()
              : const SizedBox.shrink()),

          // Processing/validation overlay
          if (_isProcessing || _validationMessage != null)
            _buildValidationOverlay(),

          // Capture button
          Positioned(
            bottom: 32,
            left: 0,
            right: 0,
            child: Center(
              child: GestureDetector(
                onTap: _isProcessing ? null : _takePicture,
                child: Container(
                  height: 64,
                  width: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    color: _isProcessing ? Colors.grey : Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _takePicture() async {
    if (_isProcessing || !_isCameraInitialized || _controller == null) return;

    try {
      setState(() {
        _isProcessing = true;
        _validationMessage = "Capturing image...";
      });

      final XFile file = await _controller!.takePicture();
      debugPrint('Picture taken: ${file.path}');

      if (_scannerController.isScanningFront.value) {
        // Store front image without validation
        _frontImage = file;

        setState(() {
          _isProcessing = false;
          _validationMessage = "✓ Front side captured";
          _isValid = true;
        });

        // Wait a moment to show success message
        await Future.delayed(const Duration(milliseconds: 500));

        if (!widget.requiresBackScan) {
          await _validateAndCompare(_frontImage!, null);
        } else {
          setState(() {
            _validationMessage = null;
            _isValid = null;
          });
          await _scannerController.showFlipThenSwitchToBack(
            duration: const Duration(milliseconds: 2500),
          );
          if (mounted) {
            setState(() => _isProcessing = false);
          }
        }
      } else {
        // Back image captured - now validate both front and back
        _backImage = file;
        await _validateAndCompare(_frontImage!, _backImage);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error taking picture: $e')));
        setState(() {
          _isProcessing = false;
          _validationMessage = "Failed to capture image. Please try again.";
          _isValid = false;
        });
      }
    }
  }

  /// Validate document and compare with user input
  Future<void> _validateAndCompare(XFile frontFile, XFile? backFile) async {
    setState(() {
      _isProcessing = true;
      _validationMessage = "Validating document...";
    });

    try {
      // Process front image with Document AI (bytes work on all platforms including web)
      final bytes = await frontFile.readAsBytes();
      final result =
          await _documentAIService.processPhilippineIDFromBytes(bytes);

      // Run comprehensive validation: do not proceed unless all 5 fields are extracted
      final validation = _documentAIService.validateID(
        result,
        minConfidence: 0.70,
        expectedDocumentType:
            widget.documentType, // Verify document type matches expected type
        requiredFields: DocumentAIService.skilledWorkerRequiredFields,
      );

      if (!validation.isValid) {
        // Log validation failure details for debugging
        debugPrint('❌ Document validation failed:');
        debugPrint(
          '   Confidence: ${validation.details['confidencePercentage'] ?? 'N/A'}',
        );
        debugPrint(
          '   Document Type: ${validation.details['documentType'] ?? 'unknown'}',
        );
        debugPrint(
          '   Entities Count: ${validation.details['entitiesCount'] ?? 0}',
        );
        debugPrint(
          '   Missing Fields: ${validation.details['missingFields'] ?? []}',
        );
        debugPrint('   Errors (${validation.errors.length}):');
        for (int i = 0; i < validation.errors.length; i++) {
          debugPrint('     ${i + 1}. ${validation.errors[i]}');
        }
        if (validation.warnings.isNotEmpty) {
          debugPrint('   Warnings (${validation.warnings.length}):');
          for (int i = 0; i < validation.warnings.length; i++) {
            debugPrint('     ${i + 1}. ${validation.warnings[i]}');
          }
        }

        _scannerController.resetToFrontScan();
        setState(() {
          _isProcessing = false;
          _validationMessage = null;
          _isValid = false;
          _frontImage = null;
          _backImage = null;
        });

        if (mounted) {
          _showErrorDialog(
            'Document Validation Failed',
            validation.errors.isNotEmpty
                ? validation.errors.join('\n\n')
                : 'The document could not be validated.\n\n'
                    'Please ensure:\n'
                    '• You scanned a valid Philippine ID or Driver\'s License\n'
                    '• The image is clear and well-lit\n'
                    '• The entire document is visible\n'
                    '• Try capturing the image again',
          );
        }
        return;
      }

      // Extract fields from Document AI result
      // Use the safe converter from DocumentAIService to ensure consistent conversion
      final entities = DocumentAIService.safeConvertEntities(
        result['entities'],
      );

      final extractedFirstName =
          (entities['firstName']?.toString() ?? '').trim();
      final extractedMiddleName =
          (entities['middleName']?.toString() ?? '').trim();
      final extractedLastName = (entities['lastName']?.toString() ?? '').trim();
      final extractedFullName = (entities['fullName']?.toString() ?? '').trim();
      final extractedDob = entities['dateOfBirth']?.toString() ?? '';

      // Get user input from RegistrationController
      if (_registrationController == null) {
        // If controller not available, skip comparison and just validate document
        setState(() {
          _isProcessing = false;
          _validationMessage = "✓ ID validated successfully";
          _isValid = true;
        });

        await Future.delayed(const Duration(milliseconds: 800));

        if (mounted) {
          Navigator.pop(context, (frontFile, backFile));
        }
        return;
      }

      // Safely convert personalInfo to avoid type cast errors
      final personalInfoRaw = _registrationController!.userData['personalInfo'];
      final personalInfo = personalInfoRaw != null && personalInfoRaw is Map
          ? Map<String, dynamic>.from(personalInfoRaw)
          : <String, dynamic>{};
      final userFullName = (personalInfo['fullName']?.toString() ?? '').trim();
      final userDobString = personalInfo['dateOfBirth']?.toString() ?? '';

      // Check if user has provided personal info
      if (userFullName.isEmpty || userDobString.isEmpty) {
        // Personal info not available yet - skip comparison, just validate document
        debugPrint('⚠️ Personal info not available for comparison');
        setState(() {
          _isProcessing = false;
          _validationMessage = "✓ ID validated successfully";
          _isValid = true;
        });

        await Future.delayed(const Duration(milliseconds: 800));

        if (mounted) {
          Navigator.pop(context, (frontFile, backFile));
        }
        return;
      }

      // Parse user DOB
      DateTime? userDob;
      if (userDobString.isNotEmpty) {
        try {
          userDob = DateTime.parse(userDobString);
        } catch (e) {
          debugPrint('Error parsing user DOB: $e');
        }
      }

      // Split user full name into parts
      final userNameParts =
          userFullName.split(' ').where((p) => p.isNotEmpty).toList();
      final userFirstName =
          userNameParts.isNotEmpty ? userNameParts.first.trim() : '';
      final userLastName =
          userNameParts.length > 1 ? userNameParts.last.trim() : '';
      final userMiddleName = userNameParts.length > 2
          ? userNameParts.sublist(1, userNameParts.length - 1).join(' ').trim()
          : '';

      debugPrint('=== ID Comparison ===');
      debugPrint('User Input:');
      debugPrint('  First Name: $userFirstName');
      debugPrint('  Middle Name: $userMiddleName');
      debugPrint('  Last Name: $userLastName');
      debugPrint('  Full Name: $userFullName');
      debugPrint('  DOB: $userDob');
      debugPrint('Extracted from ID:');
      debugPrint('  First Name: $extractedFirstName');
      debugPrint('  Middle Name: $extractedMiddleName');
      debugPrint('  Last Name: $extractedLastName');
      debugPrint('  Full Name: $extractedFullName');
      debugPrint('  DOB: $extractedDob');

      // Compare names (case-insensitive, flexible matching)
      final nameMatches = _compareNames(
        userFirstName: userFirstName,
        userMiddleName: userMiddleName,
        userLastName: userLastName,
        extractedFirstName: extractedFirstName,
        extractedMiddleName: extractedMiddleName,
        extractedLastName: extractedLastName,
        extractedFullName: extractedFullName,
      );

      // Compare dates
      final dateMatches = _compareDates(userDob, extractedDob);

      // Check if everything matches
      if (nameMatches && dateMatches) {
        // All matches - proceed
        setState(() {
          _isProcessing = false;
          _validationMessage = "✓ ID verified successfully";
          _isValid = true;
        });

        await Future.delayed(const Duration(milliseconds: 800));

        if (mounted) {
          Navigator.pop(context, (frontFile, backFile));
        }
      } else {
        // Mismatch detected - log details for debugging
        debugPrint('❌ ID information mismatch detected:');
        debugPrint('   Name Match: $nameMatches');
        debugPrint('   Date Match: $dateMatches');
        debugPrint('   User Input:');
        debugPrint('     First: $userFirstName');
        debugPrint('     Middle: $userMiddleName');
        debugPrint('     Last: $userLastName');
        debugPrint(
          '     DOB: ${userDob != null ? _formatDate(userDob) : 'Not provided'}',
        );
        debugPrint('   Extracted from ID:');
        debugPrint('     First: $extractedFirstName');
        debugPrint('     Middle: $extractedMiddleName');
        debugPrint('     Last: $extractedLastName');
        debugPrint('     Full: $extractedFullName');
        debugPrint('     DOB: $extractedDob');

        final mismatches = <String>[];
        if (!nameMatches) {
          mismatches.add(
            'The name on your ID doesn\'t match the name you entered',
          );
        }
        if (!dateMatches) {
          mismatches.add(
            'The date of birth on your ID doesn\'t match what you entered',
          );
        }

        _scannerController.resetToFrontScan();
        setState(() {
          _isProcessing = false;
          _validationMessage = null;
          _isValid = false;
          _frontImage = null;
          _backImage = null;
        });

        if (mounted) {
          _showMismatchDialog(mismatches, {
            'userFirstName': userFirstName,
            'userMiddleName': userMiddleName,
            'userLastName': userLastName,
            'userDob': userDob != null ? _formatDate(userDob) : 'Not provided',
            'extractedFirstName': extractedFirstName,
            'extractedMiddleName': extractedMiddleName,
            'extractedLastName': extractedLastName,
            'extractedDob': extractedDob,
          });
        }
      }
    } catch (e, stackTrace) {
      // Log detailed error information for debugging
      debugPrint('❌ Exception in _validateAndCompare:');
      debugPrint('   Error Type: ${e.runtimeType}');
      debugPrint('   Error Message: $e');
      debugPrint('   Stack Trace:');
      debugPrint('   $stackTrace');

      _scannerController.resetToFrontScan();
      setState(() {
        _isProcessing = false;
        _validationMessage = null;
        _isValid = false;
        _frontImage = null;
        _backImage = null;
      });

      if (mounted) {
        _showErrorDialog(
          'Validation Error',
          'An error occurred while validating your document.\n\n'
              'This may be due to:\n'
              '• Network connectivity issues\n'
              '• Image processing problems\n'
              '• Server temporarily unavailable\n\n'
              'Please try again. If the problem persists, check your internet connection.',
        );
      }
    }
  }

  /// Compare names with flexible matching
  bool _compareNames({
    required String userFirstName,
    required String userMiddleName,
    required String userLastName,
    required String extractedFirstName,
    required String extractedMiddleName,
    required String extractedLastName,
    required String extractedFullName,
  }) {
    // Normalize names (uppercase, remove extra spaces)
    String normalize(String name) =>
        name.toUpperCase().trim().replaceAll(RegExp(r'\s+'), ' ');

    final userFirst = normalize(userFirstName);
    final userMiddle = normalize(userMiddleName);
    final userLast = normalize(userLastName);
    final extractedFirst = normalize(extractedFirstName);
    final extractedMiddle = normalize(extractedMiddleName);
    final extractedLast = normalize(extractedLastName);
    final extractedFull = normalize(extractedFullName);

    // Build user full name for comparison
    String userFull = userFirst;
    if (userMiddle.isNotEmpty) {
      userFull += ' $userMiddle';
    }
    userFull += ' $userLast';
    userFull = normalize(userFull);

    // Strategy 1: Compare individual parts
    bool firstMatches = extractedFirst.isEmpty ||
        userFirst.contains(extractedFirst) ||
        extractedFirst.contains(userFirst);

    bool lastMatches = extractedLast.isEmpty ||
        userLast.contains(extractedLast) ||
        extractedLast.contains(userLast);

    // Middle name is optional, so it matches if:
    // - Both are empty, OR
    // - One is empty and the other matches, OR
    // - Both match
    bool middleMatches = true;
    if (userMiddle.isNotEmpty && extractedMiddle.isNotEmpty) {
      middleMatches = userMiddle.contains(extractedMiddle) ||
          extractedMiddle.contains(userMiddle);
    } else if (userMiddle.isEmpty && extractedMiddle.isNotEmpty) {
      // User didn't provide middle name, but ID has it - check if it's in full name
      middleMatches =
          extractedFull.contains(userFirst) && extractedFull.contains(userLast);
    }

    // Strategy 2: Compare full names
    bool fullNameMatches =
        extractedFull.contains(userFirst) && extractedFull.contains(userLast);

    // Match if first and last match, and either middle matches or full name matches
    return (firstMatches &&
            lastMatches &&
            (middleMatches || fullNameMatches)) ||
        (fullNameMatches && (extractedFirst.isEmpty || firstMatches));
  }

  /// Compare dates with flexible matching
  bool _compareDates(DateTime? userDob, String extractedDob) {
    if (userDob == null || extractedDob.isEmpty) {
      return false;
    }

    try {
      // Try to parse extracted date in various formats
      DateTime? extractedDate;

      // Format 1: "MARCH 09, 2003" or "MARCH 09 2003"
      final monthDayYearPattern = RegExp(
        r'([A-Z]+)\s+(\d{1,2})[, ]?\s*(\d{4})',
        caseSensitive: false,
      );
      final match1 = monthDayYearPattern.firstMatch(extractedDob);
      if (match1 != null) {
        final monthName = match1.group(1)!.toUpperCase();
        final day = int.parse(match1.group(2)!);
        final year = int.parse(match1.group(3)!);

        final monthMap = {
          'JANUARY': 1,
          'FEBRUARY': 2,
          'MARCH': 3,
          'APRIL': 4,
          'MAY': 5,
          'JUNE': 6,
          'JULY': 7,
          'AUGUST': 8,
          'SEPTEMBER': 9,
          'OCTOBER': 10,
          'NOVEMBER': 11,
          'DECEMBER': 12,
        };

        final month = monthMap[monthName] ?? 1;
        extractedDate = DateTime(year, month, day);
      } else {
        // Format 2: "03/09/2003" or "2003/03/09"
        final datePattern = RegExp(r'(\d{1,4})[/\-](\d{1,2})[/\-](\d{2,4})');
        final match2 = datePattern.firstMatch(extractedDob);
        if (match2 != null) {
          final part1 = int.parse(match2.group(1)!);
          final part2 = int.parse(match2.group(2)!);
          final part3 = int.parse(match2.group(3)!);

          // Try MM/DD/YYYY
          if (part1 <= 12 && part3 >= 1900) {
            extractedDate = DateTime(part3, part1, part2);
          }
          // Try YYYY/MM/DD
          else if (part1 >= 1900) {
            extractedDate = DateTime(part1, part2, part3);
          }
        }
      }

      if (extractedDate == null) {
        return false;
      }

      // Compare dates (only year, month, day - ignore time)
      return userDob.year == extractedDate.year &&
          userDob.month == extractedDate.month &&
          userDob.day == extractedDate.day;
    } catch (e) {
      debugPrint('Error comparing dates: $e');
      return false;
    }
  }

  /// Format date for display
  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  /// Show error dialog
  void _showErrorDialog(String title, String message) {
    debugPrint('📱 Showing error dialog: $title');
    debugPrint('   Message: $message');

    showDialog(
      context: context,
      barrierDismissible: false, // Prevent dismissing by tapping outside
      builder: (context) => AlertDialog(
        title: Text(
          title,
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        content: SingleChildScrollView(
          child: Text(message, style: GoogleFonts.poppins()),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              // Ensure validation message is cleared after dialog is dismissed
              if (mounted) {
                setState(() {
                  _validationMessage = null;
                });
              }
            },
            child: Text(
              'OK',
              style: GoogleFonts.poppins(color: const Color(0xFF003B73)),
            ),
          ),
        ],
      ),
    );
  }

  /// Show mismatch dialog with comparison details
  void _showMismatchDialog(
    List<String> mismatches,
    Map<String, String> comparison,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.error_outline, color: Colors.red[700], size: 24),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'ID Information Mismatch',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 18,
                ),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'The information extracted from your ID doesn\'t match what you entered during registration:',
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: Colors.grey[700],
                ),
              ),
              const SizedBox(height: 16),
              ...mismatches.map(
                (mismatch) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      Icon(Icons.close, color: Colors.red[700], size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          mismatch,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Colors.red[700],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Comparison:',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildComparisonRow(
                      'First Name',
                      comparison['userFirstName'] ?? '',
                      comparison['extractedFirstName'] ?? '',
                    ),
                    _buildComparisonRow(
                      'Middle Name',
                      comparison['userMiddleName'] ?? '',
                      comparison['extractedMiddleName'] ?? '',
                    ),
                    _buildComparisonRow(
                      'Last Name',
                      comparison['userLastName'] ?? '',
                      comparison['extractedLastName'] ?? '',
                    ),
                    _buildComparisonRow(
                      'Date of Birth',
                      comparison['userDob'] ?? '',
                      comparison['extractedDob'] ?? '',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue[200]!),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, color: Colors.blue[700], size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Please verify:\n'
                        '• You\'re using the correct ID that matches your registration information\n'
                        '• The ID information is clearly visible and readable\n'
                        '• You entered your information correctly during registration',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.blue[900],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _scannerController.resetToFrontScan();
              setState(() {
                _frontImage = null;
                _backImage = null;
                _validationMessage = null;
                _isValid = null;
                _isProcessing = false;
              });
            },
            child: Text(
              'Try Again',
              style: GoogleFonts.poppins(
                color: const Color(0xFF003B73),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Build comparison row widget
  Widget _buildComparisonRow(
    String label,
    String userValue,
    String extractedValue,
  ) {
    final matches = _normalizeForComparison(userValue) ==
        _normalizeForComparison(extractedValue);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: GoogleFonts.poppins(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      matches ? Icons.check_circle : Icons.cancel,
                      size: 14,
                      color: matches ? Colors.green : Colors.red,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'You: ${userValue.isEmpty ? "Not provided" : userValue}',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: Colors.grey[800],
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 18),
                  child: Text(
                    'ID: ${extractedValue.isEmpty ? "Not found" : extractedValue}',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: Colors.grey[600],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Normalize strings for comparison
  String _normalizeForComparison(String value) {
    return value.toUpperCase().trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  @override
  void dispose() {
    _controller?.dispose();
    if (Get.isRegistered<DocumentScannerController>()) {
      Get.delete<DocumentScannerController>();
    }
    super.dispose();
  }
}

// Custom Painters
class DashedRectanglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final dashWidth = 8;
    final dashSpace = 8;
    final width = size.width;
    final height = size.height;

    // Draw dashed lines
    double startX = 0;
    while (startX < width) {
      canvas.drawLine(Offset(startX, 0), Offset(startX + dashWidth, 0), paint);
      startX += dashWidth + dashSpace;
    }

    startX = 0;
    while (startX < width) {
      canvas.drawLine(
        Offset(startX, height),
        Offset(startX + dashWidth, height),
        paint,
      );
      startX += dashWidth + dashSpace;
    }

    double startY = 0;
    while (startY < height) {
      canvas.drawLine(Offset(0, startY), Offset(0, startY + dashWidth), paint);
      startY += dashWidth + dashSpace;
    }

    startY = 0;
    while (startY < height) {
      canvas.drawLine(
        Offset(width, startY),
        Offset(width, startY + dashWidth),
        paint,
      );
      startY += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

class CornerPainter extends CustomPainter {
  final bool isTop;
  final bool isLeft;
  final Color color;

  CornerPainter({
    required this.isTop,
    required this.isLeft,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;

    final path = Path();
    if (isTop && isLeft) {
      path.moveTo(size.width, 0);
      path.lineTo(0, 0);
      path.lineTo(0, size.height);
    } else if (isTop && !isLeft) {
      path.moveTo(0, 0);
      path.lineTo(size.width, 0);
      path.lineTo(size.width, size.height);
    } else if (!isTop && isLeft) {
      path.moveTo(0, 0);
      path.lineTo(0, size.height);
      path.lineTo(size.width, size.height);
    } else {
      path.moveTo(0, size.height);
      path.lineTo(size.width, size.height);
      path.lineTo(size.width, 0);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
}

// Add this new CustomClipper class at the bottom of the file
class ScanAreaClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final path = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));

    final scanAreaWidth = size.width * 0.9;
    final scanAreaHeight = size.width * 0.65;
    final left = (size.width - scanAreaWidth) / 2;
    final top = (size.height - scanAreaHeight) / 2;

    // Cut out the scanning area
    path.addRect(Rect.fromLTWH(left, top, scanAreaWidth, scanAreaHeight));

    // This is the key change - use evenOdd fill type to make the inner rectangle a cutout
    path.fillType = PathFillType.evenOdd;

    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}
