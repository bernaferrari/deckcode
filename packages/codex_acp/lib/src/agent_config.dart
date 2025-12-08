/// Protocol type for agent communication
enum AgentProtocol {
  /// MCP (Model Context Protocol) - uses Content-Length headers
  mcp,

  /// ACP (Agent Client Protocol) - uses newline-delimited JSON
  acp,
}

/// Configuration for an agent
class AgentConfig {
  final String id;
  final String name;
  final String command;
  final List<String> args;
  final bool isKnown;
  final bool isEnabled;
  final String? iconName;
  final AgentProtocol protocol;

  const AgentConfig({
    required this.id,
    required this.name,
    required this.command,
    this.args = const [],
    this.isKnown = false,
    this.isEnabled = true,
    this.iconName,
    this.protocol = AgentProtocol.mcp,
  });

  // Known agents factory constructors
  // These are wrapped by our Dart AgentAdapter which translates to ACP
  static AgentConfig codex() => const AgentConfig(
    id: 'codex',
    name: 'Codex',
    command: 'codex',
    args: [], // Dart adapter handles flags
    isKnown: true,
    isEnabled: false,
    iconName: 'smart_toy',
    protocol: AgentProtocol.acp,
  );

  static AgentConfig claudeCode() => const AgentConfig(
    id: 'claude-code',
    name: 'Claude Code',
    command: 'claude',
    args: [], // Dart adapter handles flags
    isKnown: true,
    isEnabled: false,
    iconName: 'psychology',
    protocol: AgentProtocol.acp,
  );

  static AgentConfig geminiCli() => const AgentConfig(
    id: 'gemini-cli',
    name: 'Gemini CLI',
    command: 'gemini',
    args: [], // Dart adapter handles flags
    isKnown: true,
    isEnabled: false,
    iconName: 'auto_awesome',
    protocol: AgentProtocol.acp,
  );

  static List<AgentConfig> knownAgents() => [
    codex(),
    claudeCode(),
    geminiCli(),
  ];

  AgentConfig copyWith({
    String? name,
    String? command,
    List<String>? args,
    bool? isEnabled,
    String? iconName,
    AgentProtocol? protocol,
  }) {
    return AgentConfig(
      id: id,
      name: name ?? this.name,
      command: command ?? this.command,
      args: args ?? this.args,
      isKnown: isKnown,
      isEnabled: isEnabled ?? this.isEnabled,
      iconName: iconName ?? this.iconName,
      protocol: protocol ?? this.protocol,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'command': command,
    'args': args,
    'isKnown': isKnown,
    'isEnabled': isEnabled,
    'iconName': iconName,
    'protocol': protocol.name,
  };

  factory AgentConfig.fromJson(Map<String, dynamic> json) => AgentConfig(
    id: json['id'] as String,
    name: json['name'] as String,
    command: json['command'] as String,
    args: (json['args'] as List<dynamic>?)?.cast<String>() ?? [],
    isKnown: json['isKnown'] as bool? ?? false,
    isEnabled: json['isEnabled'] as bool? ?? true,
    iconName: json['iconName'] as String?,
    protocol: AgentProtocol.values.firstWhere(
      (p) => p.name == json['protocol'],
      orElse: () => AgentProtocol.mcp,
    ),
  );
}
