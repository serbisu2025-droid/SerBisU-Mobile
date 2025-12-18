import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get_x/get.dart';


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
  bool _isScanningFront = true;
  XFile? _frontImage;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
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
                const CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF003B73)),
                ),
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

  Widget _buildScanOverlay() {
    return Stack(
      children: [
        // Dark overlay with cutout for scanning area
        ClipPath(
          clipper: ScanAreaClipper(),
          child: Container(color: Colors.black.withValues(alpha: 0.7)),
        ),

        // Header text
        Positioned(
          top: MediaQuery.of(context).padding.top + 60,
          left: 24,
          right: 24,
          child: Column(
            children: [
              Text(
                _isScanningFront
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
                style: GoogleFonts.poppins(
                  color: Colors.white70,
                  fontSize: 16,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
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
      Positioned(
        top: 0,
        left: 0,
        child: _buildCorner(true, true),
      ),
      Positioned(
        top: 0,
        right: 0,
        child: _buildCorner(true, false),
      ),
      Positioned(
        bottom: 0,
        left: 0,
        child: _buildCorner(false, true),
      ),
      Positioned(
        bottom: 0,
        right: 0,
        child: _buildCorner(false, false),
      ),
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

  @override
  Widget build(BuildContext context) {
    if (!_isCameraInitialized) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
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
          onPressed: () => Get.back(),
        ),
        title: Text(
          _isScanningFront ? 'Scan Front Side' : 'Scan Back Side',
          style: GoogleFonts.poppins(),
        ),
      ),
      body: Stack(
        children: [
          if (_controller != null) CameraPreview(_controller!),

          // Scanning overlay
          _buildScanOverlay(),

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
        _validationMessage = "Processing...";
      });

      final XFile file = await _controller!.takePicture();
      debugPrint('Picture taken: ${file.path}');

      if (_isScanningFront) {
        // Store front image
        _frontImage = file;
        setState(() {
          _isProcessing = false;
          _validationMessage = null;
          _isValid = true;
        });

        if (!widget.requiresBackScan) {
          if (mounted) {
            Get.back(result: (file, null));
          }
        } else {
          setState(() {
            _isScanningFront = false;
            _validationMessage = null;
            _isValid = null;
            _isProcessing = false;
          });
        }
      } else {
        // Back image captured
        if (_frontImage != null) {
          setState(() {
            _isProcessing = false;
            _validationMessage = null;
            _isValid = true;
          });

          if (mounted) {
            // Return both front and back images
            Get.back(result: (_frontImage!, file));
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error taking picture: $e')),
        );
        setState(() {
          _isProcessing = false;
          _validationMessage = "Failed to capture image. Please try again.";
          _isValid = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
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
      canvas.drawLine(
        Offset(startX, 0),
        Offset(startX + dashWidth, 0),
        paint,
      );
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
      canvas.drawLine(
        Offset(0, startY),
        Offset(0, startY + dashWidth),
        paint,
      );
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
    path.addRect(Rect.fromLTWH(
      left,
      top,
      scanAreaWidth,
      scanAreaHeight,
    ));

    // This is the key change - use evenOdd fill type to make the inner rectangle a cutout
    path.fillType = PathFillType.evenOdd;

    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}
