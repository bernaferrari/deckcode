class UsageStats {
  final int totalUserMessages;
  final int totalAgentMessages;
  final int totalInputTokens; // Estimated
  final int totalOutputTokens; // Estimated
  final DateTime lastUpdated;

  const UsageStats({
    this.totalUserMessages = 0,
    this.totalAgentMessages = 0,
    this.totalInputTokens = 0,
    this.totalOutputTokens = 0,
    required this.lastUpdated,
  });

  UsageStats copyWith({
    int? totalUserMessages,
    int? totalAgentMessages,
    int? totalInputTokens,
    int? totalOutputTokens,
    DateTime? lastUpdated,
  }) {
    return UsageStats(
      totalUserMessages: totalUserMessages ?? this.totalUserMessages,
      totalAgentMessages: totalAgentMessages ?? this.totalAgentMessages,
      totalInputTokens: totalInputTokens ?? this.totalInputTokens,
      totalOutputTokens: totalOutputTokens ?? this.totalOutputTokens,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }

  Map<String, dynamic> toJson() => {
    'totalUserMessages': totalUserMessages,
    'totalAgentMessages': totalAgentMessages,
    'totalInputTokens': totalInputTokens,
    'totalOutputTokens': totalOutputTokens,
    'lastUpdated': lastUpdated.toIso8601String(),
  };

  factory UsageStats.fromJson(Map<String, dynamic> json) {
    return UsageStats(
      totalUserMessages: json['totalUserMessages'] as int? ?? 0,
      totalAgentMessages: json['totalAgentMessages'] as int? ?? 0,
      totalInputTokens: json['totalInputTokens'] as int? ?? 0,
      totalOutputTokens: json['totalOutputTokens'] as int? ?? 0,
      lastUpdated: DateTime.parse(json['lastUpdated'] as String),
    );
  }
}
