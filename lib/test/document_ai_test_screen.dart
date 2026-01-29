import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:get/get.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/document_ai_service.dart';

/// Temporary test screen for Document AI functionality
/// This screen allows you to test Philippine ID scanning and see extracted data
class DocumentAITestScreen extends StatefulWidget {
  const DocumentAITestScreen({super.key});

  @override
  State<DocumentAITestScreen> createState() => _DocumentAITestScreenState();
}

class _DocumentAITestScreenState extends State<DocumentAITestScreen> {
  final DocumentAIService _documentAI = DocumentAIService();
  final ImagePicker _picker = ImagePicker();
  
  File? _selectedImage;
  Map<String, dynamic>? _result;
  bool _isProcessing = false;
  String? _error;

  /// Pick image from gallery
  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          _selectedImage = File(image.path);
          _result = null;
          _error = null;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Failed to pick image: $e';
      });
    }
  }

  /// Take photo with camera
  Future<void> _takePhoto() async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );

      if (photo != null) {
        setState(() {
          _selectedImage = File(photo.path);
          _result = null;
          _error = null;
        });
      }
    } catch (e) {
      setState(() {
        _error = 'Failed to take photo: $e';
      });
    }
  }

  /// Process the selected image with Document AI
  Future<void> _processDocument() async {
    if (_selectedImage == null) return;

    // Check authentication first
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      Get.snackbar(
        'Authentication Required',
        'Please sign in to use Document AI',
        backgroundColor: Colors.orange,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 5),
      );
      
      // Try to sign in automatically
      try {
        debugPrint('🔐 Attempting to sign in anonymously...');
        await FirebaseAuth.instance.signInAnonymously();
        debugPrint('✅ Signed in successfully');
        
        // Wait a moment for auth state to propagate
        await Future.delayed(const Duration(milliseconds: 500));
        
        // Retry processing
        _processDocument();
        return;
      } catch (authError) {
        debugPrint('❌ Auto sign-in failed: $authError');
        setState(() {
          _error = 'Authentication failed: $authError';
        });
        return;
      }
    }

    debugPrint('🔐 Authenticated user: ${user.uid}');
    debugPrint('📄 Processing document...');

    setState(() {
      _isProcessing = true;
      _error = null;
      _result = null;
    });

    try {
      final result = await _documentAI.processPhilippineID(_selectedImage!);
      
      debugPrint('✅ Document processed successfully');
      debugPrint('📊 Confidence: ${result['confidence']}');
      debugPrint('📋 Entities: ${result['entities']}');
      
      setState(() {
        _result = result;
        _isProcessing = false;
      });

      // Show success/failure snackbar
      if (_documentAI.isValid(result)) {
        Get.snackbar(
          'Success',
          'Document processed successfully!',
          backgroundColor: Colors.green,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
        );
      } else {
        Get.snackbar(
          'Low Confidence',
          'Document processed but confidence is below 70%',
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      debugPrint('Document processing error: $e');
      
      String errorMessage = e.toString();
      
      // Provide more helpful error messages
      if (errorMessage.contains('unauthenticated') || errorMessage.contains('UNAUTHENTICATED')) {
        errorMessage = 'Authentication error. Please restart the app and try again.';
      } else if (errorMessage.contains('deadline-exceeded') || errorMessage.contains('timeout')) {
        errorMessage = 'Request timeout. The image may be too large or network is slow.';
      } else if (errorMessage.contains('not-found')) {
        errorMessage = 'Cloud Function not found. Make sure it is deployed.';
      }
      
      setState(() {
        _error = errorMessage;
        _isProcessing = false;
      });

      Get.snackbar(
        'Error',
        errorMessage,
        backgroundColor: Colors.red,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 5),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Document AI Test'),
        backgroundColor: Colors.blue,
        actions: [
          // Auth status indicator
          StreamBuilder<User?>(
            stream: FirebaseAuth.instance.authStateChanges(),
            builder: (context, snapshot) {
              final isAuthenticated = snapshot.data != null;
              return Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Row(
                    children: [
                      Icon(
                        isAuthenticated ? Icons.check_circle : Icons.warning,
                        color: isAuthenticated ? Colors.green : Colors.orange,
                        size: 20,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isAuthenticated ? 'Authenticated' : 'Not Authenticated',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Auth status card
            _buildAuthStatus(),
            const SizedBox(height: 16),

            // Instructions
            _buildInstructions(),
            const SizedBox(height: 20),

            // Image selection buttons
            _buildImageSelectionButtons(),
            const SizedBox(height: 20),

            // Selected image preview
            if (_selectedImage != null) _buildImagePreview(),

            // Process button
            if (_selectedImage != null && !_isProcessing)
              _buildProcessButton(),

            // Loading indicator
            if (_isProcessing) _buildLoadingIndicator(),

            // Error display
            if (_error != null) _buildErrorDisplay(),

            // Results display
            if (_result != null) _buildResultsDisplay(),
          ],
        ),
      ),
    );
  }

  Widget _buildAuthStatus() {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        final user = snapshot.data;
        final isAuthenticated = user != null;

        return Card(
          color: isAuthenticated ? Colors.green.shade50 : Colors.orange.shade50,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      isAuthenticated ? Icons.check_circle : Icons.warning,
                      color: isAuthenticated ? Colors.green.shade700 : Colors.orange.shade700,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        isAuthenticated 
                          ? 'Authentication: Active' 
                          : 'Authentication: Required',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: isAuthenticated ? Colors.green.shade700 : Colors.orange.shade700,
                        ),
                      ),
                    ),
                    if (!isAuthenticated)
                      ElevatedButton.icon(
                        onPressed: () async {
                          try {
                            await FirebaseAuth.instance.signInAnonymously();
                            Get.snackbar(
                              'Success',
                              'Signed in successfully',
                              backgroundColor: Colors.green,
                              colorText: Colors.white,
                            );
                          } catch (e) {
                            Get.snackbar(
                              'Error',
                              'Failed to sign in: $e',
                              backgroundColor: Colors.red,
                              colorText: Colors.white,
                            );
                          }
                        },
                        icon: const Icon(Icons.login, size: 16),
                        label: const Text('Sign In', style: TextStyle(fontSize: 12)),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        ),
                      ),
                  ],
                ),
                if (user != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'User ID: ${user.uid}',
                    style: const TextStyle(fontSize: 12, fontFamily: 'monospace'),
                  ),
                  Text(
                    'Anonymous: ${user.isAnonymous}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
                if (!isAuthenticated) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'You must be authenticated to use Document AI Cloud Function.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildInstructions() {
    return Card(
      color: Colors.blue.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.info_outline, color: Colors.blue.shade700),
                const SizedBox(width: 8),
                Text(
                  'Test Instructions',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              '1. Upload or take a photo of Philippine National ID or Driver\'s License\n'
              '2. Tap "Process Document" to extract data\n'
              '3. View extracted fields below\n'
              '4. Check confidence scores',
              style: TextStyle(fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildImageSelectionButtons() {
    return Row(
      children: [
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _pickImage,
            icon: const Icon(Icons.photo_library),
            label: const Text('Gallery'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.all(16),
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton.icon(
            onPressed: _takePhoto,
            icon: const Icon(Icons.camera_alt),
            label: const Text('Camera'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.all(16),
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildImagePreview() {
    return Card(
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Selected Image',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              _selectedImage!,
              height: 300,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _buildProcessButton() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: ElevatedButton.icon(
        onPressed: _processDocument,
        icon: const Icon(Icons.document_scanner, size: 28),
        label: const Text(
          'Process Document',
          style: TextStyle(fontSize: 18),
        ),
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.all(20),
          backgroundColor: Colors.deepPurple,
          foregroundColor: Colors.white,
        ),
      ),
    );
  }

  Widget _buildLoadingIndicator() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Processing document...\nThis may take 3-5 seconds',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorDisplay() {
    return Card(
      color: Colors.red.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline, color: Colors.red.shade700),
                const SizedBox(width: 8),
                Text(
                  'Error',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.red.shade700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              style: const TextStyle(fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsDisplay() {
    final success = _result!['success'] == true;
    // Convert confidence safely - JSON numbers can be int or double
    final confidenceValue = _result!['confidence'];
    final confidence = confidenceValue == null 
        ? 0.0 
        : (confidenceValue is int 
            ? confidenceValue.toDouble() 
            : (confidenceValue is double 
                ? confidenceValue 
                : (double.tryParse(confidenceValue.toString()) ?? 0.0)));
    
    // Convert entities map safely - Firebase returns _Map<Object?, Object?>
    // Ensure proper type conversion even if service already converted it
    Map<String, dynamic>? entities;
    final rawEntities = _result!['entities'];
    if (rawEntities != null) {
      if (rawEntities is Map<String, dynamic>) {
        // Already properly typed
        entities = rawEntities;
      } else if (rawEntities is Map) {
        // Convert from _Map<Object?, Object?> to Map<String, dynamic>
        entities = Map<String, dynamic>.from(
          rawEntities.map((key, value) => MapEntry(key.toString(), value))
        );
      }
    }
    
    final rawText = _result!['text'] as String?;
    final documentType = _result!['documentType'] as String?;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Overall status card
        Card(
          color: success ? Colors.green.shade50 : Colors.red.shade50,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      success ? Icons.check_circle : Icons.cancel,
                      color: success ? Colors.green.shade700 : Colors.red.shade700,
                      size: 32,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            success ? 'Processing Successful' : 'Processing Failed',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: success ? Colors.green.shade700 : Colors.red.shade700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Confidence: ${(confidence * 100).toStringAsFixed(1)}%',
                            style: TextStyle(
                              fontSize: 16,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (documentType != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Document Type: $documentType',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Extracted fields
        if (entities != null && entities.isNotEmpty) ...[
          _buildSectionTitle('Extracted Fields'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: entities.entries
                    .where((e) => e.value != null && e.value.toString().isNotEmpty)
                    .map((entry) => _buildFieldRow(entry.key, entry.value.toString()))
                    .toList(),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),

        // Raw OCR text (collapsible)
        if (rawText != null && rawText.isNotEmpty) ...[
          _buildSectionTitle('Raw OCR Text'),
          Card(
            child: ExpansionTile(
              title: Text(
                'Show raw text (${rawText.length} characters)',
                style: const TextStyle(fontSize: 14),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      rawText,
                      style: const TextStyle(
                        fontSize: 12,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 20),

        // Test another document button
        ElevatedButton.icon(
          onPressed: () {
            setState(() {
              _selectedImage = null;
              _result = null;
              _error = null;
            });
          },
          icon: const Icon(Icons.refresh),
          label: const Text('Test Another Document'),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.all(16),
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildFieldRow(String fieldName, String value) {
    // Convert camelCase to Title Case
    final displayName = fieldName
        .replaceAllMapped(
          RegExp(r'([A-Z])'),
          (match) => ' ${match.group(1)}',
        )
        .trim()
        .split(' ')
        .map((word) => word.isEmpty ? '' : word[0].toUpperCase() + word.substring(1))
        .join(' ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            displayName,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Divider(height: 16),
        ],
      ),
    );
  }
}
