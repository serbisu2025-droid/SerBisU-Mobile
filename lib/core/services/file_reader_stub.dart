/// Stub for web where dart:io File is not available.
Future<List<int>> readFileAsBytes(dynamic file) async {
  throw UnsupportedError('readFileAsBytes is not supported on web');
}
