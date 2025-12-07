import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:dev_cleaner/services/tools/tool_registry.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class LLMService {
  final String _baseUrl = 'https://openrouter.ai/api/v1/chat/completions';
  final ToolRegistry _toolRegistry;
  // Default to a good model
  String model = "google/gemini-pro-1.5"; // or "anthropic/claude-3-5-sonnet"

  String? _apiKey;

  LLMService(this._toolRegistry);

  void setApiKey(String key) {
    _apiKey = key;
  }

  Future<Map<String, dynamic>> sendMessage(
    List<Map<String, dynamic>> messages,
  ) async {
    if (_apiKey == null || _apiKey!.isEmpty) {
      // Try from env
      _apiKey = dotenv.env['OPENROUTER_API_KEY'];
      if (_apiKey == null || _apiKey!.isEmpty) {
        throw Exception(
          "OpenRouter API Key not set. Use `setup key <YOUR_KEY>`.",
        );
      }
    }

    final headers = {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $_apiKey',
      // 'HTTP-Referer': 'https://flowcmd.com', // Optional
      // 'X-Title': 'FlowCmd Agent', // Optional
    };

    final body = {
      "model": model,
      "messages": messages,
      "tools": _toolRegistry.toolsJson,
    };

    try {
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: headers,
        body: jsonEncode(body),
      );

      if (response.statusCode != 200) {
        throw Exception("API Error: ${response.statusCode} - ${response.body}");
      }

      final data = jsonDecode(response.body);
      final choice = data['choices'][0];
      final message = choice['message'];

      return message; // returns content and tool_calls
    } catch (e) {
      throw Exception("Network Error: $e");
    }
  }
}
