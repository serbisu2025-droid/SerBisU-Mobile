import 'dart:convert';
import 'package:http/http.dart' as http;

class AIService {
  static const String _baseUrl = 'YOUR_AI_SERVICE_ENDPOINT';
  static const String _apiKey = 'YOUR_API_KEY';

  Future<String> getResponse(String message) async {
    try {
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'message': message,
          // Add other required parameters based on your AI service
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['response'] as String;
      } else {
        throw Exception('Failed to get AI response');
      }
    } catch (e) {
      return 'Sorry, I encountered an error. Please try again later.';
    }
  }
}
