import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:simple_cmd/app/settings_provider.dart';
import 'package:simple_cmd/terminal/terminal_provider.dart';
import 'package:simple_cmd/terminal/widgets/smart_command_input.dart';
import 'card_deck.dart';
import 'card_hand.dart';

/// Card mode screen - Balatro-style prompt selection
class CardModeScreen extends ConsumerStatefulWidget {
  final VoidCallback onExitCardMode;

  const CardModeScreen({super.key, required this.onExitCardMode});

  @override
  ConsumerState<CardModeScreen> createState() => _CardModeScreenState();
}

class _CardModeScreenState extends ConsumerState<CardModeScreen> {
  final _deck = CardDeck();
  late List<PromptCard> _hand;
  String? _selectedAgent;
  final _inputController = CommandTextEditingController();

  @override
  void initState() {
    super.initState();
    _hand = _deck.draw(5);
  }

  void _drawNewHand() {
    setState(() {
      _hand = _deck.draw(5);
    });
  }

  void _shuffleHand() {
    setState(() {
      _hand = _deck.draw(5);
    });
  }

  void _playCard(PromptCard card) async {
    // Get the selected agent
    final settings = ref.read(settingsProvider);
    final enabledAgents = settings.agents.where((a) => a.isEnabled).toList();

    if (enabledAgents.isEmpty || _selectedAgent == null) {
      // No agent selected, just put prompt in input
      _inputController.text = card.prompt;
      return;
    }

    final agent = enabledAgents.firstWhere(
      (a) => a.name == _selectedAgent,
      orElse: () => enabledAgents.first,
    );

    // Get the current active session ID
    final activeSessionId = ref.read(terminalProvider).activeSessionId;

    // Connect the session to the selected agent
    await ref
        .read(terminalProvider.notifier)
        .connect(
          agent.command,
          args: agent.args,
          sessionId: activeSessionId,
          protocol: agent.protocol,
        );

    // Submit the card's prompt
    await ref.read(terminalProvider.notifier).submitCommand(card.prompt);

    // Exit card mode after playing
    widget.onExitCardMode();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final settings = ref.watch(settingsProvider);
    final enabledAgents = settings.agents.where((a) => a.isEnabled).toList();

    // Auto-select first agent
    if (_selectedAgent == null && enabledAgents.isNotEmpty) {
      final gemini = enabledAgents.firstWhere(
        (a) => a.name.toLowerCase().contains('gemini'),
        orElse: () => enabledAgents.first,
      );
      _selectedAgent = gemini.name;
    }

    return Stack(
      children: [
        // Background gradient
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, 0.5),
                radius: 1.5,
                colors: [const Color(0xFF1A1A2E), colorScheme.surface],
              ),
            ),
          ),
        ),

        // Subtle card table texture
        Positioned.fill(
          child: CustomPaint(painter: _TableTexturePainter(colorScheme)),
        ),

        // Main content
        SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.all(24),
                child: Row(
                  children: [
                    // Exit button
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: widget.onExitCardMode,
                      tooltip: 'Exit Card Mode',
                    ),
                    const Spacer(),
                    // Title
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('🃏', style: TextStyle(fontSize: 24)),
                        const SizedBox(width: 8),
                        Text(
                          'Card Mode',
                          style: GoogleFonts.righteous(
                            fontSize: 24,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    // Agent selector
                    _buildAgentChip(enabledAgents, colorScheme),
                  ],
                ),
              ),

              const Spacer(flex: 2),

              // Instructions
              Text(
                'Draw your hand and play a card',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  color: colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Each card is a prompt suggestion. Click to play!',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: colorScheme.onSurface.withValues(alpha: 0.4),
                ),
              ),

              const Spacer(flex: 1),

              // Card hand
              CardHand(
                cards: _hand,
                onCardPlayed: _playCard,
                onDrawMore: _drawNewHand,
                onShuffle: _shuffleHand,
              ),

              const SizedBox(height: 24),

              // Or type your own prompt
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  children: [
                    Text(
                      '— or type your own —',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: colorScheme.onSurface.withValues(alpha: 0.4),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SmartCommandInput(
                      controller: _inputController,
                      hintText: 'Type a custom prompt...',
                      onSubmitted: (text) async {
                        if (text.isEmpty || _selectedAgent == null) return;

                        final agent = enabledAgents.firstWhere(
                          (a) => a.name == _selectedAgent,
                          orElse: () => enabledAgents.first,
                        );

                        final activeSessionId = ref
                            .read(terminalProvider)
                            .activeSessionId;

                        await ref
                            .read(terminalProvider.notifier)
                            .connect(
                              agent.command,
                              args: agent.args,
                              sessionId: activeSessionId,
                              protocol: agent.protocol,
                            );

                        await ref
                            .read(terminalProvider.notifier)
                            .submitCommand(text);
                        widget.onExitCardMode();
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAgentChip(List<dynamic> agents, ColorScheme colorScheme) {
    return PopupMenuButton<String>(
      initialValue: _selectedAgent,
      onSelected: (name) => setState(() => _selectedAgent = name),
      itemBuilder: (context) => agents
          .map(
            (agent) => PopupMenuItem(
              value: agent.name as String,
              child: Text(agent.name as String),
            ),
          )
          .toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: colorScheme.primaryContainer,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.smart_toy_rounded,
              size: 16,
              color: colorScheme.onPrimaryContainer,
            ),
            const SizedBox(width: 8),
            Text(
              _selectedAgent ?? 'Select Agent',
              style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.arrow_drop_down,
              size: 18,
              color: colorScheme.onPrimaryContainer,
            ),
          ],
        ),
      ),
    );
  }
}

/// Subtle table texture painter
class _TableTexturePainter extends CustomPainter {
  final ColorScheme colorScheme;

  _TableTexturePainter(this.colorScheme);

  @override
  void paint(Canvas canvas, Size size) {
    // Radial gradient for table felt effect
    final paint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, 0.3),
        radius: 1.2,
        colors: [
          const Color(0xFF2D4A37).withAlpha(40), // Green felt
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
