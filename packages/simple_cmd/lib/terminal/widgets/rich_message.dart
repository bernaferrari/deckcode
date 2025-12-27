import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'dart:io';

/// Rich message bubble with markdown rendering, actions, and metadata
class RichMessageBubble extends StatefulWidget {
  final String content;
  final bool isUser;
  final DateTime? timestamp;
  final String? agentName;
  final String? agentIcon;
  final VoidCallback? onCopy;
  final VoidCallback? onRegenerate;
  final String? workingDirectory;
  final Duration? thinkingDuration;
  final bool shouldAnimate;

  const RichMessageBubble({
    super.key,
    required this.content,
    this.isUser = false,
    this.timestamp,
    this.agentName,
    this.agentIcon,
    this.onCopy,
    this.onRegenerate,
    this.workingDirectory,
    this.thinkingDuration,
    this.shouldAnimate = false,
  });

  @override
  State<RichMessageBubble> createState() => _RichMessageBubbleState();
}

class _RichMessageBubbleState extends State<RichMessageBubble>
    with SingleTickerProviderStateMixin {
  // ... (State mixin) ...
  bool _isHovered = false;
  bool _copied = false;

  // Expanded/Collapsed state for thinking block (optional)
  // For now just show header as static text.

  late AnimationController _controller;
  late Animation<int> _characterCount;

  @override
  void initState() {
    super.initState();
    // ...
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.content.length * 10),
    );

    _characterCount = IntTween(
      begin: 0,
      end: widget.content.length,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.linear));

    if (widget.shouldAnimate && !widget.isUser) {
      final durationMs = (widget.content.length * 5).clamp(500, 3000);
      _controller.duration = Duration(milliseconds: durationMs);
      _controller.forward();
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleCopy() {
    // ...
    Clipboard.setData(ClipboardData(text: widget.content));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
    widget.onCopy?.call();
  }

  // didUpdateWidget ... keep previous logic ...
  @override
  void didUpdateWidget(RichMessageBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.content != oldWidget.content && !widget.isUser) {
      if (widget.shouldAnimate) {
        final oldLength = oldWidget.content.characters.length;
        final newLength = widget.content.characters.length;
        if (newLength > oldLength) {
          _characterCount = IntTween(
            begin: 0,
            end: newLength,
          ).animate(CurvedAnimation(parent: _controller, curve: Curves.linear));
          final durationMs = (newLength * 10).clamp(500, 5000);
          _controller.duration = Duration(milliseconds: durationMs);
          if (!_controller.isAnimating && _controller.value < 1.0) {
            _controller.forward();
          }
        }
      } else if (widget.content.length < oldWidget.content.length) {
        _controller.reset();
        _characterCount = IntTween(
          begin: 0,
          end: widget.content.characters.length,
        ).animate(CurvedAnimation(parent: _controller, curve: Curves.linear));
        _controller.value = 1.0;
      }
    }
  }

  String _formatDuration(Duration d) {
    if (d.inSeconds < 1) {
      return '${d.inMilliseconds}ms';
    }
    return '${(d.inMilliseconds / 1000).toStringAsFixed(1)}s';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment:
              widget.isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            // Header (Icon + Name + Time) - Only for Agent
            if (!widget.isUser) ...[
              Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _getAgentIcon(),
                      size: 14,
                      color: colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                    const SizedBox(width: 8),
                    if (widget.agentName != null)
                      Text(
                        widget.agentName!,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: colorScheme.onSurface.withValues(alpha: 0.9),
                        ),
                      ),
                  ],
                ),
              ),
              // Thinking Timer Header
              if (widget.thinkingDuration != null)
                Container(
                  margin: const EdgeInsets.only(left: 4, bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.3,
                    ),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.2),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.hourglass_empty_rounded,
                        size: 10,
                        color: colorScheme.onSurface.withValues(alpha: 0.5),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Thought for ${_formatDuration(widget.thinkingDuration!)}',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
            ],

            // Message content
            Stack(
              clipBehavior: Clip.none,
              children: [
                _buildBubble(colorScheme),

                // Actions (Positioned relative to bubble)
                if (!widget.isUser)
                  Positioned(
                    bottom: -28,
                    left: 0,
                    child: AnimatedOpacity(
                      opacity: _isHovered ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 150),
                      child: _buildActions(colorScheme),
                    ),
                  ),
              ],
            ),

            // Spacer for actions
            if (!widget.isUser && _isHovered) const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // Removed _buildAvatar as it is no longer used sidebar style

  IconData _getAgentIcon() {
    switch (widget.agentIcon) {
      case 'smart_toy':
      case 'gemini':
        return Icons.smart_toy_rounded;
      case 'psychology':
      case 'gpt':
        return Icons.psychology_rounded;
      case 'auto_awesome':
      case 'claude':
        return Icons.auto_awesome_rounded;
      default:
        return Icons.auto_awesome_rounded;
    }
  }

  Widget _buildBubble(ColorScheme colorScheme) {
    if (!widget.isUser) {
      // Agent Message - Text only, Aligned Left
      return Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.85,
          ),
          child: Container(
            decoration: BoxDecoration(
              // Subtle background for "Premium" feel
              color: colorScheme.surfaceContainer.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(16).copyWith(
                topLeft: Radius.zero, // Distinct "Agent" shape
              ),
              border: Border.all(
                color: colorScheme.outlineVariant.withValues(alpha: 0.2),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: AnimatedBuilder(
              animation: _characterCount,
              builder: (context, child) {
                final chars = widget.content.characters;
                final total = chars.length;

                int count = _characterCount.value;
                if (count > total) count = total;
                if (count < 0) count = 0;

                final text = chars.take(count).toString();
                final isTyping = _controller.isAnimating && count < total;

                return MarkdownBody(
                  data: text + (isTyping ? ' ▍' : ''),
                  selectable: false, // Defer to parent SelectionArea
                  styleSheet: _buildMarkdownStyle(colorScheme),
                  builders: {
                    'code': CodeBlockBuilder(
                      colorScheme: colorScheme,
                      workingDirectory: widget.workingDirectory,
                    ),
                  },
                );
              },
            ),
          ),
        ),
      );
    }

    // User Message - Bubble, Aligned Right
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          widget.content,
          style: GoogleFonts.inter(
            fontSize: 15,
            height: 1.5,
            color: colorScheme.onSurface,
          ),
        ),
      ),
    );
  }

  MarkdownStyleSheet _buildMarkdownStyle(ColorScheme colorScheme) {
    return MarkdownStyleSheet(
      p: GoogleFonts.inter(
        fontSize: 15, // Larger body text
        height: 1.6,
        color: colorScheme.onSurface.withValues(alpha: 0.9),
      ),
      h1: GoogleFonts.inter(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: colorScheme.onSurface,
      ),
      h2: GoogleFonts.inter(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: colorScheme.onSurface,
      ),
      h3: GoogleFonts.inter(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        height: 1.3,
        color: colorScheme.onSurface,
      ),
      code: GoogleFonts.firaCode(
        fontSize: 13,
        backgroundColor: colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.5,
        ),
        color: colorScheme.onSurface,
      ),
      codeblockDecoration: BoxDecoration(
        color: Colors.transparent, // CodeBlock widget handles background
        borderRadius: BorderRadius.circular(8),
      ),
      listBullet: GoogleFonts.inter(
        fontSize: 15,
        color: colorScheme.onSurface.withValues(alpha: 0.8),
      ),
      strong: GoogleFonts.inter(
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      em: GoogleFonts.inter(
        fontStyle: FontStyle.italic,
        color: colorScheme.onSurface.withValues(alpha: 0.8),
      ),
      a: GoogleFonts.inter(
        color: colorScheme.primary,
        decoration: TextDecoration.underline,
        decorationColor: colorScheme.primary.withValues(alpha: 0.3),
      ),
      blockSpacing: 16.0,
    );
  }

  Widget _buildActions(ColorScheme colorScheme) {
    return AnimatedOpacity(
      opacity: _isHovered ? 1.0 : 0.0,
      duration: const Duration(milliseconds: 150),
      child: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ActionButton(
              icon: _copied ? Icons.check_rounded : Icons.copy_rounded,
              tooltip: _copied ? 'Copied!' : 'Copy',
              onTap: _handleCopy,
              isActive: _copied,
            ),
            const SizedBox(width: 4),
            if (widget.onRegenerate != null)
              _ActionButton(
                icon: Icons.refresh_rounded,
                tooltip: 'Regenerate',
                onTap: widget.onRegenerate,
              ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool isActive;

  const _ActionButton({
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.isActive = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color:
                isActive
                    ? colorScheme.primaryContainer
                    : colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            size: 14,
            color:
                isActive
                    ? colorScheme.primary
                    : colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
      ),
    );
  }
}

/// Custom code block builder with copy button
class CodeBlockBuilder extends MarkdownElementBuilder {
  final ColorScheme colorScheme;
  final String? workingDirectory;

  CodeBlockBuilder({required this.colorScheme, this.workingDirectory});

  @override
  Widget? visitElementAfter(element, preferredStyle) {
    var language = '';
    String? filename;
    final code = element.textContent;

    if (element.attributes['class'] != null) {
      final lg = element.attributes['class']!.replaceFirst('language-', '');
      final parts = lg.split(':');
      language = parts[0];
      if (parts.length > 1) {
        filename = parts.sublist(1).join(':');
      }
    }

    return CodeBlock(
      code: code,
      language: language,
      filename: filename,
      workingDirectory: workingDirectory,
      colorScheme: colorScheme,
    );
  }
}

/// Standalone code block with copy button
class CodeBlock extends StatefulWidget {
  // ... (keep props)
  final String code;
  final String? language;
  final String? filename;
  final String? workingDirectory;
  final ColorScheme colorScheme;

  const CodeBlock({
    super.key,
    required this.code,
    this.language,
    this.filename,
    this.workingDirectory,
    required this.colorScheme,
  });

  @override
  State<CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<CodeBlock> {
  // ... (keep state vars)
  bool _copied = false;
  bool _applied = false;
  String? _applyError;

  // ... (keep methods _handleCopy, _handleApply)

  Future<void> _handleCopy() async {
    await Clipboard.setData(ClipboardData(text: widget.code));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _handleApply() async {
    // ... (keep implementation)
    if (widget.filename == null || widget.workingDirectory == null) return;
    setState(() {
      _applied = false;
      _applyError = null;
    });
    try {
      final path = '${widget.workingDirectory}/${widget.filename}';
      final file = File(path);
      final dir = file.parent;
      if (!await dir.exists()) await dir.create(recursive: true);
      await file.writeAsString(widget.code);
      if (mounted) {
        setState(() => _applied = true);
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) setState(() => _applied = false);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _applyError = 'Error');
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) setState(() => _applyError = null);
        });
      }
    }
  }

  Color _getLanguageColor(String? language) {
    if (language == null) return widget.colorScheme.primary;
    switch (language.toLowerCase()) {
      case 'dart':
        return const Color(0xFF0175C2);
      case 'python':
        return const Color(0xFFFFD43B); // Yellow
      case 'javascript':
      case 'js':
        return const Color(0xFFF7DF1E);
      case 'typescript':
      case 'ts':
        return const Color(0xFF3178C6);
      case 'html':
        return const Color(0xFFE34F26);
      case 'css':
        return const Color(0xFF1572B6);
      case 'json':
        return Colors.orange;
      case 'bash':
      case 'sh':
      case 'zsh':
        return Colors.greenAccent;
      case 'yaml':
      case 'yml':
        return Colors.purpleAccent;
      case 'md':
      case 'markdown':
        return Colors.white70;
      default:
        return widget.colorScheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final langColor = _getLanguageColor(widget.language);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: widget.colorScheme.surfaceContainerHigh.withValues(
          alpha: 0.5,
        ), // Slightly transparent
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: widget.colorScheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: widget.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.8,
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
              border: Border(
                bottom: BorderSide(
                  color: widget.colorScheme.outlineVariant.withValues(
                    alpha: 0.1,
                  ),
                ),
              ),
            ),
            child: Row(
              children: [
                // Language Dot
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: langColor,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: langColor.withValues(alpha: 0.4),
                        blurRadius: 4,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  (widget.language ?? 'text').toUpperCase(),
                  style: GoogleFonts.firaCode(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: widget.colorScheme.onSurface.withValues(alpha: 0.7),
                    letterSpacing: 0.5,
                  ),
                ),
                if (widget.filename != null) ...[
                  Text(
                    '  /  ',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      color: widget.colorScheme.onSurface.withValues(
                        alpha: 0.3,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.description_outlined,
                    size: 10,
                    color: widget.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      widget.filename!,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: widget.colorScheme.onSurface.withValues(
                          alpha: 0.8,
                        ),
                        decoration: TextDecoration.underline,
                        decorationColor: widget.colorScheme.onSurface
                            .withValues(alpha: 0.3),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                const SizedBox(width: 16),
                if (widget.filename != null &&
                    widget.workingDirectory != null) ...[
                  InkWell(
                    onTap: _handleApply,
                    borderRadius: BorderRadius.circular(4),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            _applied
                                ? Icons.check_circle_rounded
                                : Icons.save_alt_rounded,
                            size: 12,
                            color:
                                _applied
                                    ? Colors.green
                                    : (_applyError != null
                                        ? Colors.red
                                        : widget.colorScheme.primary),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _applied ? 'Applied' : (_applyError ?? 'Apply'),
                            style: GoogleFonts.inter(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color:
                                  _applied
                                      ? Colors.green
                                      : (_applyError != null
                                          ? Colors.red
                                          : widget.colorScheme.primary),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 1,
                    height: 12,
                    color: widget.colorScheme.outlineVariant.withValues(
                      alpha: 0.3,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                InkWell(
                  onTap: _handleCopy,
                  borderRadius: BorderRadius.circular(4),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _copied ? Icons.check_rounded : Icons.copy_rounded,
                          size: 12,
                          color:
                              _copied
                                  ? Colors.green
                                  : widget.colorScheme.onSurface.withValues(
                                    alpha: 0.5,
                                  ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _copied ? 'Copied!' : 'Copy',
                          style: GoogleFonts.inter(
                            fontSize: 10,
                            color:
                                _copied
                                    ? Colors.green
                                    : widget.colorScheme.onSurface.withValues(
                                      alpha: 0.5,
                                    ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Code content
          Padding(padding: const EdgeInsets.all(12), child: _buildContent()),
        ],
      ),
    );
  }

  Widget _buildContent() {
    final isDiff = widget.language == 'diff' || widget.language == 'patch';
    if (!isDiff) {
      return SelectableText(widget.code.trim(), style: _codeStyle);
    }

    // Parse diff lines
    final lines = widget.code.split('\n');
    final spans = <TextSpan>[];

    for (final line in lines) {
      if (line.isEmpty) {
        spans.add(const TextSpan(text: '\n'));
        continue;
      }

      // Check standard diff and table-style diff
      final trimmed = line.trimLeft();
      final isAdd = line.startsWith('+') || trimmed.startsWith('│ +');
      final isDel = line.startsWith('-') || trimmed.startsWith('│ -');

      TextStyle? lineStyle;
      if (isAdd) {
        lineStyle = TextStyle(
          color: Colors.green.shade400, // Brighter green for dark mode
          backgroundColor: Colors.green.withValues(alpha: 0.1),
        );
      } else if (isDel) {
        lineStyle = TextStyle(
          color: Colors.red.shade400,
          backgroundColor: Colors.red.withValues(alpha: 0.1),
        );
      } else if (trimmed.startsWith('@@') || trimmed.startsWith('│ @@')) {
        lineStyle = TextStyle(color: Colors.blue.shade300);
      }

      spans.add(
        TextSpan(
          text: '$line\n',
          style: lineStyle?.merge(_codeStyle) ?? _codeStyle,
        ),
      );
    }

    // Remove last newline
    if (spans.isNotEmpty) {
      final last = spans.last;
      spans.last = TextSpan(text: last.text!.trimRight(), style: last.style);
    }

    return SelectableText.rich(TextSpan(children: spans), style: _codeStyle);
  }

  TextStyle get _codeStyle => GoogleFonts.ibmPlexMono(
    fontSize: 13,
    height: 1.5,
    color: widget.colorScheme.onSurface,
  );
}
