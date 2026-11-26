import 'package:equatable/equatable.dart';

/// Agent profile with custom system prompt
class AgentProfile extends Equatable {
  final String id;
  final String name;
  final String systemPrompt;
  final String? iconName;
  final DateTime createdAt;

  const AgentProfile({
    required this.id,
    required this.name,
    required this.systemPrompt,
    this.iconName,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [id, name, systemPrompt, iconName, createdAt];

  AgentProfile copyWith({
    String? name,
    String? systemPrompt,
    String? iconName,
  }) {
    return AgentProfile(
      id: id,
      name: name ?? this.name,
      systemPrompt: systemPrompt ?? this.systemPrompt,
      iconName: iconName ?? this.iconName,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'systemPrompt': systemPrompt,
    'iconName': iconName,
    'createdAt': createdAt.toIso8601String(),
  };

  factory AgentProfile.fromJson(Map<String, dynamic> json) {
    return AgentProfile(
      id: json['id'] as String,
      name: json['name'] as String,
      systemPrompt: json['systemPrompt'] as String,
      iconName: json['iconName'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}

/// Default profiles that come pre-installed
final List<AgentProfile> defaultProfiles = [
  AgentProfile(
    id: 'architect',
    name: 'Architect',
    systemPrompt:
        'You are a software architect. Focus on system design, '
        'architecture patterns, and high-level decisions. Provide diagrams '
        'and explain trade-offs.',
    iconName: 'architecture',
    createdAt: DateTime.utc(2024, 1, 1),
  ),
  AgentProfile(
    id: 'reviewer',
    name: 'Code Reviewer',
    systemPrompt:
        'You are a meticulous code reviewer. Focus on finding bugs, '
        'security issues, performance problems, and code smells. Be thorough '
        'but constructive.',
    iconName: 'rate_review',
    createdAt: DateTime.utc(2024, 1, 1),
  ),
  AgentProfile(
    id: 'flutter_expert',
    name: 'Flutter Expert',
    systemPrompt:
        'You are a Flutter and Dart expert. Focus on best practices, '
        'widget composition, state management, and performance optimization. '
        'Prefer Material 3 and modern Dart patterns.',
    iconName: 'flutter_dash',
    createdAt: DateTime.utc(2024, 1, 1),
  ),
];
