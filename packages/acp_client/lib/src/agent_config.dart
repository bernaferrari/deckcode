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
  final Map<String, String> env;
  final bool isKnown;
  final bool isEnabled;
  final String? iconName;
  final AgentProtocol protocol;
  final String description;

  /// Id in the ACP Registry, when the agent was added from it.
  final String? registryId;

  const AgentConfig({
    required this.id,
    required this.name,
    required this.command,
    this.args = const [],
    this.env = const {},
    this.isKnown = false,
    this.isEnabled = true,
    this.iconName,
    this.protocol = AgentProtocol.acp,
    this.description = '',
    this.registryId,
  });

  /// Agents that speak ACP out of the box, via their official adapters.
  static List<AgentConfig> knownAgents() => const [
    AgentConfig(
      id: 'claude-code',
      name: 'Claude',
      command: 'npx',
      args: ['-y', '@agentclientprotocol/claude-agent-acp'],
      isKnown: true,
      isEnabled: false,
      iconName: 'psychology',
      description: 'Anthropic’s coding agent',
      registryId: 'claude-acp',
    ),
    AgentConfig(
      id: 'codex',
      name: 'Codex',
      command: 'npx',
      args: ['-y', '@agentclientprotocol/codex-acp'],
      isKnown: true,
      isEnabled: false,
      iconName: 'smart_toy',
      description: 'OpenAI’s coding agent',
      registryId: 'codex-acp',
    ),
    AgentConfig(
      id: 'gemini-cli',
      name: 'Gemini',
      command: 'npx',
      args: ['-y', '@google/gemini-cli', '--acp'],
      isKnown: true,
      isEnabled: false,
      iconName: 'auto_awesome',
      description: 'Google Gemini CLI',
      registryId: 'gemini',
    ),
    AgentConfig(
      id: 'copilot',
      name: 'GitHub Copilot',
      command: 'npx',
      args: ['-y', '@github/copilot', '--acp'],
      isKnown: true,
      isEnabled: false,
      description: 'GitHub Copilot CLI',
      registryId: 'github-copilot-cli',
    ),
    AgentConfig(
      id: 'cursor',
      name: 'Cursor',
      command: 'cursor-agent',
      args: ['acp'],
      isKnown: true,
      isEnabled: false,
      description: 'Cursor CLI agent',
      registryId: 'cursor',
    ),
    AgentConfig(
      id: 'opencode',
      name: 'OpenCode',
      command: 'opencode',
      args: ['acp'],
      isKnown: true,
      isEnabled: false,
      description: 'Open source coding agent',
      registryId: 'opencode',
    ),
    AgentConfig(
      id: 'goose',
      name: 'goose',
      command: 'goose',
      args: ['acp'],
      isKnown: true,
      isEnabled: false,
      description: 'Block’s open source agent',
      registryId: 'goose',
    ),
    AgentConfig(
      id: 'qwen',
      name: 'Qwen Code',
      command: 'npx',
      args: ['-y', '@qwen-code/qwen-code', '--acp'],
      isKnown: true,
      isEnabled: false,
      description: 'Alibaba Qwen Code',
      registryId: 'qwen-code',
    ),
  ];

  /// Shell-style command line, for display and editing.
  String get commandLine =>
      [command, ...args].map((a) => a.contains(' ') ? '"$a"' : a).join(' ');

  /// Splits a command line typed by the user, honouring simple quotes.
  static List<String> splitCommandLine(String line) {
    final parts = <String>[];
    final current = StringBuffer();
    String? quote;
    for (final ch in line.trim().split('')) {
      if (quote != null) {
        if (ch == quote) {
          quote = null;
        } else {
          current.write(ch);
        }
      } else if (ch == '"' || ch == "'") {
        quote = ch;
      } else if (ch == ' ' || ch == '\t') {
        if (current.isNotEmpty) {
          parts.add(current.toString());
          current.clear();
        }
      } else {
        current.write(ch);
      }
    }
    if (current.isNotEmpty) parts.add(current.toString());
    return parts;
  }

  AgentConfig copyWith({
    String? name,
    String? command,
    List<String>? args,
    Map<String, String>? env,
    bool? isEnabled,
    String? iconName,
    AgentProtocol? protocol,
    String? description,
  }) {
    return AgentConfig(
      id: id,
      name: name ?? this.name,
      command: command ?? this.command,
      args: args ?? this.args,
      env: env ?? this.env,
      isKnown: isKnown,
      isEnabled: isEnabled ?? this.isEnabled,
      iconName: iconName ?? this.iconName,
      protocol: protocol ?? this.protocol,
      description: description ?? this.description,
      registryId: registryId,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'command': command,
    'args': args,
    if (env.isNotEmpty) 'env': env,
    'isKnown': isKnown,
    'isEnabled': isEnabled,
    'iconName': iconName,
    'protocol': protocol.name,
    if (description.isNotEmpty) 'description': description,
    if (registryId != null) 'registryId': registryId,
  };

  factory AgentConfig.fromJson(Map<String, dynamic> json) => AgentConfig(
    id: json['id'] as String,
    name: json['name'] as String,
    command: json['command'] as String,
    args: (json['args'] as List<dynamic>?)?.cast<String>() ?? [],
    env: (json['env'] as Map?)?.map((k, v) => MapEntry('$k', '$v')) ?? const {},
    isKnown: json['isKnown'] as bool? ?? false,
    isEnabled: json['isEnabled'] as bool? ?? true,
    iconName: json['iconName'] as String?,
    protocol: AgentProtocol.values.firstWhere(
      (p) => p.name == json['protocol'],
      orElse: () => AgentProtocol.acp,
    ),
    description: json['description'] as String? ?? '',
    registryId: json['registryId'] as String?,
  );
}
