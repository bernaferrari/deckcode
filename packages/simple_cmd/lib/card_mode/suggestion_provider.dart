import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:simple_cmd/card_mode/card_deck.dart';

part 'suggestion_provider.g.dart';

/// A suggested card with context for why it was suggested
class CardSuggestion {
  final PromptCard card;
  final String reason;
  final double confidence; // 0-1 score for how confident the suggestion is

  const CardSuggestion({
    required this.card,
    required this.reason,
    this.confidence = 0.8,
  });
}

/// State for card suggestions
class SuggestionState {
  final List<CardSuggestion> suggestions;
  final String? lastUserPrompt;
  final String? lastAgentResponse;
  final bool isAnalyzing;

  const SuggestionState({
    this.suggestions = const [],
    this.lastUserPrompt,
    this.lastAgentResponse,
    this.isAnalyzing = false,
  });

  SuggestionState copyWith({
    List<CardSuggestion>? suggestions,
    String? lastUserPrompt,
    String? lastAgentResponse,
    bool? isAnalyzing,
  }) {
    return SuggestionState(
      suggestions: suggestions ?? this.suggestions,
      lastUserPrompt: lastUserPrompt ?? this.lastUserPrompt,
      lastAgentResponse: lastAgentResponse ?? this.lastAgentResponse,
      isAnalyzing: isAnalyzing ?? this.isAnalyzing,
    );
  }
}

@riverpod
class CardSuggestions extends _$CardSuggestions {
  @override
  SuggestionState build() {
    return const SuggestionState();
  }

  /// Generate smart suggestions based on context
  /// This is a local heuristic-based approach - can be replaced with LLM call
  void generateSuggestions({
    required String userPrompt,
    required String agentResponse,
  }) {
    state = state.copyWith(
      lastUserPrompt: userPrompt,
      lastAgentResponse: agentResponse,
      isAnalyzing: true,
    );

    final suggestions = <CardSuggestion>[];

    // Always add "Do it again" as first suggestion
    suggestions.add(
      CardSuggestion(
        card: PromptCard.repeat(
          lastPrompt: userPrompt,
          variation: RepeatVariation.same,
        ),
        reason: 'Run the same prompt again',
        confidence: 1.0,
      ),
    );

    // Analyze response to suggest next actions
    final lowerResponse = agentResponse.toLowerCase();
    final lowerPrompt = userPrompt.toLowerCase();

    // If response mentions code changes, suggest tests
    if (lowerResponse.contains('fixed') ||
        lowerResponse.contains('updated') ||
        lowerResponse.contains('changed') ||
        lowerResponse.contains('modified')) {
      suggestions.add(
        CardSuggestion(
          card: PromptCard.suggested(
            action: 'Add Tests',
            reason: 'Code was modified',
            prompt:
                'Please add unit tests to verify these changes work correctly.',
            emoji: '🧪',
          ),
          reason: 'Code was modified, verify with tests',
          confidence: 0.85,
        ),
      );
    }

    // If response seems incomplete or truncated
    if (lowerResponse.endsWith('...') ||
        agentResponse.length > 3000 ||
        lowerResponse.contains('continued') ||
        lowerResponse.contains('i can continue')) {
      suggestions.add(
        CardSuggestion(
          card: PromptCard.repeat(
            lastPrompt: userPrompt,
            variation: RepeatVariation.deeper,
          ),
          reason: 'Response may be incomplete',
          confidence: 0.9,
        ),
      );
    }

    // If user asked for review, suggest fixes
    if (lowerPrompt.contains('review') || lowerPrompt.contains('check')) {
      suggestions.add(
        CardSuggestion(
          card: PromptCard.suggested(
            action: 'Fix Issues',
            reason: 'Apply review suggestions',
            prompt: 'Please fix all the issues you identified in the review.',
            emoji: '🔧',
          ),
          reason: 'Apply the review findings',
          confidence: 0.8,
        ),
      );
    }

    // If there's error or bug mention, suggest debugging
    if (lowerResponse.contains('error') ||
        lowerResponse.contains('bug') ||
        lowerResponse.contains('issue') ||
        lowerResponse.contains('problem')) {
      suggestions.add(
        CardSuggestion(
          card: PromptCard.suggested(
            action: 'Debug',
            reason: 'Issues detected',
            prompt: 'Please investigate and fix the issues mentioned above.',
            emoji: '🐛',
          ),
          reason: 'Issues were identified',
          confidence: 0.85,
        ),
      );
    }

    // If response is an explanation, offer to go deeper
    if (lowerPrompt.contains('explain') ||
        lowerPrompt.contains('how does') ||
        lowerPrompt.contains('what is')) {
      suggestions.add(
        CardSuggestion(
          card: PromptCard.suggested(
            action: 'Examples',
            reason: 'Add examples',
            prompt: 'Can you provide concrete examples to illustrate this?',
            emoji: '📝',
          ),
          reason: 'Clarify with examples',
          confidence: 0.75,
        ),
      );
    }

    // If working with code, suggest documentation
    if (lowerResponse.contains('function') ||
        lowerResponse.contains('class') ||
        lowerResponse.contains('method') ||
        lowerResponse.contains('```')) {
      suggestions.add(
        CardSuggestion(
          card: PromptCard.suggested(
            action: 'Document',
            reason: 'Add documentation',
            prompt: 'Please add documentation and comments to this code.',
            emoji: '📚',
          ),
          reason: 'Code could use documentation',
          confidence: 0.7,
        ),
      );
    }

    // Suggest a different approach option
    if (suggestions.length < 4) {
      suggestions.add(
        CardSuggestion(
          card: PromptCard.repeat(
            lastPrompt: userPrompt,
            variation: RepeatVariation.different,
          ),
          reason: 'Explore alternative solutions',
          confidence: 0.6,
        ),
      );
    }

    // Limit to 4 suggestions max
    state = state.copyWith(
      suggestions: suggestions.take(4).toList(),
      isAnalyzing: false,
    );
  }

  /// Clear all suggestions
  void clear() {
    state = const SuggestionState();
  }

  /// Get repeat card with specified count
  PromptCard getRepeatCard(
    int count, [
    RepeatVariation variation = RepeatVariation.same,
  ]) {
    final lastPrompt = state.lastUserPrompt ?? '';
    return PromptCard.repeat(
      lastPrompt: lastPrompt,
      variation: variation,
      repeatCount: count,
    );
  }
}
