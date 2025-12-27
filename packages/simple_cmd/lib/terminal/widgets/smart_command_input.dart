import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:simple_cmd/terminal/terminal_provider.dart';
import 'package:file_selector/file_selector.dart';

/// Smart command input with @ file mentions and autocomplete
class SmartCommandInput extends ConsumerStatefulWidget {
  final bool isHero;
  final Function(String)? onSubmitted;
  final String? hintText;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? workingDirectory;

  const SmartCommandInput({
    super.key,
    this.isHero = false,
    this.onSubmitted,
    this.hintText,
    this.controller,
    this.focusNode,
    this.workingDirectory,
  });

  @override
  ConsumerState<SmartCommandInput> createState() => _SmartCommandInputState();
}

class SuggestionItem {
  final String label;
  final String description;
  final IconData icon;
  final String value;
  final String path;
  final bool isDirectory;

  const SuggestionItem({
    required this.label,
    required this.description,
    required this.icon,
    required this.value,
    this.path = '',
    this.isDirectory = false,
  });
}

class CommandTextEditingController extends TextEditingController {
  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final List<InlineSpan> children = [];
    final pattern = RegExp(r'(@\S+)|(https?:\/\/[^\s]+)');
    final colorScheme = Theme.of(context).colorScheme;

    // Highlight style for @mentions
    final mentionStyle = style?.merge(
      TextStyle(
        color: colorScheme.primary,
        fontWeight: FontWeight.w600,
        backgroundColor: colorScheme.primaryContainer.withValues(alpha: 0.2),
      ),
    );

    // Highlight style for URLs
    final urlStyle = style?.merge(
      TextStyle(
        color: Colors.blueAccent,
        decoration: TextDecoration.underline,
        decorationColor: Colors.blueAccent.withValues(alpha: 0.5),
      ),
    );

    text.splitMapJoin(
      pattern,
      onMatch: (Match match) {
        final text = match[0]!;
        if (text.startsWith('@')) {
          children.add(TextSpan(text: text, style: mentionStyle));
        } else {
          children.add(TextSpan(text: text, style: urlStyle));
        }
        return '';
      },
      onNonMatch: (String nonMatch) {
        children.add(TextSpan(text: nonMatch, style: style));
        return '';
      },
    );

    return TextSpan(style: style, children: children);
  }
}

class _SmartCommandInputState extends ConsumerState<SmartCommandInput> {
  TextEditingController? _internalController;
  TextEditingController get _controller =>
      widget.controller ?? _internalController!;

  FocusNode? _internalFocusNode;
  FocusNode get _focusNode => widget.focusNode ?? _internalFocusNode!;

  final _layerLink = LayerLink();

  OverlayEntry? _overlayEntry;
  List<SuggestionItem> _suggestions = [];
  int _selectedIndex = 0;
  int _mentionStartIndex = -1;

  final List<XFile> _attachedImages = [];

  String get _workingDirectory => Directory.current.path;

  Future<void> _pickImages() async {
    const typeGroup = XTypeGroup(
      label: 'images',
      extensions: <String>['jpg', 'jpeg', 'png', 'webp'],
    );
    final files = await openFiles(acceptedTypeGroups: <XTypeGroup>[typeGroup]);
    if (files.isNotEmpty) {
      if (mounted) {
        setState(() {
          _attachedImages.addAll(files);
        });
      }
    }
  }

