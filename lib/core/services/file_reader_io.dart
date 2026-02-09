import 'dart:io';

Future<List<int>> readFileAsBytes(dynamic file) async {
  return (file as File).readAsBytes();
}
