import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:simple_cmd/app/settings_provider.dart';
import 'package:simple_cmd/terminal/terminal_provider.dart';
import 'package:simple_cmd/terminal/widgets/animations.dart';
import 'package:simple_cmd/terminal/widgets/smart_command_input.dart';
import 'package:simple_cmd/card_mode/card_mode_provider.dart';

/// Welcome screen shown when no conversation has started
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _controller = CommandTextEditingController();
  final _focusNode = FocusNode();
  String? _selectedAgent;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final settings = ref.watch(settingsProvider);
    final enabledAgents = settings.agents.where((a) => a.isEnabled).toList();

    // Auto-select Gemini or first agent if none selected
    if (_selectedAgent == null && enabledAgents.isNotEmpty) {
      // Try to find Gemini first, otherwise use the first one
      final gemini = enabledAgents.firstWhere(
        (a) => a.name.toLowerCase().contains('gemini'),
        orElse: () => enabledAgents.first,
      );
      _selectedAgent = gemini.name;
    }

    return Stack(
      children: [
        // Gradient Mesh Background
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.5, -0.5),
                radius: 1.5,
                colors: [
                  colorScheme.primary.withValues(alpha: 0.05),
                  colorScheme.surface,
                ],
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0.8, 0.8),
                radius: 1.2,
                colors: [
                  colorScheme.secondary.withValues(alpha: 0.05),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),

        SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 2),

              // Logo/Title
              _buildHeader(colorScheme),

              const SizedBox(height: 48),

              // Agent selector
              _buildAgentSelector(enabledAgents, colorScheme),

              const SizedBox(height: 24),

              // Main input
              _buildMainInput(colorScheme),

              const SizedBox(height: 24),

              // Suggestion chips
              _buildSuggestions(colorScheme),

              const SizedBox(height: 24),

              // Card Mode toggle
              _buildCardModeButton(colorScheme),

              const Spacer(flex: 3),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeader(ColorScheme colorScheme) {
    return Column(
      children: [
        // App icon/logo
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer.withValues(alpha: 0.3),
            shape: BoxShape.circle,
          ),
          child: Icon(
            Icons.auto_awesome_rounded,
            size: 48,
            color: colorScheme.primary,
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'What can I help you with?',
          style: GoogleFonts.inter(
            fontSize: 28,
            fontWeight: FontWeight.w600,
            color: colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Ask anything, get instant answers from AI agents',
          style: GoogleFonts.inter(
            fontSize: 14,
            color: colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }

  Widget _buildAgentSelector(List<dynamic> agents, ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: agents.map((agent) {
          final isSelected = _selectedAgent == agent.name;
          return TiltCard(
            maxTilt: 5,
            enableShine: isSelected,
            borderRadius: BorderRadius.circular(20),
            child: InkWell(
              onTap: () => setState(() => _selectedAgent = agent.name),
              borderRadius: BorderRadius.circular(20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isSelected
                      ? colorScheme.primaryContainer
                      : colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected
                        ? colorScheme.primary
                        : colorScheme.outlineVariant.withValues(alpha: 0.3),
                    width: 2,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _getAgentIcon(agent.iconName),
                      size: 18,
                      color: isSelected
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      agent.name,
                      style: GoogleFonts.inter(
                        fontSize: 13,
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.w500,
                        color: isSelected
                            ? colorScheme.onPrimaryContainer
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      child: SizedBox(
                        width: isSelected ? 20 : 0,
                        child: isSelected
                            ? Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Icon(
                                  Icons.check_circle_rounded,
                                  size: 14,
                                  color: colorScheme.primary,
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  void _submit(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _selectedAgent == null) return;

    final settings = ref.read(settingsProvider);
    final agent = settings.agents.firstWhere(
      (a) => a.name == _selectedAgent,
      orElse: () => settings.agents.first,
    );

    // Get the current active session ID
    final activeSessionId = ref.read(terminalProvider).activeSessionId;

    // Connect the CURRENT empty session to the selected agent
    await ref
        .read(terminalProvider.notifier)
        .connect(
          agent.command,
          args: agent.args,
          sessionId: activeSessionId,
          protocol: agent.protocol,
        );

    // Submit the initial message
    await ref.read(terminalProvider.notifier).submitCommand(trimmed);
    _controller.clear();
  }

  Widget _buildMainInput(ColorScheme colorScheme) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: SmartCommandInput(
        isHero: true,
        controller: _controller,
        focusNode: _focusNode,
        hintText: 'Ask ${_selectedAgent ?? 'AI'} anything...',
        onSubmitted: _submit,
      ),
    );
  }

  Widget _buildSuggestions(ColorScheme colorScheme) {
    final suggestions = [
      ('💡', 'Explain this code'),
      ('🔧', 'Fix this bug'),
      ('📝', 'Write tests for'),
      ('🚀', 'Refactor this'),
      ('📋', '/help show commands'),
      ('🔍', '/review changes'),
      ('📦', '@folder:lib add context'),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: suggestions.map((s) {
          return InkWell(
            onTap: () {
              _controller.text = '${s.$2} ';
              _controller.selection = TextSelection.collapsed(
                offset: _controller.text.length,
              );
              _focusNode.requestFocus();
            },
            borderRadius: BorderRadius.circular(16),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHigh.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(s.$1, style: const TextStyle(fontSize: 14)),
                  const SizedBox(width: 6),
                  Text(
                    s.$2,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  IconData _getAgentIcon(String? iconName) {
    switch (iconName) {
      case 'smart_toy':
        return Icons.smart_toy_rounded;
      case 'psychology':
        return Icons.psychology_rounded;
      case 'auto_awesome':
        return Icons.auto_awesome_rounded;
      default:
        return Icons.terminal_rounded;
    }
  }

  Widget _buildCardModeButton(ColorScheme colorScheme) {
    return _PulsingCardModeButton(
      onTap: () => ref.read(cardModeProvider.notifier).enable(),
    );
  }
}

/// Card Mode button with a subtle pulse animation on the experimental badge
class _PulsingCardModeButton extends StatefulWidget {
  final VoidCallback onTap;

  const _PulsingCardModeButton({required this.onTap});

  @override
  State<_PulsingCardModeButton> createState() => _PulsingCardModeButtonState();
}

class _PulsingCardModeButtonState extends State<_PulsingCardModeButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: widget.onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFF1A1A2E),
              const Color(0xFF2D4A37).withAlpha(200),
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF4A9D5B).withAlpha(100)),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF2D4A37).withAlpha(60),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🃏', style: TextStyle(fontSize: 20)),
            const SizedBox(width: 10),
            Text(
              'Try Card Mode',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 8),
            AnimatedBuilder(
              animation: _pulseAnimation,
              builder: (context, child) {
                return Transform.scale(
                  scale: _pulseAnimation.value,
                  child: child,
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFD700).withAlpha(180),
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFFD700).withAlpha(40),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Text(
                  'EXPERIMENTAL',
                  style: GoogleFonts.inter(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1A1A2E),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
