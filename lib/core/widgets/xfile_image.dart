import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';

/// Displays an image from XFile. Works on all platforms (web, mobile, desktop).
class XFileImage extends StatelessWidget {
  final XFile file;
  final BoxFit fit;
  final Widget? placeholder;

  const XFileImage({
    super.key,
    required this.file,
    this.fit = BoxFit.cover,
    this.placeholder,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<int>>(
      future: file.readAsBytes(),
      builder: (context, snapshot) {
        if (snapshot.hasData &&
            snapshot.data != null &&
            snapshot.data!.isNotEmpty) {
          return Image.memory(
            snapshot.data! as dynamic,
            fit: fit,
            errorBuilder: (_, __, ___) => placeholder ?? _buildPlaceholder(),
          );
        }
        return placeholder ?? _buildPlaceholder();
      },
    );
  }

  Widget _buildPlaceholder() {
    return Container(
      color: Colors.grey[200],
      child: Center(
        child: Icon(Icons.image, size: 48, color: Colors.grey[400]),
      ),
    );
  }
}
