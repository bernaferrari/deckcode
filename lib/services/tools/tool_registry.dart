import 'dart:async';
import 'dart:convert';

abstract class AgentTool {
  String get name;
  String get description;
  Map<String, dynamic> get parametersSchema;

  Future<String> execute(Map<String, dynamic> arguments);

  Map<String, dynamic> toJson() {
    return {
      "type": "function",
      "function": {
        "name": name,
        "description": description,
        "parameters": parametersSchema,
      },
    };
  }
}

class ToolRegistry {
  final Map<String, AgentTool> _tools = {};

  void register(AgentTool tool) {
    _tools[tool.name] =
        tool; // Normalize to lower case if needed, but tool definition usually strict
  }

  AgentTool? getTool(String name) => _tools[name];

  List<Map<String, dynamic>> get toolsJson =>
      _tools.values.map((t) => t.toJson()).toList();
}
