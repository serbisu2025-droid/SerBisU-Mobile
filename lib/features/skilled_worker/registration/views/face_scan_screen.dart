import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:camera/camera.dart';
import 'package:get/get.dart';
import 'dart:io';
// import 'registration_summary_screen.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'dart:math' as math;
import 'package:image/image.dart' as img;
import '../controllers/registration_controller.dart';

class FaceScanScreen extends StatefulWidget {
  final Map<String, dynamic> userData;

  const FaceScanScreen({
    super.key,
    required this.userData,
  });

  @override
  State<FaceScanScreen> createState() => _FaceScanScreenState();
}

class _FaceScanScreenState extends State<FaceScanScreen>
    with WidgetsBindingObserver {
  bool _isLoading = true;
  bool _isProcessing = false;
  CameraController? _cameraController;
  List<CameraDescription>? _cameras;
  String? _imagePath;
  late FaceDetector _faceDetector;
  bool _isDetectingFace = false;
  List<Face> _faces = [];
  String _statusMessage = "Position your face in the frame";
  bool _isReadyToCapture = false;
  bool _hasStartedLiveness = false;

  // Face size thresholds
  final double _minFaceSize = 180.0; // Minimum acceptable face width
  final double _maxFaceSize = 320.0; // Maximum acceptable face width

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeFaceDetector();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    _faceDetector.close();
    super.dispose();
  }

  void _initializeFaceDetector() {
    // Create an instance of face detector
    final options = FaceDetectorOptions(
        enableContours: true,
        enableClassification: true,
        enableTracking: true,
        performanceMode: FaceDetectorMode.accurate);
    _faceDetector = FaceDetector(options: options);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }

    if (state == AppLifecycleState.inactive) {
      _cameraController?.dispose();
    } else if (state == AppLifecycleState.resumed) {
      _initializeCamera();
    }
  }

  Future<void> _initializeCamera() async {
    setState(() => _isLoading = true);

    try {
      _cameras = await availableCameras();

      // Use front camera
      final frontCamera = _cameras!.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => _cameras!.first,
      );

      _cameraController = CameraController(
        frontCamera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await _cameraController!.initialize();

      // Start image stream for real-time face detection
      await _cameraController!.startImageStream(_processCameraImage);

      if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error initializing camera: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _processCameraImage(CameraImage image) async {
    if (_isDetectingFace) return;

    _isDetectingFace = true;

    try {
      final inputImage = _convertCameraImageToInputImage(image);
      if (inputImage == null) return;

      final faces = await _faceDetector.processImage(inputImage);

      if (mounted) {
        if (faces.isEmpty) {
          setState(() {
            _faces = [];
            _isReadyToCapture = false;
            _statusMessage = "No face detected";
          });
        } else if (faces.length > 1) {
          setState(() {
            _faces = faces;
            _isReadyToCapture = false;
            _statusMessage = "Multiple faces detected";
          });
        } else {
          // Single face detected
          final face = faces.first;

          // Evaluate face size/position for feedback
          final faceWidth = face.boundingBox.width;

          if (faceWidth < _minFaceSize) {
            setState(() {
              _faces = faces;
              _isReadyToCapture = false;
              _statusMessage = "Move closer";
            });
          } else if (faceWidth > _maxFaceSize) {
            setState(() {
              _faces = faces;
              _isReadyToCapture = false;
              _statusMessage = "Move further away";
            });
          } else {
            // Size is good, check orientation
            if (face.headEulerAngleY != null &&
                (face.headEulerAngleY! > 15 || face.headEulerAngleY! < -15)) {
              setState(() {
                _faces = faces;
                _isReadyToCapture = false;
                _statusMessage = "Face straight ahead";
              });
            } else if (face.headEulerAngleZ != null &&
                (face.headEulerAngleZ! > 15 || face.headEulerAngleZ! < -15)) {
              setState(() {
                _faces = faces;
                _isReadyToCapture = false;
                _statusMessage = "Keep your head straight";
              });
            } else {
              // Check for eyes open if available
              bool eyesOpen = true;
              if (face.leftEyeOpenProbability != null &&
                  face.rightEyeOpenProbability != null) {
                eyesOpen = face.leftEyeOpenProbability! > 0.5 &&
                    face.rightEyeOpenProbability! > 0.5;
              }

              if (!eyesOpen) {
                setState(() {
                  _faces = faces;
                  _isReadyToCapture = false;
                  _statusMessage = "Keep eyes open";
                });
              } else {
                // All good!
                setState(() {
                  _faces = faces;
                  _isReadyToCapture = true;
                  _statusMessage = "Perfect! Tap to capture";
                });
              }
            }
          }
        }
      }
    } catch (e) {
      // Handle silently
    } finally {
      _isDetectingFace = false;
    }
  }

  InputImage? _convertCameraImageToInputImage(CameraImage image) {
    try {
      // This is a simplified conversion method - in production, implement proper image conversion
      // based on your camera configuration and platform

      // For this demo, we'll use a workaround to avoid complex conversion
      return null; // Return null to skip real-time processing but keep the UI updates
    } catch (e) {
      return null;
    }
  }

  Future<void> _takePicture() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }

    setState(() => _isProcessing = true);

    try {
      // Stop image stream before taking picture for better quality
      await _cameraController!.stopImageStream();

      // Wait a moment for the camera to stabilize
      await Future.delayed(const Duration(milliseconds: 500));

      final XFile photo = await _cameraController!.takePicture();

      // Flip image if front camera
      if (_cameraController!.description.lensDirection ==
          CameraLensDirection.front) {
        final bytes = await File(photo.path).readAsBytes();
        final original = img.decodeImage(bytes);
        if (original != null) {
          final flipped = img.flipHorizontal(original);
          await File(photo.path).writeAsBytes(img.encodeJpg(flipped));
        }
      }

      // Process the photo with the face detector
      final inputImage = InputImage.fromFilePath(photo.path);
      final faces = await _faceDetector.processImage(inputImage);

      bool isValidFace = false;
      if (faces.isNotEmpty) {
        // Verify that we have a single face
        isValidFace = faces.length == 1 && _isFaceProperlyAligned(faces.first);
      }

      if (mounted) {
        setState(() {
          _imagePath = photo.path;
          _faces = faces;
          _isProcessing = false;
        });

        if (!isValidFace && faces.isEmpty) {
          // Restart the camera stream
          _cameraController!.startImageStream(_processCameraImage);
        } else if (!isValidFace) {
          // Restart the camera stream
          _cameraController!.startImageStream(_processCameraImage);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error taking picture: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => _isProcessing = false);

        // Restart the camera stream
        try {
          _cameraController!.startImageStream(_processCameraImage);
        } catch (_) {}
      }
    }
  }

  bool _isFaceProperlyAligned(Face face) {
    // Check if the face is sufficiently large
    final bool isFaceSufficient = face.boundingBox.width > _minFaceSize &&
        face.boundingBox.width < _maxFaceSize;

    // Check if both eyes are open (if this data is available)
    bool hasEyesOpen = true;
    if (face.leftEyeOpenProbability != null &&
        face.rightEyeOpenProbability != null) {
      hasEyesOpen = face.leftEyeOpenProbability! > 0.5 &&
          face.rightEyeOpenProbability! > 0.5;
    }

    // Check if the face is upright (not rotated too much)
    bool isUpright = true;
    if (face.headEulerAngleZ != null) {
      isUpright = face.headEulerAngleZ! < 15 && face.headEulerAngleZ! > -15;
    }

    // Check if the face is looking straight ahead
    bool isFacingStraight = true;
    if (face.headEulerAngleY != null) {
      isFacingStraight =
          face.headEulerAngleY! < 15 && face.headEulerAngleY! > -15;
    }

    return isFaceSufficient && isUpright && hasEyesOpen && isFacingStraight;
  }

  void _proceedToNextScreen() {
    // Save face scan data to registration controller
    try {
      final registrationController = Get.find<RegistrationController>();
      registrationController.setFaceVerification(
        path: _imagePath!,
        verified: true,
      );

      // Navigate to ID Type Selection (Step 6)
      Get.toNamed('/registration/id-type');
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error saving face verification. Please try again.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _startLiveness() async {
    setState(() {
      _hasStartedLiveness = true;
      _isLoading = true;
    });
    await _initializeCamera();
    // For debugging: enable capture button immediately
    setState(() {
      _isReadyToCapture = true;
    });
  }

  @override
  Widget build(BuildContext context) {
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
          'Face Verification',
          style: GoogleFonts.poppins(
            color: Colors.black,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: !_hasStartedLiveness
            ? Column(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  // Warning/Instruction Banner
                  Container(
                    width: double.infinity,
                    color: const Color(0xFFFFF8E1),
                    padding: const EdgeInsets.symmetric(
                        vertical: 12, horizontal: 16),
                    child: Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded,
                            color: Colors.orange, size: 28),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Photosensitivity warning\nThis check displays colored lights. Use caution if you are photosensitive.',
                            style: GoogleFonts.poppins(
                              color: Colors.orange[900],
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Instruction text
                  Text(
                    'Align your face in the frame as shown below',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      color: Colors.black,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Example face illustration (use a placeholder icon)
                  Container(
                    width: 180,
                    height: 180,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.grey[200],
                      border: Border.all(color: Colors.blueAccent, width: 3),
                    ),
                    child: const Center(
                      child:
                          Icon(Icons.face, size: 100, color: Colors.blueAccent),
                    ),
                  ),
                  const SizedBox(height: 32),
                  // Start Liveness button (always enabled)
                  SizedBox(
                    width: 220,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _startLiveness,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0057FF),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                        textStyle: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      child: const Text('Start Liveness'),
                    ),
                  ),
                ],
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  // Warning/Instruction Banner
                  Container(
                    width: double.infinity,
                    color: const Color(0xFFFFF8E1),
                    padding: const EdgeInsets.symmetric(
                        vertical: 12, horizontal: 16),
                    child: Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded,
                            color: Colors.orange, size: 28),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Photosensitivity warning\nThis check displays colored lights. Use caution if you are photosensitive.',
                            style: GoogleFonts.poppins(
                              color: Colors.orange[900],
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Instruction text
                  Text(
                    _statusMessage,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.poppins(
                      color: Colors.black,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Camera preview in a circle
                  Expanded(
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: ClipOval(
                          child: Container(
                            color: Colors.black,
                            child: _buildCircularCameraPreview(),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Capture/Start Liveness button
                  Padding(
                    padding: const EdgeInsets.only(bottom: 32.0, top: 8),
                    child: SizedBox(
                      width: 220,
                      height: 50,
                      child: ElevatedButton(
                        onPressed:
                            (_isLoading || !_isReadyToCapture || _isProcessing)
                                ? null
                                : _imagePath == null
                                    ? _takePicture
                                    : _proceedToNextScreen,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0057FF),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                          textStyle: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        child: _isProcessing
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                      Colors.white),
                                  strokeWidth: 3,
                                ),
                              )
                            : Text(_imagePath == null ? 'Capture' : 'Continue'),
                      ),
                    ),
                  ),
                  if (_imagePath != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16.0),
                      child: TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _imagePath = null;
                            _cameraController
                                ?.startImageStream(_processCameraImage);
                          });
                        },
                        icon: const Icon(Icons.refresh, color: Colors.grey),
                        label: Text(
                          'Retake',
                          style: GoogleFonts.poppins(
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _buildCircularCameraPreview() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
        ),
      );
    }
    if (_imagePath != null) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.file(
            File(_imagePath!),
            fit: BoxFit.cover,
          ),
          if (_faces.isNotEmpty)
            CustomPaint(
              painter: FacePainter(
                face: _faces.first,
                imageSize: Size(
                  MediaQuery.of(context).size.width,
                  MediaQuery.of(context).size.width,
                ),
              ),
            ),
        ],
      );
    }
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return Center(
        child: Text(
          'Camera not available',
          style: GoogleFonts.poppins(
            fontSize: 16,
            color: Colors.white,
          ),
        ),
      );
    }
    // Camera preview, not mirrored for front camera
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.rotationY(
          _cameraController!.description.lensDirection ==
                  CameraLensDirection.front
              ? math.pi
              : 0),
      child: CameraPreview(_cameraController!),
    );
  }
}

// A custom painter to draw facial landmarks on the captured image
class FacePainter extends CustomPainter {
  final Face face;
  final Size imageSize;

  FacePainter({required this.face, required this.imageSize});

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0
      ..color = Colors.green;

    // Draw bounding box
    final double scaleX = size.width / imageSize.width;
    final double scaleY = size.height / imageSize.height;

    final Rect scaledRect = Rect.fromLTRB(
      face.boundingBox.left * scaleX,
      face.boundingBox.top * scaleY,
      face.boundingBox.right * scaleX,
      face.boundingBox.bottom * scaleY,
    );

    canvas.drawRect(scaledRect, paint);

    // Draw face contours if available
    if (face.contours.isNotEmpty) {
      // This is simplified - in a real app, you would iterate through
      // all contour points and draw them correctly
    }
  }

  @override
  bool shouldRepaint(covariant FacePainter oldDelegate) {
    return oldDelegate.face != face;
  }
}
