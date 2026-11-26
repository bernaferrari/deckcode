import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'card_deck.dart';

part 'response_analyzer.g.dart';

/// Analyzes agent responses and suggests next actions
class ResponseAnalyzer {
  /// Analyze a conversation turn and suggest next cards
  ///
  /// This uses pattern matching on the response to suggest relevant next actions.
  /// For a more sophisticated approach, this could call a fast LLM (Haiku/Flash).
  List<SuggestedAction> analyzeResponse({
    required String userPrompt,
    required String agentResponse,
  }) {
    final suggestions = <SuggestedAction>[];
    final responseLower = agentResponse.toLowerCase();
    final promptLower = userPrompt.toLowerCase();

    // Check for code changes
    final hasCodeChanges =
        responseLower.contains('```') ||
        responseLower.contains('edited') ||
        responseLower.contains('modified') ||
        responseLower.contains('changed') ||
        responseLower.contains('updated');

    // Check for errors or issues
    final hasErrors =
        responseLower.contains('error') ||
        responseLower.contains('failed') ||
        responseLower.contains('issue') ||
        responseLower.contains('bug');

    // Check for incomplete response
    final isIncomplete =
        agentResponse.length > 3000 ||
        responseLower.contains('continue') ||
        responseLower.contains('let me know if') ||
        responseLower.contains('would you like me to');

    // Check what the user asked for
    final askedForFix =
        promptLower.contains('fix') || promptLower.contains('bug');
    final askedForReview = promptLower.contains('review');
    final askedForExplain = promptLower.contains('explain');
    final askedForRefactor = promptLower.contains('refactor');
    final askedForTest = promptLower.contains('test');

    // Generate suggestions based on context

    // If code was changed, suggest testing
    if (hasCodeChanges && !askedForTest) {
      suggestions.add(
        SuggestedAction(
          action: 'Add Tests',
          reason: 'Code was modified',
          prompt: 'Write unit tests for the changes you just made',
          emoji: '🧪',
          priority: 1,
        ),
      );
    }

    // If code was changed, suggest review
    if (hasCodeChanges && !askedForReview) {
      suggestions.add(
        SuggestedAction(
          action: 'Review',
          reason: 'Verify the changes',
          prompt: '/review',
          emoji: '🔍',
          priority: 2,
        ),
      );
    }

    // If there were errors, suggest debugging
    if (hasErrors) {
      suggestions.add(
        SuggestedAction(
          action: 'Debug',
          reason: 'Errors detected',
          prompt: 'Help me debug this error. What went wrong?',
          emoji: '🐛',
          priority: 0,
        ),
      );
    }

    // If response seems incomplete, suggest going deeper
    if (isIncomplete) {
      suggestions.add(
        SuggestedAction(
          action: 'Continue',
          reason: 'Response may be incomplete',
          prompt: 'Continue where you left off',
          emoji: '➡️',
          priority: 0,
        ),
      );
    }

    // If user asked for fix, suggest verification
    if (askedForFix && hasCodeChanges) {
      suggestions.add(
        SuggestedAction(
          action: 'Verify Fix',
          reason: 'Confirm the fix works',
          prompt: 'Run the code to verify the fix works correctly',
          emoji: '✅',
          priority: 1,
        ),
      );
    }

    // If user asked for explanation, suggest follow-up
    if (askedForExplain) {
      suggestions.add(
        SuggestedAction(
          action: 'Example',
          reason: 'See it in action',
          prompt: 'Show me a practical example of this',
          emoji: '📝',
          priority: 2,
        ),
      );
    }

    // If refactoring, suggest documentation
    if (askedForRefactor && hasCodeChanges) {
      suggestions.add(
        SuggestedAction(
          action: 'Document',
          reason: 'Code structure changed',
          prompt: 'Add documentation for the refactored code',
          emoji: '📚',
          priority: 3,
        ),
      );
    }

    // Always offer security check for code changes
    if (hasCodeChanges) {
      suggestions.add(
        SuggestedAction(
          action: 'Security',
          reason: 'Check for vulnerabilities',
          prompt: 'Check this code for security vulnerabilities',
          emoji: '🔒',
          priority: 4,
        ),
      );
    }

    // Sort by priority and take top 3
    suggestions.sort((a, b) => a.priority.compareTo(b.priority));
    return suggestions.take(3).toList();
  }

  /// Convert suggestions to PromptCards
  List<PromptCard> suggestionsToCards(List<SuggestedAction> suggestions) {
    return suggestions
        .map(
          (s) => PromptCard.suggested(
            action: s.action,
            reason: s.reason,
            prompt: s.prompt,
            emoji: s.emoji,
          ),
        )
        .toList();
  }
}

/// A suggested next action
class SuggestedAction {
  final String action;
  final String reason;
  final String prompt;
  final String emoji;
  final int priority; // Lower = higher priority

  const SuggestedAction({
    required this.action,
    required this.reason,
    required this.prompt,
    required this.emoji,
    this.priority = 5,
  });
}

/// Provider for the response analyzer
@riverpod
ResponseAnalyzer responseAnalyzer(Ref ref) {
  return ResponseAnalyzer();
}