  void _removeImage(int index) {
    setState(() {
      _attachedImages.removeAt(index);
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _internalController = CommandTextEditingController();
    }
    if (widget.focusNode == null) {
      _internalFocusNode = FocusNode();
    }

    _controller.addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _removeOverlay();
    _controller.removeListener(_onTextChanged);
    _focusNode.removeListener(_onFocusChanged);

    _internalController?.dispose();
    _internalFocusNode?.dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (!_focusNode.hasFocus) {
      _removeOverlay();
    }
  }

  void _onTextChanged() {
    final text = _controller.text;
    final cursorPos = _controller.selection.baseOffset;

    // Check for @ mentions or / commands
    int startIndex = -1;
    String trigger = '';

    // Reverse scan
    for (int i = cursorPos - 1; i >= 0; i--) {
      final char = text[i];
      if (char == ' ' || char == '\n') {
        break;
      }

      if (char == '@') {
        startIndex = i;
        trigger = '@';
        break; // Priority to @ if found in word
      }

      if (char == '/') {
        // Only classify as command if it's start of line or word
        if (i == 0 || text[i - 1] == ' ' || text[i - 1] == '\n') {
          startIndex = i;
          trigger = '/';
          break;
        }
        // If mid-word (e.g. dir/file), treat as path char and keep looking for @
      }
    }

    if (startIndex >= 0) {
      final query = text.substring(startIndex + 1, cursorPos);
      _mentionStartIndex = startIndex;

      if (trigger == '@') {
        _loadSuggestions(query);
      } else if (trigger == '/') {
        // Only load commands if looking like a command
        _loadCommandSuggestions(query);
      }
    } else {
      _removeOverlay();
      _mentionStartIndex = -1;
    }

    setState(() {});
  }

  void _loadCommandSuggestions(String query) {
    final commands = [
      (
        label: 'clear',
        desc: 'Clear terminal history',
        icon: Icons.cleaning_services_rounded,
        value: '/clear',
      ),
      (
        label: 'reset',
        desc: 'Restart session',
        icon: Icons.restart_alt_rounded,
        value: '/reset',
      ),
      (
        label: 'help',
        desc: 'Show help',
        icon: Icons.help_outline_rounded,
        value: '/help',
      ),
      (
        label: 'agent',
        desc: 'Switch agent',
        icon: Icons.swap_horiz_rounded,
        value: '/agent',
      ),
    ];

    final filtered =
        commands
            .where((cmd) => cmd.label.contains(query.toLowerCase()))
            .toList();

    setState(() {
      _suggestions =
          filtered
              .map(
                (cmd) => SuggestionItem(
                  label: cmd.label,
                  description: cmd.desc,
                  icon: cmd.icon,
                  value: cmd.value,
                ),
              )
              .toList();
      _selectedIndex = 0;
    });

    if (_suggestions.isNotEmpty) {
      _showOverlay();
    } else {
      _removeOverlay();
    }
  }

  Future<void> _loadSuggestions(String query) async {
    try {
      String searchPath = _workingDirectory;
      String filter = query;
      String relativePrefix = '';

      // Handle subdirectories in query
      if (query.contains('/')) {
        final lastSlash = query.lastIndexOf('/');
        final dirPart = query.substring(0, lastSlash);
        filter = query.substring(lastSlash + 1);

        searchPath = '$searchPath/$dirPart';
        relativePrefix = '$dirPart/';
      }

      final dir = Directory(searchPath);
      if (!await dir.exists()) {
        _removeOverlay();
        return;
      }

      final entities = await dir.list().toList();

      // Filter by query
      var filtered =
          entities.where((e) {
            final name = e.path.split('/').last.toLowerCase();
            return name.contains(filter.toLowerCase());
          }).toList();

      // Sort: folders first, then files
      filtered.sort((a, b) {
        final aIsDir = a is Directory;
        final bIsDir = b is Directory;
        if (aIsDir != bIsDir) return aIsDir ? -1 : 1;
        return a.path.compareTo(b.path);
      });

      setState(() {
        _suggestions =
            filtered.take(10).map((e) {
              final isDir = e is Directory;
              final name = e.path.split('/').last;
              return SuggestionItem(
                label: name,
                description: isDir ? 'Directory' : 'File',
                icon: _getFileIcon(e.path, isDir),
                value: relativePrefix + name, // Full relative path
                path: e.path,
                isDirectory: isDir,
              );
            }).toList();
        _selectedIndex = 0;
      });

      if (_suggestions.isNotEmpty) {
        _showOverlay();
      } else {
        _removeOverlay();
      }
    } catch (e) {
      _removeOverlay();
    }
  }

  IconData _getFileIcon(String path, bool isDir) {
    if (isDir) return Icons.folder_rounded;
    final ext = path.split('.').last.toLowerCase();
    switch (ext) {
      case 'dart':
        return Icons.code_rounded;
      case 'yaml':
      case 'json':
        return Icons.data_object_rounded;
      case 'md':
      case 'txt':
        return Icons.description_rounded;
      case 'png':
      case 'jpg':
        return Icons.image_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
  }

  void _showOverlay() {
    _removeOverlay();

    _overlayEntry = OverlayEntry(
      builder:
          (context) => Positioned(
            width: 300,
            child: CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              offset: const Offset(0, -8),
              followerAnchor: Alignment.bottomLeft,
              targetAnchor: Alignment.topLeft,
              child: Material(
                elevation: 8,
                borderRadius: BorderRadius.circular(12),
                child: _buildSuggestionsList(),
              ),
            ),
          ),
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  Widget _buildSuggestionsList() {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      constraints: const BoxConstraints(maxHeight: 300),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.folder_rounded,
                  size: 14,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _workingDirectory.split('/').last,
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurface,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '${_suggestions.length} items',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    color: colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              ],
            ),
          ),
          // Items
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: _suggestions.length,
              itemBuilder: (context, index) {
                final entity = _suggestions[index];
                final isSelected = index == _selectedIndex;

                return InkWell(
                  onTap: () => _selectSuggestion(index),
                  child: _buildSuggestionItem(entity, isSelected),
                );
              },
            ),
          ),
          // Footer hint
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                _buildKeyHint('↑↓', 'navigate'),
                const SizedBox(width: 12),
                _buildKeyHint('⏎', 'select'),
                const SizedBox(width: 12),
                _buildKeyHint('esc', 'close'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeyHint(String key, String hint) {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: colorScheme.outlineVariant),
          ),
          child: Text(
            key,
            style: GoogleFonts.ibmPlexMono(
              fontSize: 9,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          hint,
          style: GoogleFonts.inter(
            fontSize: 9,
            color: colorScheme.onSurface.withValues(alpha: 0.5),
          ),
        ),
      ],
    );
  }

  Widget _buildSuggestionItem(SuggestionItem entity, bool isSelected) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      color:
          isSelected
              ? colorScheme.primaryContainer.withValues(alpha: 0.5)
              : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(
            entity.icon,
            size: 18,
            color:
                isSelected ? colorScheme.primary : colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entity.label,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: colorScheme.onSurface,
                    fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
                  ),
                ),
                Text(
                  entity.description,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (isSelected)
            Icon(
              Icons.keyboard_return_rounded,
              size: 16,
              color: colorScheme.primary.withValues(alpha: 0.5),
            ),
        ],
      ),
    );
  }

  void _submit() {
    final text = _controller.text;
    if (text.isEmpty) return;

    if (widget.onSubmitted != null) {
      widget.onSubmitted!(
        text,
      ); // Assuming onSubmitted handles text only for now? Or update callback sig?
      // Since onSubmitted is functional, we can't easily change it here without refactor.
      // But _submit calls notifier.submitCommand usually.
      // If widget.onSubmitted is used (e.g. Welcome Screen), it might ignore images.
      // For now, let's assume Terminal usage is the primary target for images.
    } else {
      ref
          .read(terminalProvider.notifier)
          .submitCommand(
            text,
            imagePaths: _attachedImages.map((e) => e.path).toList(),
          );
    }

    setState(() {
      _attachedImages.clear();
    });

    _controller.clear();
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    // Hero style wraps in a center constraint
    Widget content = Container(
      // Hero: Transparent bg
      // Standard: Color handled by decoration
      color: widget.isHero ? Colors.transparent : null,
      padding: widget.isHero ? EdgeInsets.zero : const EdgeInsets.all(12),
      decoration:
          widget.isHero
              ? null
              : BoxDecoration(
                color: colorScheme.surface,
                border: Border(
                  top: BorderSide(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.3),
                  ),
                ),
              ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Working directory indicator (Hidden in Hero mode)
          if (!widget.isHero)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 4, bottom: 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.folder_open_rounded,
                      size: 12,
                      color: colorScheme.primary.withValues(alpha: 0.7),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _workingDirectory,
                        style: GoogleFonts.ibmPlexMono(
                          fontSize: 10,
                          color: colorScheme.onSurface.withValues(alpha: 0.5),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          // Input field
          CompositedTransformTarget(
            link: _layerLink,
            child: Focus(
              onKeyEvent: (node, event) {
                if (_overlayEntry == null || _suggestions.isEmpty) {
                  return KeyEventResult.ignored;
                }

                if (event is KeyDownEvent) {
                  if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
                    setState(() {
                      _selectedIndex =
                          (_selectedIndex + 1) % _suggestions.length;
                    });
                    _showOverlay();
                    return KeyEventResult.handled;
                  } else if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
                    setState(() {
                      _selectedIndex =
                          (_selectedIndex - 1 + _suggestions.length) %
                          _suggestions.length;
                    });
                    _showOverlay();
                    return KeyEventResult.handled;
                  } else if (event.logicalKey == LogicalKeyboardKey.enter) {
                    _selectSuggestion(_selectedIndex, isEnter: true);
                    return KeyEventResult.handled;
                  } else if (event.logicalKey == LogicalKeyboardKey.tab) {
                    _selectSuggestion(_selectedIndex, isEnter: false);
                    return KeyEventResult.handled;
                  } else if (event.logicalKey == LogicalKeyboardKey.escape) {
                    _removeOverlay();
                    return KeyEventResult.handled;
                  }
                }
                return KeyEventResult.ignored;
              },
              child: GestureDetector(
                onTap: () => _focusNode.requestFocus(),
                child: Container(
                  constraints:
                      widget.isHero
                          ? const BoxConstraints(maxWidth: 600)
                          : null,
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(
                      widget.isHero ? 28 : 24,
                    ),
                    border: Border.all(
                      color:
                          _focusNode.hasFocus
                              ? colorScheme.primary.withValues(alpha: 0.5)
                              : colorScheme.outlineVariant.withValues(
                                alpha: 0.3,
                              ),
                      width: _focusNode.hasFocus ? 2 : 1,
                    ),
                    boxShadow:
                        _focusNode.hasFocus
                            ? [
                              BoxShadow(
                                color: colorScheme.primary.withValues(
                                  alpha: 0.15,
                                ),
                                blurRadius: widget.isHero ? 16 : 8,
                                spreadRadius: widget.isHero ? 2 : 1,
                              ),
                            ]
                            : widget.isHero
                            ? [
                              // Passive shadow for Hero
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ]
                            : null,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Path Pill
                      if (widget.workingDirectory != null)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                          child: Row(
                            children: [
                              Icon(
                                Icons.folder_open_rounded,
                                size: 12,
                                color: colorScheme.onSurfaceVariant.withValues(
                                  alpha: 0.7,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  widget.workingDirectory!,
                                  style: GoogleFonts.firaCode(
                                    fontSize: 11,
                                    color: colorScheme.onSurfaceVariant
                                        .withValues(alpha: 0.7),
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      // Image Preview
                      if (_attachedImages.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                          child: SizedBox(
                            height: 60,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _attachedImages.length,
                              separatorBuilder:
                                  (context, index) => const SizedBox(width: 8),
                              itemBuilder: (context, index) {
                                final file = _attachedImages[index];
                                return Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    Container(
                                      width: 60,
                                      height: 60,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: colorScheme.outlineVariant
                                              .withValues(alpha: 0.5),
                                        ),
                                        image: DecorationImage(
                                          image: FileImage(File(file.path)),
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                    Positioned(
                                      top: -4,
                                      right: -4,
                                      child: InkWell(
                                        onTap: () => _removeImage(index),
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: colorScheme.surface,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: colorScheme.outlineVariant,
                                            ),
                                          ),
                                          padding: const EdgeInsets.all(2),
                                          child: Icon(
                                            Icons.close,
                                            size: 12,
                                            color: colorScheme.onSurface,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ),
                        ),
                      Row(
                        children: [
                          const SizedBox(width: 12), // Hero: 20 -> 12
                          IconButton(
                            onPressed: _pickImages,
                            tooltip: 'Attach Image',
                            icon: Icon(
                              Icons.attach_file_rounded, // Paperclip
                              size: widget.isHero ? 20 : 20,
                              color:
                                  _attachedImages.isNotEmpty
                                      ? colorScheme.primary
                                      : colorScheme.onSurface.withValues(
                                        alpha: 0.5,
                                      ),
                            ),
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: TextField(
                              controller: _controller,
                              focusNode: _focusNode,
                              style: GoogleFonts.inter(
                                fontSize: widget.isHero ? 15 : 14,
                              ),
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                hintText:
                                    widget.hintText ??
                                    'Ask something... (type @ to mention files)',
                                hintStyle: TextStyle(
                                  color: colorScheme.onSurface.withValues(
                                    alpha: 0.4,
                                  ),
                                ),
                                contentPadding: EdgeInsets.symmetric(
                                  vertical: widget.isHero ? 16 : 14,
                                ),
                              ),
                              onSubmitted: (_) => _submit(),
                            ),
                          ),
                          AnimatedOpacity(
                            opacity: _controller.text.isNotEmpty ? 1.0 : 0.3,
                            duration: const Duration(milliseconds: 150),
                            child: IconButton(
                              icon:
                                  widget.isHero
                                      ? Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color:
                                              _controller.text.isNotEmpty
                                                  ? colorScheme.primary
                                                  : colorScheme
                                                      .surfaceContainerHighest,
                                          shape: BoxShape.circle,
                                        ),
                                        child: Icon(
                                          Icons.arrow_upward_rounded,
                                          size: 18,
                                          color:
                                              _controller.text.isNotEmpty
                                                  ? colorScheme.onPrimary
                                                  : colorScheme.onSurface
                                                      .withValues(alpha: 0.3),
                                        ),
                                      )
                                      : Icon(
                                        Icons.send_rounded,
                                        color: colorScheme.primary,
                                      ),
                              onPressed:
                                  _controller.text.isNotEmpty ? _submit : null,
                              tooltip: 'Send',
                            ),
                          ),
                          if (widget.isHero) const SizedBox(width: 8),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );

    // Center it if Hero
    if (widget.isHero) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: content,
        ),
      );
    }
    return content;
  }

  void _selectSuggestion(int index, {bool isEnter = false}) {
    if (index < 0 || index >= _suggestions.length) return;
    if (_mentionStartIndex < 0) return;

    final entity = _suggestions[index];
    final isDir = entity.isDirectory;

    final text = _controller.text;

    // Check if we are doing a slash command
    final isCommand = text[_mentionStartIndex] == '/';

    if (isCommand) {
      _controller.text = entity.value + (isEnter ? ' ' : '');
      _controller.selection = TextSelection.collapsed(
        offset: _controller.text.length,
      );
      _removeOverlay();
      _focusNode.requestFocus();
      return;
    }

    // Directories always get a suffix slash (drilling down)
    // Files get a space ONLY if Enter was pressed
    final suffix = isDir ? '/' : (isEnter ? ' ' : '');

    final newText =
        '${text.substring(0, _mentionStartIndex)}@${entity.value}$suffix';

    _controller.text = newText;
    _controller.selection = TextSelection.collapsed(offset: newText.length);

    // If it's a directory, let the text change listener handle the drill down
    // If it's a file and we finished (Enter), remove overlay
    if (!isDir && isEnter) {
      _removeOverlay();
    }
    // If Tab (not Enter) or Directory, keep overlay potential (listener will decide)

    _focusNode.requestFocus();
  }
}
