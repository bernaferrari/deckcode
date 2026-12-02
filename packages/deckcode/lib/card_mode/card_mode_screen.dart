import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'dart:math' as math;

import 'package:acp_client/acp_client.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:deckcode/app/settings_provider.dart';
import 'package:deckcode/app/window_drag_area.dart';
import 'package:deckcode/home/project_icon.dart';
import 'package:deckcode/projects/projects_provider.dart';
import 'package:deckcode/terminal/models/chat_message.dart';
import 'package:deckcode/terminal/models/session.dart' as session;
import 'package:deckcode/terminal/terminal_provider.dart';
import 'package:deckcode/terminal/widgets/plan_widget.dart';
import 'package:deckcode/terminal/widgets/rich_message.dart';
import 'package:deckcode/terminal/widgets/status_message.dart';
import 'package:deckcode/terminal/widgets/thought_block.dart';
import 'package:deckcode/terminal/widgets/tool_call_widget.dart';
import 'package:deckcode/theme/app_type.dart';
import 'package:deckcode/theme/deck_icons.dart';
import 'package:deckcode/theme/deck_button.dart';
import 'card_deck.dart';
import 'card_hand.dart';
import 'card_visuals.dart';
import 'joker_card.dart';
import 'model_picker.dart';
import 'permission_slip.dart';
import 'playing_card.dart';
import 'repo_chip.dart';
import 'score_panel.dart';
import 'score_tally.dart';
import 'shell_panel.dart';
import 'shell_provider.dart';
import 'composer.dart';
import 'deck_browser.dart';
import 'table_overlays.dart';
import 'transcript.dart';
import 'turn_state.dart';
import 'table_provider.dart';

/// The card table: Jokers along the top, the play area on the felt, and the
/// hand at the bottom.
class CardModeScreen extends ConsumerStatefulWidget {
  final VoidCallback onExitCardMode;

  const CardModeScreen({super.key, required this.onExitCardMode});

  @override
  ConsumerState<CardModeScreen> createState() => _CardModeScreenState();
}

class _CardModeScreenState extends ConsumerState<CardModeScreen> {
  ({PromptCard card, int index})? _lastHoverLine;
  ({HandCombo combo, List<PromptCard> cards})? _lastCombo;
  late final CardTableNotifier _sessionTable;
  late final TextEditingController _wildcardController;
  final _feedScrollController = ScrollController();
  final _tableFocus = FocusNode(debugLabel: 'card table');
  bool _dragOverTable = false;
  late final _wildcardFocus = FocusNode(
    debugLabel: 'composer',
    onKeyEvent: _onComposerKey,
  );
  final _shellFocus = FocusNode(debugLabel: 'shell');
  int _lastHistorySignature = 0;

  /// Bumped on every play so the Jokers in play hop.
  int _playCount = 0;

  /// The hand card under the pointer, for swapping with D.
  PromptCard? get _hoveredCard => _hoveredCardNotifier.value;
  final _hoveredCardNotifier = ValueNotifier<PromptCard?>(null);
  final _handRaised = ValueNotifier<bool>(false);

  /// The prompt of the turn last seen running; its score counts up when it
  /// finishes, and no other does.
  String? _liveTurnId;

  /// Finished turns whose "Worked for …" line is opened.
  final _openFolds = <String>{};

  /// The offer already tucked away into House rules, and the timer that
  /// tucks the current one.
  String? _tuckedOffer;
  String? _timedOffer;
  Timer? _tuckTimer;

  void _scheduleTuck(String? offerId) {
    if (offerId == _timedOffer) return;
    _timedOffer = offerId;
    _tuckTimer?.cancel();
    if (offerId == null) return;
    _tuckTimer = Timer(const Duration(seconds: 9), () {
      if (mounted) setState(() => _tuckedOffer = offerId);
    });
  }

  Timer? _repoTimer;

  static const _digitKeys = [
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
    LogicalKeyboardKey.digit5,
    LogicalKeyboardKey.digit6,
    LogicalKeyboardKey.digit7,
    LogicalKeyboardKey.digit8,
    LogicalKeyboardKey.digit9,
  ];

  @override
  void initState() {
    super.initState();
    _sessionTable = ref.read(cardTableControllerProvider);
    _wildcardController = TextEditingController(text: _sessionTable.draft)
      ..addListener(() => _sessionTable.draft = _wildcardController.text);
    _repoTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (!mounted || ref.read(cardTableProvider).isExecuting) return;
      ref.read(cardTableControllerProvider).refreshRepoRadar();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final table = ref.read(cardTableProvider);
      ref
          .read(cardTableControllerProvider)
          .warmUp(
            _resolveSelectedAgent(
              table.selectedAgentId,
              ref.read(settingsProvider).enabledAgents,
            ),
          );
    });
  }

  @override
  void dispose() {
    _repoTimer?.cancel();
    _wildcardController.dispose();
    _feedScrollController.dispose();
    _tableFocus.dispose();
    _wildcardFocus.dispose();
    _shellFocus.dispose();
    _handRaised.dispose();
    _tuckTimer?.cancel();
    _hoveredCardNotifier.dispose();
    super.dispose();
  }

  bool _isTyping() {
    if (_wildcardFocus.hasFocus || _shellFocus.hasFocus) return true;
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx == null) return false;
    return ctx.widget is EditableText ||
        ctx.findAncestorWidgetOfExactType<EditableText>() != null;
  }

  /// Sends [prompt] to the agent as if typed, for actions like "Commit".
  void _ask(String prompt) {
    final table = ref.read(cardTableControllerProvider);
    table.playCustomPrompt(
      prompt,
      resolvedAgent: _resolveSelectedAgent(
        ref.read(cardTableProvider).selectedAgentId,
        ref.read(settingsProvider).enabledAgents,
      ),
    );
  }

  /// Opens the terminal panel and runs [command] in it.
  void _runInShell(String command) {
    if (!ref.read(shellProvider).isOpen) _toggleShell();
    ref.read(shellControllerProvider).run(command);
  }

  void _toggleShell() {
    final shell = ref.read(shellControllerProvider);
    final opening = !ref.read(shellProvider).isOpen;
    shell.toggle();
    if (opening) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _shellFocus.requestFocus();
      });
    } else {
      _tableFocus.requestFocus();
    }
  }

  KeyEventResult _onKey(KeyEvent event, List<AgentConfig> enabledAgents) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    final mod = keyboard.isMetaPressed || keyboard.isControlPressed;
    final notifier = ref.read(cardTableControllerProvider);
    if (_shellFocus.hasFocus && !(mod && key == LogicalKeyboardKey.backquote)) {
      return KeyEventResult.ignored;
    }
    if (mod && key == LogicalKeyboardKey.keyL) {
      _wildcardFocus.requestFocus();
      return KeyEventResult.handled;
    }
    if (mod && key == LogicalKeyboardKey.keyK) {
      _wildcardController.clear();
      return KeyEventResult.handled;
    }
    if (mod && !keyboard.isShiftPressed && key == LogicalKeyboardKey.slash) {
      _wildcardFocus.requestFocus();
      if (_wildcardController.text.isEmpty) {
        _wildcardController.value = const TextEditingValue(
          text: '/',
          selection: TextSelection.collapsed(offset: 1),
        );
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.backquote && (mod || !_isTyping())) {
      _toggleShell();
      return KeyEventResult.handled;
    }
    if (mod && key == LogicalKeyboardKey.enter) {
      _submitComposer(steer: true);
      return KeyEventResult.handled;
    }
    if (_isTyping() || mod) return KeyEventResult.ignored;

    final permissionKind = switch (key) {
      LogicalKeyboardKey.keyY => 'allow_once',
      LogicalKeyboardKey.keyA => 'allow_always',
      LogicalKeyboardKey.keyN => 'reject_once',
      _ => null,
    };
    if (permissionKind != null &&
        ref
            .read(terminalProvider.notifier)
            .answerPendingPermission(permissionKind)) {
      HapticFeedback.selectionClick();
      return KeyEventResult.handled;
    }

    final digit = _digitKeys.indexOf(key);
    if (digit != -1) {
      final hand = ref.read(cardTableProvider).handInReach;
      if (digit < hand.length) {
        HapticFeedback.selectionClick();
        notifier.toggleCardSelection(hand[digit].id);
      }
      return KeyEventResult.handled;
    }
    switch (key) {
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter:
        _submitComposer(steer: false);
      case LogicalKeyboardKey.escape:
        if (ref.read(cardTableProvider).isExecuting) {
          notifier.cancelExecution();
        } else {
          notifier.clearSelection();
        }
      case LogicalKeyboardKey.keyR:
        notifier.redrawHand();
      case LogicalKeyboardKey.keyD:
        if (_hoveredCard case final card?) _discard(card.id);
      case LogicalKeyboardKey.keyS:
        notifier.sortHandBySuit();
      case LogicalKeyboardKey.keyB:
        _openDeckBrowser();
      case LogicalKeyboardKey.keyF:
        _openForgeCardDialog();
      case LogicalKeyboardKey.slash:
        _wildcardFocus.requestFocus();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _pinShellEntry(ShellEntry entry) {
    final cmd = entry.command;
    ref
        .read(cardTableControllerProvider)
        .forgeCustomCard(
          title: cmd.length > 22 ? '\$ ${cmd.substring(0, 21)}…' : '\$ $cmd',
          prompt: shellEntryAsContext(entry),
          suit: CardSuit.clubs,
          subtitle: entry.failed
              ? 'Terminal · exit ${entry.exitCode}'
              : 'Terminal output',
        );
  }

  /// Builds a two-card hand from a failed command, the output as Context and
  /// a fix as Code, and plays it.
  Future<void> _askAgentToFix(
    ShellEntry entry,
    List<AgentConfig> enabledAgents,
  ) async {
    final notifier = ref.read(cardTableControllerProvider);
    notifier.clearSelection();
    _pinShellEntry(entry);
    notifier.forgeCustomCard(
      title: 'Make it pass',
      prompt:
          'The command `${entry.command}` exits with ${entry.exitCode}. '
          'Find the root cause from its output, fix it, and run '
          '`${entry.command}` again to confirm.',
      suit: CardSuit.spades,
      subtitle: 'Fix the failing command',
    );
    await _submitComposer(steer: false);
  }

  /// Throws a card away, taking it off the table first when it is in a slot,
  /// so it arcs from wherever it is into the discard pile.
  void _discard(String cardId) {
    CardAnchors.markDiscarding(cardId);
    ref.read(cardTableControllerProvider).discardCard(cardId);
  }

  AgentConfig? _resolveSelectedAgent(
    String selectedId,
    List<AgentConfig> enabledAgents,
  ) {
    if (selectedId == 'demo' || selectedId == 'local') return null;
    for (final agent in enabledAgents) {
      if (agent.id == selectedId) return agent;
    }
    return null;
  }

  /// Enter sends; Shift+Enter is a new line; Cmd+Enter steers.
  KeyEventResult _onComposerKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      _tableFocus.requestFocus();
      return KeyEventResult.handled;
    }
    if (key != LogicalKeyboardKey.enter &&
        key != LogicalKeyboardKey.numpadEnter) {
      return KeyEventResult.ignored;
    }
    final composing = _wildcardController.value.composing;
    if (composing.isValid && !composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isShiftPressed) return KeyEventResult.ignored;
    _submitComposer(steer: keyboard.isMetaPressed || keyboard.isControlPressed);
    return KeyEventResult.handled;
  }

  /// Sends what is in the composer: the picked cards with any typed note, or
  /// the typed prompt alone. While the agent works it queues, or with
  /// [steer] interrupts the agent with it.
  Future<void> _submitComposer({required bool steer}) async {
    final text = _wildcardController.text.trim();
    final table = ref.read(cardTableProvider);
    final hasCards = table.selectedCardIds.isNotEmpty;
    if (text.isEmpty && !hasCards) return;

    // "!ls" or "$ls" runs in the local shell instead of going to the agent,
    // as in Claude Code and Codex.
    if (!hasCards && (text.startsWith('!') || text.startsWith(r'$'))) {
      final command = text.substring(1).trim();
      if (command.isEmpty) return;
      if (ref.read(shellProvider).isRunning) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'The terminal is busy. Your command is still in the input.',
            ),
          ),
        );
        return;
      }
      _wildcardController.clear();
      ref.read(shellControllerProvider).run(command);
      return;
    }

    HapticFeedback.mediumImpact();
    _wildcardController.clear();
    if (!table.isExecuting || steer) setState(() => _playCount++);
    final resolved = _resolveSelectedAgent(
      table.selectedAgentId,
      ref.read(settingsProvider).enabledAgents,
    );
    final notifier = ref.read(cardTableControllerProvider);
    if (hasCards) {
      await notifier.playSelectedHand(
        resolvedAgent: resolved,
        steer: steer,
        note: text,
      );
    } else {
      await notifier.playCustomPrompt(
        text,
        resolvedAgent: resolved,
        steer: steer,
      );
    }
  }

  void _selectSampleHand() {
    final notifier = ref.read(cardTableControllerProvider);
    final hand = ref.read(cardTableProvider).hand;
    notifier.clearSelection();

    final picks = <PromptCard>[
      ?hand.where((c) => c.role == CardRole.context).firstOrNull,
      ?hand.where((c) => c.suit == CardSuit.spades).firstOrNull,
      ?hand.where((c) => c.suit == CardSuit.diamonds).firstOrNull,
    ];
    if (picks.isEmpty) picks.addAll(hand.take(3));

    for (final c in picks) {
      notifier.toggleCardSelection(c.id);
    }
  }

  /// The whole deck to pull from. From the composer's "+", a picked card
  /// goes straight into the prompt rather than only into the hand.
  void _openDeckBrowser({bool intoComposer = false}) {
    final table = ref.read(cardTableProvider);
    final notifier = ref.read(cardTableControllerProvider);
    showDeckBrowser(
      context,
      catalog: notifier.catalog,
      inHand: {for (final c in table.hand) c.id},
      discarded: table.discardPile.toSet(),
      onPull: (card) {
        final inHand = ref
            .read(cardTableProvider)
            .hand
            .any((c) => c.id == card.id);
        if (!inHand) notifier.pullCard(card);
        // Picking a card plays it: it flies from the deck to where picked
        // cards go.
        if (!ref.read(cardTableProvider).selectedCardIds.contains(card.id)) {
          notifier.toggleCardSelection(card.id);
        } else {
          CardAnchors.takeLaunch(card.id);
        }
      },
      onForge: (title) => _openForgeCardDialog(initialTitle: title),
      // Dragged out, the card joins the hand at once so the table's slots
      // and discard can take it like any other.
      onDragOut: (card) {
        if (!ref.read(cardTableProvider).hand.any((c) => c.id == card.id)) {
          notifier.pullCard(card);
        }
      },
    );
  }

  void _openForgeCardDialog({String initialTitle = ''}) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => _ForgeCardDialog(
        initialTitle: initialTitle,
        onForge: (title, prompt, suit) {
          ref
              .read(cardTableControllerProvider)
              .forgeCustomCard(
                title: title,
                prompt: prompt,
                suit: suit,
                subtitle: forgedSubtitle(prompt),
              );
        },
      ),
    );
  }

  void _copyDeckYaml(CardTableState table) {
    final yaml = CardDeck.exportDeckYaml(
      deckName: table.activeDeck.name,
      hand: table.hand,
      jokers: table.jokers,
    );
    Clipboard.setData(ClipboardData(text: yaml));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Copied ${table.activeDeck.name} as .deck.yaml',
          style: AppType.sans(size: 12.5, color: CardVisuals.inkBlack),
        ),
        backgroundColor: CardVisuals.stock,
        behavior: SnackBarBehavior.floating,
        width: 320,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(CardVisuals.controlRadius),
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _autoScrollFeed(int signature) {
    if (signature == _lastHistorySignature) return;
    _lastHistorySignature = signature;
    final c = _feedScrollController;
    final following =
        !c.hasClients || c.position.pixels >= c.position.maxScrollExtent - 120;
    if (!following) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_feedScrollController.hasClients) {
        _feedScrollController.animateTo(
          _feedScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final table = ref.watch(cardTableProvider);
    final enabledAgents = ref.watch(settingsProvider).enabledAgents;

    final sessionData = ref.watch(
      terminalProvider.select((s) {
        final active = s.sessions.firstWhere(
          (sess) => sess.id == s.activeSessionId,
        );
        return (
          history: active.history,
          status: active.statusMessage,
          workingDirectory: active.workingDirectory,
          agentName: active.activeAgentName,
        );
      }),
    );

    final history = sessionData.history;
    final lastTextLen = switch (history.lastOrNull) {
      AgentMessage m => m.text.length,
      ThoughtMessage m => m.text.length,
      ToolCallMessage m => (m.output?.length ?? 0) + m.status.index,
      _ => 0,
    };
    _autoScrollFeed(history.length * 10000 + lastTextLen);

    final hasRun = table.playedSteps.isNotEmpty || history.isNotEmpty;
    _scheduleTuck(table.jokerOffer?.joker.id);

    final shellOpen = ref.watch(shellProvider.select((s) => s.isOpen));

    final tableColumn = Column(
      children: [
        Expanded(
          child: _buildPlayfield(
            table: table,
            enabledAgents: enabledAgents,
            history: history,
            statusMessage: sessionData.status,
            workingDirectory: sessionData.workingDirectory,
            hasRun: hasRun,
          ),
        ),
        _buildComposer(table, enabledAgents, hasRun: hasRun),
      ],
    );
    final panel = ShellPanel(
      focusNode: _shellFocus,
      onPin: _pinShellEntry,
      onAskAgent: (e) => _askAgentToFix(e, enabledAgents),
    );

    return Focus(
      focusNode: _tableFocus,
      autofocus: true,
      onKeyEvent: (_, event) => _onKey(event, enabledAgents),
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => _tableFocus.requestFocus(),
        child: Scaffold(
          backgroundColor: CardVisuals.feltDeep,
          body: AnimatedContainer(
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeInOutCubic,
            // A single overhead lamp over the table.
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.15),
                radius: 1.15,
                colors: [
                  CardVisuals.feltLight,
                  CardVisuals.felt,
                  CardVisuals.feltDeep,
                ],
                stops: const [0.0, 0.55, 1.0],
              ),
            ),
            child: SafeArea(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Column(
                      children: [
                        _buildHeader(table),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              if (constraints.maxWidth < 1040) {
                                return Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    ExcludeFocus(
                                      excluding: shellOpen,
                                      child: tableColumn,
                                    ),
                                    if (shellOpen) ...[
                                      ModalBarrier(
                                        color: Colors.black38,
                                        dismissible: true,
                                        semanticsLabel: 'Close terminal',
                                        onDismiss: _toggleShell,
                                      ),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: SizedBox(
                                          width: math.min(
                                            460,
                                            constraints.maxWidth,
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              8,
                                              8,
                                              14,
                                              14,
                                            ),
                                            child: panel,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                );
                              }
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(child: tableColumn),
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    curve: Curves.easeOutCubic,
                                    width: shellOpen ? 460 : 0,
                                    child: ClipRect(
                                      child: OverflowBox(
                                        alignment: Alignment.centerLeft,
                                        minWidth: 460,
                                        maxWidth: 460,
                                        child: shellOpen
                                            ? Padding(
                                                padding:
                                                    const EdgeInsets.fromLTRB(
                                                      0,
                                                      16,
                                                      24,
                                                      14,
                                                    ),
                                                child: panel,
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  // While a card is lifted mid-session, one layer over the
                  // whole table: everything blurs back, and the only places
                  // to drop are the four numbered slots and Discard.
                  if (hasRun)
                    Positioned.fill(
                      child: ValueListenableBuilder<bool>(
                        valueListenable: CardAnchors.dragging,
                        builder: (context, dragging, _) => IgnorePointer(
                          ignoring: !dragging,
                          child: AnimatedOpacity(
                            opacity: dragging ? 1 : 0,
                            duration: const Duration(milliseconds: 200),
                            curve: Curves.easeOutCubic,
                            child: _DragSlots(
                              table: table,
                              slots: table.slotCards,
                              onPlace: (id, index) {
                                HapticFeedback.lightImpact();
                                ref
                                    .read(cardTableControllerProvider)
                                    .placeCard(id, index);
                              },
                              onDiscard: (id) {
                                HapticFeedback.mediumImpact();
                                _discard(id);
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Header: title, deck, score, repo, agent; then the Joker rail.

  Widget _buildHeader(CardTableState table) {
    final repo = table.repoSnapshot;
    final title = ref.watch(
      terminalProvider.select(
        (s) => s.sessions
            .firstWhere((x) => x.id == s.activeSessionId)
            .displayTitle,
      ),
    );
    final project = Project(
      ref.watch(
            terminalProvider.select(
              (s) => s.sessions
                  .firstWhere((x) => x.id == s.activeSessionId)
                  .workingDirectory,
            ),
          ) ??
          defaultProjectPath(),
    );

    // The top bar moves the window, as a title bar would.
    return WindowDragArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 20, 6),
        child: SizedBox(
          height: 36,
          child: Row(
            children: [
              // Title and deck take whatever is left, so the controls on the
              // right sit flush against the edge.
              Expanded(
                child: Row(
                  children: [
                    // Where you are: the project, then this session.
                    _ProjectCrumb(
                      project: project,
                      onTap: () => ref
                          .read(terminalProvider.notifier)
                          .createSession(
                            'New session',
                            workingDirectory: project.path,
                          ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '/',
                        style: AppType.sans(
                          size: 14,
                          color: CardVisuals.chalkFaint,
                        ),
                      ),
                    ),
                    Flexible(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        layoutBuilder: (current, previous) => Stack(
                          alignment: Alignment.centerLeft,
                          children: [...previous, ?current],
                        ),
                        child: Text(
                          key: ValueKey(title),
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.sans(
                            size: 14,
                            weight: FontWeight.w600,
                            color: CardVisuals.chalk,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    ScoreButton(
                      hands: HandScore.perTurn(
                        ref.watch(
                          terminalProvider.select(
                            (s) => s.sessions
                                .firstWhere((x) => x.id == s.activeSessionId)
                                .history,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Loads a moment after the table; it grows in from the left
              // of the house rules, so nothing to its right moves.
              if (repo.isGitRepo) ...[
                const SizedBox(width: 12),
                RepoChip(
                  repo: repo,
                  onCommit: () => _ask(
                    'Commit the current changes. Group them into sensible '
                    'commits if they cover more than one thing, and write clear '
                    'commit messages. Do not push.',
                  ),
                  onReview: () => _ask(
                    'Review the uncommitted changes: point out bugs, risky edits '
                    'and anything left unfinished, most important first.',
                  ),
                  onShowStatus: () =>
                      _runInShell('git status --short --branch'),
                  loadBranches: () =>
                      ref.read(cardTableControllerProvider).listBranches(),
                  onSwitch: (branch) => ref
                      .read(cardTableControllerProvider)
                      .switchBranch(branch),
                ),
              ],
              const SizedBox(width: 12),
              HouseRules(
                jokers: table.jokers,
                locked: table.lockedJokers,
                triggerCount: _playCount,
                offer: table.jokerOffer,
                onClosed: ref
                    .read(cardTableControllerProvider)
                    .declineJokerOffer,
                onOpened: () {
                  final id = table.jokerOffer?.joker.id;
                  if (id != null) setState(() => _tuckedOffer = id);
                },
                onKeepOffer: ref
                    .read(cardTableControllerProvider)
                    .acceptJokerOffer,
                onPassOffer: ref
                    .read(cardTableControllerProvider)
                    .declineJokerOffer,
                onToggle: (joker) =>
                    ref.read(cardTableControllerProvider).toggleJoker(joker.id),
              ),
              const SizedBox(width: 10),
              Tooltip(
                message: 'Toggle terminal  ⌘`',
                waitDuration: const Duration(milliseconds: 500),
                child: _HeaderIcon(
                  icon: DeckGlyph.terminal,
                  active: ref.watch(shellProvider.select((s) => s.isOpen)),
                  onTap: _toggleShell,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDeckPicker(CardTableState table) {
    final activeDeck = table.activeDeck;

    return _PaperMenu<String>(
      tooltip: 'Starter decks',
      onSelected: (value) {
        if (value == '__export_yaml__') {
          _copyDeckYaml(table);
        } else {
          ref.read(cardTableControllerProvider).selectDeck(value);
        }
      },
      items: [
        for (final deck in starterDecks)
          _paperItem(
            value: deck.id,
            title: deck.name,
            subtitle: deck.subtitle,
            checked: deck.id == activeDeck.id,
          ),
        const PopupMenuDivider(height: 9),
        if (table.progress.combos.isNotEmpty)
          PopupMenuItem<String>(
            enabled: false,
            height: 30,
            child: Text(
              'Combos found  ${table.progress.combos.length} of '
              '${ComboDetector.allNames.length}',
              style: AppType.sans(
                size: 11.5,
                color: CardVisuals.inkMutedOnStock,
              ),
            ),
          ),
        _paperItem(
          value: '__export_yaml__',
          title: 'Copy hand as .deck.yaml',
          subtitle: 'Cards and house rules, ready to commit',
        ),
      ],
      label: activeDeck.name,
    );
  }

  String _agentLabel(CardTableState table, List<AgentConfig> enabledAgents) {
    final id = table.selectedAgentId;
    return switch (id) {
      'demo' => 'Demo agent',
      'local' => 'Local shell',
      _ =>
        enabledAgents.where((a) => a.id == id).map((a) => a.name).firstOrNull ??
            id,
    };
  }

  /// The agent's own modes (e.g. Ask, Code, Plan), when it offers any.
  Widget _buildModePicker() {
    final modes = ref.watch(
      terminalProvider.select((s) {
        final active = s.sessions.firstWhere((x) => x.id == s.activeSessionId);
        return (list: active.modes, current: active.currentModeId);
      }),
    );
    if (modes.list.isEmpty) return const SizedBox.shrink();
    final current =
        modes.list.where((m) => m.id == modes.current).firstOrNull ??
        modes.list.first;

    return Padding(
      padding: EdgeInsets.zero,
      child: _PaperMenu<String>(
        tooltip: 'Agent mode',
        onPaper: true,
        icon: DeckGlyph.sliders,
        onSelected: (id) => ref.read(terminalProvider.notifier).setMode(id),
        items: [
          for (final mode in modes.list)
            _paperItem(
              value: mode.id,
              title: mode.name,
              subtitle: mode.description,
              checked: mode.id == current.id,
            ),
        ],
        label: current.name,
      ),
    );
  }

  /// One of the agent's own settings that keeps a menu of its own (its mode).
  Widget _buildConfigPicker(AcpConfigOption option) {
    return _PaperMenu<String>(
      key: ValueKey('config_${option.id}'),
      tooltip: option.name,
      onPaper: true,
      icon: switch (option.category) {
        'model' => DeckGlyph.cpu,
        'thought_level' => DeckGlyph.bulb,
        'mode' => DeckGlyph.sliders,
        _ => null,
      },
      onSelected: (value) =>
          ref.read(terminalProvider.notifier).setConfigOption(option.id, value),
      items: [
        for (final (i, value) in option.values.indexed) ...[
          if (value.group != null &&
              (i == 0 || option.values[i - 1].group != value.group))
            PopupMenuItem<String>(
              enabled: false,
              height: 26,
              child: Text(
                value.group!.toUpperCase(),
                style: AppType.sans(
                  size: 10,
                  weight: FontWeight.w600,
                  letterSpacing: 1,
                  color: CardVisuals.inkMutedOnStock,
                ),
              ),
            ),
          _paperItem(
            value: value.value,
            title: value.name,
            subtitle: value.description,
            checked: value.value == option.currentValue,
          ),
        ],
      ],
      label: option.current?.name ?? option.currentValue,
    );
  }

  List<Widget> _buildComposerSettings(
    CardTableState table,
    List<AgentConfig> enabledAgents,
  ) {
    final options = ref.watch(
      terminalProvider.select(
        (s) => s.sessions
            .firstWhere((x) => x.id == s.activeSessionId)
            .configOptions,
      ),
    );
    final hasModeOption = options.any((o) => o.category == 'mode');
    final link = ref.watch(
      terminalProvider.select((s) {
        final active = s.sessions.firstWhere((x) => x.id == s.activeSessionId);
        final error = active.history
            .whereType<SystemMessage>()
            .where((m) => m.type == StatusType.error)
            .lastOrNull;
        return (state: active.connectionState, error: error?.text);
      }),
    );
    final usesAgent =
        table.selectedAgentId != 'demo' && table.selectedAgentId != 'local';
    final linkState = !usesAgent
        ? PickerLink.none
        : switch (link.state) {
            session.ConnectionState.connecting => PickerLink.connecting,
            session.ConnectionState.error => PickerLink.failed,
            _ => PickerLink.ready,
          };
    void retry() => ref
        .read(cardTableControllerProvider)
        .warmUp(_resolveSelectedAgent(table.selectedAgentId, enabledAgents));

    return [
      ModelPicker(
        agents: [
          const PickerAgent(
            id: 'demo',
            name: 'Demo agent',
            subtitle: 'Simulated run, no API key needed',
          ),
          for (final agent in enabledAgents)
            PickerAgent(
              id: agent.id,
              name: agent.name,
              subtitle: agent.description.isNotEmpty
                  ? agent.description
                  : agent.commandLine,
            ),
          const PickerAgent(
            id: 'local',
            name: 'Local shell',
            subtitle: 'Run prompts as shell commands',
          ),
        ],
        selectedAgentId: table.selectedAgentId,
        options: linkState == PickerLink.ready
            ? [
                for (final o in options)
                  if (o.category != 'mode') o,
              ]
            : const [],
        link: linkState,
        linkError: link.error,
        onRetry: retry,
        onSelectAgent: (id) {
          final notifier = ref.read(cardTableControllerProvider);
          notifier.selectAgent(id);
          notifier.warmUp(_resolveSelectedAgent(id, enabledAgents));
        },
        onSetOption: (id, value) =>
            ref.read(terminalProvider.notifier).setConfigOption(id, value),
      ),
      if (linkState == PickerLink.ready || linkState == PickerLink.none) ...[
        for (final option in options)
          if (option.category == 'mode') _buildConfigPicker(option),
        if (!hasModeOption) _buildModePicker(),
      ],
    ];
  }

  /// The felt above the hand takes any card dropped on it as the next card in
  /// play. Cards from the slots fall through so they return to the hand.
  Widget _buildDropZone({
    required CardTableState table,
    required bool hasRun,
    required Widget child,
  }) {
    void setOver(bool value) {
      if (_dragOverTable != value) setState(() => _dragOverTable = value);
    }

    return DragTarget<CardDrag>(
      onWillAcceptWithDetails: (d) => !d.data.fromSlot,
      onMove: (_) => setOver(true),
      onLeave: (_) => setOver(false),
      onAcceptWithDetails: (details) {
        setOver(false);
        HapticFeedback.lightImpact();
        CardAnchors.justDropped = details.data.cardId;
        ref.read(cardTableControllerProvider).placeCard(details.data.cardId);
      },
      // No overlay: the composer, where the card will land, lights up.
      builder: (context, candidates, _) => child,
    );
  }

  // ---------------------------------------------------------------------------
  // Before the first run: four slots printed on the felt.

  Widget _buildTableLayout(
    CardTableState table,
    List<AgentConfig> enabledAgents,
  ) {
    final selected = table.selectedCards;
    final combo = table.currentCombo;
    if (selected.isNotEmpty) _lastCombo = (combo: combo, cards: selected);

    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        clipBehavior: Clip.none,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PlaySlots(
                slots: table.slotCards,
                inHand: {for (final c in table.hand) c.id},
                combo: combo,
                upgrade: table.currentUpgrade,
                enabled: true,
                armed: _dragOverTable,
                onPlace: (id, index) =>
                    ref.read(cardTableControllerProvider).placeCard(id, index),
                onReturn: (id) =>
                    ref.read(cardTableControllerProvider).returnCard(id),
              ),
              const SizedBox(height: 26),
              _hoverLine(
                table,
                // Out of the way while a card is lifted, too: it would show
                // through under the card in flight.
                fallback: ValueListenableBuilder<String?>(
                  valueListenable: CardAnchors.lifted,
                  builder: (context, lifted, child) => AnimatedOpacity(
                    opacity: selected.isEmpty && lifted == null ? 1 : 0,
                    duration: const Duration(milliseconds: 160),
                    child: child,
                  ),
                  child: IgnorePointer(
                    ignoring: selected.isNotEmpty,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            'Pick a card or press 1–${table.handInReach.length.clamp(1, 9)}, then Enter to play',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppType.sans(
                              size: 14,
                              color: CardVisuals.chalk,
                            ),
                          ),
                        ),
                        Text(
                          '  ·',
                          style: AppType.sans(
                            size: 12.5,
                            color: CardVisuals.chalkFaint,
                          ),
                        ),
                        TableLink(
                          label: 'Deal a sample hand',
                          onTap: _selectSampleHand,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // Fixed room for the combo, so picking the first card does not
              // push the table around.
              SizedBox(
                width: 640,
                height: 70,
                child: AnimatedOpacity(
                  opacity: selected.isEmpty ? 0 : 1,
                  duration: const Duration(milliseconds: 180),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: selected.isEmpty
                        ? (_lastCombo == null
                              ? null
                              : _ComboLine(
                                  combo: _lastCombo!.combo,
                                  cards: _lastCombo!.cards,
                                ))
                        : _ComboLine(
                            combo: combo,
                            cards: selected,
                            upgrade: table.currentUpgrade,
                          ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The hovered card's full prompt, in the line the hint uses otherwise.
  Widget _hoverLine(CardTableState table, {required Widget? fallback}) {
    return SizedBox(
      width: 640,
      height: 30,
      child: ValueListenableBuilder<PromptCard?>(
        valueListenable: _hoveredCardNotifier,
        builder: (context, card, _) {
          final index = card == null
              ? -1
              : table.handInReach.indexWhere((c) => c.id == card.id);
          final showing = card != null && index != -1;
          if (showing) _lastHoverLine = (card: card, index: index);
          final last = _lastHoverLine;
          return Stack(
            alignment: Alignment.center,
            children: [
              IgnorePointer(
                ignoring: showing,
                child: AnimatedOpacity(
                  opacity: showing ? 0 : 1,
                  duration: const Duration(milliseconds: 140),
                  child: fallback ?? const SizedBox.shrink(),
                ),
              ),
              if (last != null)
                IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: showing ? 1 : 0,
                    duration: const Duration(milliseconds: 140),
                    child: CardPromptLine(
                      card: last.card,
                      index: last.index,
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // The felt: before a run, four slots; after, the transcript with the hand
  // resting below it.

  Widget _buildPlayfield({
    required CardTableState table,
    required List<AgentConfig> enabledAgents,
    required List<ChatMessage> history,
    required String? statusMessage,
    required String? workingDirectory,
    required bool hasRun,
  }) {
    final hand = CardHand(
      cards: table.handInReach,
      selectedCardIds: table.selectedCardIds,
      isCompactDock: hasRun,
      peek: hasRun,
      sunk: hasRun,
      onCardTapped: (card) {
        _tableFocus.requestFocus();
        ref.read(cardTableControllerProvider).toggleCardSelection(card.id);
      },
      onRedraw: () => ref.read(cardTableControllerProvider).redrawHand(),
      onSort: () => ref.read(cardTableControllerProvider).sortHandBySuit(),
      onForgeCard: _openForgeCardDialog,
      freshCardIds: table.freshCardIds,
      deckLeft: table.deckLeft,
      reshuffles: table.reshuffles,
      onOpenDeck: _openDeckBrowser,
      deckPicker: _buildDeckPicker(table),
      onDiscard: (card) => _discard(card.id),
      onSeen: (card) => ref.read(cardTableControllerProvider).markSeen(card.id),
      onHoverChanged: (card) => _hoveredCardNotifier.value = card,
      onRaisedChanged: (raised) => _handRaised.value = raised,
    );

    final felt = _buildDropZone(
      table: table,
      hasRun: hasRun,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, a) =>
            FadeTransition(opacity: a, child: child),
        child: hasRun
            ? KeyedSubtree(
                key: const ValueKey('run'),
                child: _buildTranscript(
                  table: table,
                  history: history,
                  statusMessage: statusMessage,
                  workingDirectory: workingDirectory,
                ),
              )
            : KeyedSubtree(
                key: const ValueKey('table'),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 4),
                  child: _buildTableLayout(table, enabledAgents),
                ),
              ),
      ),
    );

    final Widget field = !hasRun
        ? Column(
            children: [
              Expanded(child: felt),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: hand,
              ),
            ],
          )
        : Stack(
            // The hand reaches below the playfield, behind the dock.
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: felt),
              Positioned(
                left: 0,
                right: 0,
                bottom: -CardHand.tuck,
                // Full width: the fan keeps to the dock, the piles go
                // either side of it.
                child: hand,
              ),
            ],
          );

    final notifier = ref.read(cardTableControllerProvider);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(child: field),
        if (table.moment case final moment?)
          Positioned(
            top: 46,
            left: 0,
            right: 0,
            child: Center(
              child: MomentBanner(
                key: ValueKey('moment_${moment.id}'),
                moment: moment,
                onDone: () => notifier.dismissMoment(moment.id),
              ),
            ),
          ),
        // The offer arrives as a card on the table; left alone, it tucks
        // itself into House rules (marked with a dot) instead of lingering.
        Positioned(
          top: 52,
          right: 28,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 320),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(-0.25, -0.35),
                  end: Offset.zero,
                ).animate(a),
                child: ScaleTransition(
                  scale: Tween(begin: 0.6, end: 1.0).animate(a),
                  alignment: Alignment.topLeft,
                  child: child,
                ),
              ),
            ),
            child: switch (table.jokerOffer) {
              final offer? when _tuckedOffer != offer.joker.id =>
                JokerOfferCard(
                  key: ValueKey('offer_${offer.joker.id}'),
                  offer: offer,
                  onKeep: notifier.acceptJokerOffer,
                  onPass: notifier.declineJokerOffer,
                ),
              _ => const SizedBox.shrink(key: ValueKey('no_offer')),
            },
          ),
        ),
      ],
    );
  }

  static const _readingWidth = 800.0;

  Widget _buildTranscript({
    required CardTableState table,
    required List<ChatMessage> history,
    required String? statusMessage,
    required String? workingDirectory,
  }) {
    final isWorking = table.isExecuting || statusMessage != null;
    final baseTheme = Theme.of(context);
    final feedTheme = baseTheme.copyWith(
      colorScheme: baseTheme.colorScheme.copyWith(
        surface: CardVisuals.pocket,
        surfaceContainer: const Color(0xFF16352A),
        surfaceContainerHigh: const Color(0xFF1A3B2F),
        surfaceContainerHighest: const Color(0xFF1F4436),
        onSurface: CardVisuals.chalk,
        primary: CardVisuals.chalk,
        outlineVariant: CardVisuals.chalk.withValues(alpha: 0.16),
        error: CardVisuals.alarm,
      ),
    );
    if (isWorking) {
      _liveTurnId = history.whereType<UserMessage>().lastOrNull?.id;
    }
    final items = foldToolRuns(history);
    final entries = _foldFinishedTurns(items, isWorking: isWorking);
    final turn = TurnState.from(
      history: history,
      isWorking: isWorking,
      statusMessage: statusMessage,
      stopped: table.playedSteps.any((s) => s.resultBadge == 'STOPPED'),
    );

    if (history.isEmpty) {
      return Center(
        child: Text(
          table.isExecuting ? 'Dealing the hand…' : 'Nothing played yet.',
          style: AppType.serif(
            size: 15,
            italic: true,
            color: CardVisuals.chalkFaint,
          ),
        ),
      );
    }

    return Theme(
      data: feedTheme,
      child: SelectionArea(
        child: _FeedFade(
          raised: _handRaised,
          sunk: true,
          child: ListView.builder(
            controller: _feedScrollController,
            padding: EdgeInsets.fromLTRB(24, 8, 24, CardHand.sunkReserve),
            itemCount: entries.length + 1,
            itemBuilder: (context, index) {
              final Widget child;
              if (index == entries.length) {
                // Only a live turn has a status line; a finished one ends
                // with its score instead.
                child =
                    turn.phase == TurnPhase.done ||
                        _showsItsOwnProgress(items.lastOrNull, isWorking)
                    ? const SizedBox.shrink()
                    : TurnStatusLine(turn: turn);
              } else {
                child = switch (entries[index]) {
                  final _WorkFold fold => _WorkFoldView(
                    key: ValueKey('fold_${fold.id}'),
                    fold: fold,
                    open: _openFolds.contains(fold.id),
                    onToggle: () => setState(() {
                      _openFolds.contains(fold.id)
                          ? _openFolds.remove(fold.id)
                          : _openFolds.add(fold.id);
                    }),
                    build: (item) => _buildTranscriptItem(
                      item,
                      workingDirectory,
                      isLast: false,
                      isWorking: false,
                    ),
                  ),
                  // One footer per finished turn: what it scored, and the
                  // answer's copy button on the same line.
                  final _TurnEnd end => Padding(
                    padding: const EdgeInsets.only(top: 6, bottom: 4),
                    child: Row(
                      children: [
                        if (end.score.total >= _TurnEnd.bigHand)
                          HandTally(
                            key: ValueKey('tally_${end.id}'),
                            chips: end.score.chips,
                            mult: end.score.mult,
                            chipItems: end.score.chipItems,
                            multItems: end.score.multItems,
                            animate: end.id == _liveTurnId,
                          )
                        else if (end.chipsOnly && end.score.total > 0)
                          Tooltip(
                            message: 'Chips earned this turn',
                            child: ChipBadge(
                              value: end.score.total,
                              size: 11.5,
                              gain: true,
                            ),
                          ),
                      ],
                    ),
                  ),
                  final _Answer answer => _buildTranscriptItem(
                    answer.message,
                    workingDirectory,
                    isLast: index == entries.length - 1,
                    isWorking: isWorking,
                    replyText: answer.replyText,
                  ),
                  final item => _buildTranscriptItem(
                    item,
                    workingDirectory,
                    isLast: index == entries.length - 1,
                    isWorking: isWorking,
                  ),
                };
              }
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _readingWidth),
                  child: child,
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// Like Codex: each finished turn shows its prompt, one "Worked for …"
  /// line holding everything the agent did on the way, its answer, and what
  /// it scored. The turn in progress stays fully open.
  List<Object> _foldFinishedTurns(
    List<Object> items, {
    required bool isWorking,
  }) {
    final out = <Object>[];
    final starts = [
      for (final (i, item) in items.indexed)
        if (item is UserMessage) i,
    ];
    if (starts.isEmpty) return items;
    out.addAll(items.sublist(0, starts.first));
    for (final (t, start) in starts.indexed) {
      final end = t + 1 < starts.length ? starts[t + 1] : items.length;
      final user = items[start] as UserMessage;
      final body = items.sublist(start + 1, end);
      final last = t == starts.length - 1;
      final waiting = body.any((m) => m is PermissionMessage && m.isPending);
      if ((last && isWorking) || waiting) {
        out
          ..add(user)
          ..addAll(body);
        continue;
      }
      final interrupted = body
          .whereType<SystemMessage>()
          .where((m) => m.endsTurnEarly)
          .lastOrNull;
      if (interrupted != null) {
        out.add(user);
        final activity = body.where((m) => m != interrupted).toList();
        if (activity.isNotEmpty) {
          out.add(
            _WorkFold(
              id: user.id,
              items: activity,
              took: interrupted.timestamp.difference(user.timestamp),
              tools: activity.whereType<ToolRun>().fold(
                0,
                (n, run) => n + run.calls.length,
              ),
              score: HandScore.none,
            ),
          );
        }
        out.add(interrupted);
        continue;
      }
      var cut = body.length;
      while (cut > 0 && body[cut - 1] is AgentMessage) {
        cut--;
      }
      final work = body.sublist(0, cut);
      final answer = body.sublist(cut).cast<AgentMessage>();
      final flat = <ChatMessage>[
        for (final item in body)
          if (item is ToolRun) ...item.calls else if (item is ChatMessage) item,
      ];
      final score = HandScore.ofTurn(
        flat,
        activeRules: user.activeRules,
        hand: user.hand,
      );
      out.add(user);
      if (work.isNotEmpty) {
        final finished = flat.isEmpty ? user.timestamp : flat.last.timestamp;
        out.add(
          _WorkFold(
            id: user.id,
            items: work,
            took: finished.difference(user.timestamp),
            tools: flat.whereType<ToolCallMessage>().length,
            score: score,
          ),
        );
      }
      final replyText = answer
          .map((m) => m.text.trim())
          .where((t) => t.isNotEmpty)
          .join('\n\n');
      for (final (i, m) in answer.indexed) {
        out.add(
          _Answer(m, replyText: i == answer.length - 1 ? replyText : null),
        );
      }
      // A footer only when it has something to say: a big hand's sum, the
      // copy button, or (with no work line to carry it) a small hand's chips.
      final big = score.total >= _TurnEnd.bigHand;
      if (body.isNotEmpty && (big || (work.isEmpty && score.total > 0))) {
        out.add(
          _TurnEnd(
            id: user.id,
            replyText: replyText,
            score: score,
            chipsOnly: !big && work.isEmpty,
          ),
        );
      }
    }
    return out;
  }

  /// A live thought or a running tool already says what is happening.
  bool _showsItsOwnProgress(Object? last, bool isWorking) =>
      isWorking &&
      (last is ThoughtMessage ||
          (last is ToolRun &&
              last.calls.last.status == ToolCallStatus.running));

  Widget _buildTranscriptItem(
    Object item,
    String? workingDirectory, {
    required bool isLast,
    required bool isWorking,
    String? replyText,
  }) {
    if (item is ToolRun) {
      return ActivityLine(
        key: ValueKey(item.calls.first.id),
        calls: item.calls,
      );
    }
    return _buildMessageItem(
      item as ChatMessage,
      workingDirectory,
      isLast: isLast,
      isWorking: isWorking,
      replyText: replyText,
    );
  }

  Widget _buildMessageItem(
    ChatMessage item,
    String? workingDirectory, {
    required bool isLast,
    required bool isWorking,
    String? replyText,
  }) {
    if (item is UserMessage) {
      return PromptBubble(key: ValueKey(item.id), message: item);
    }

    if (item is PlanMessage) {
      return PlanWidget(items: item.items, live: isWorking);
    }

    if (item is ThoughtMessage) {
      return ThoughtBlock(
        key: ValueKey(item.id),
        thought: item,
        live: isLast && isWorking,
      );
    }

    if (item is PermissionMessage) {
      return PermissionSlip(
        key: ValueKey(item.id),
        message: item,
        onAnswer: (optionId) {
          ref
              .read(terminalProvider.notifier)
              .resolvePermission(item.id, optionId);
          _tableFocus.requestFocus();
        },
      );
    }

    if (item is ToolCallMessage) {
      return ToolCallCard(
        toolName: item.toolName,
        status: item.status,
        output: item.output,
      );
    }

    if (item is SystemMessage) {
      // The turn's status line already says it was stopped.
      if (item.text.trim() == 'Stopped.') return const SizedBox.shrink();
      return Align(
        alignment: Alignment.centerLeft,
        child: EphemeralStatusWidget(text: item.text, type: item.type),
      );
    }

    if (item is AgentMessage) {
      return RichMessageBubble(
        content: item.text,
        isUser: false,
        timestamp: item.timestamp,
        workingDirectory: workingDirectory,
        // The turn's "Worked for" line already says how long it took.
        thinkingDuration: null,
        showActions: replyText != null,
        copyText: replyText,
      );
    }

    return const SizedBox.shrink();
  }

  // ---------------------------------------------------------------------------

  Widget _buildComposer(
    CardTableState table,
    List<AgentConfig> enabledAgents, {
    required bool hasRun,
  }) {
    final notifier = ref.read(cardTableControllerProvider);
    final cards = table.selectedCards;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _readingWidth),
          child: Column(
            key: CardAnchors.dockKey,
            mainAxisSize: MainAxisSize.min,
            children: [
              // A started goal docks above; a suggested one waits in the
              // toolbar, so the hand, a strip and the composer don't stack.
              if (table.goal case final goal?
                  when table.goalRun?.goalId == goal.id)
                GoalBar(
                  goal: goal,
                  run: table.goalRun,
                  cleared: table.progress.goalsCleared,
                  onStart: () => notifier.startGoal(
                    resolvedAgent: _resolveSelectedAgent(
                      table.selectedAgentId,
                      enabledAgents,
                    ),
                  ),
                  onPause: notifier.pauseGoal,
                  onResume: notifier.resumeGoal,
                  onStop: notifier.stopGoal,
                  onSwap: notifier.swapGoal,
                ),
              _buildDropZone(
                table: table,
                hasRun: hasRun,
                child: ValueListenableBuilder<bool>(
                  valueListenable: CardAnchors.dragging,
                  builder: (context, dragging, _) => Composer(
                    controller: _wildcardController,
                    focusNode: _wildcardFocus,
                    cards: cards,
                    combo: cards.isEmpty ? null : table.currentCombo,
                    queue: table.queue,
                    queuePaused: table.queuePaused,
                    busy: table.isExecuting,
                    agentLabel: _agentLabel(table, enabledAgents),
                    settings: _buildComposerSettings(table, enabledAgents),
                    goal: switch (table.goal) {
                      final goal? when table.goalRun?.goalId != goal.id =>
                        SuggestedGoal(
                          goal: goal,
                          onStart: () => notifier.startGoal(
                            resolvedAgent: _resolveSelectedAgent(
                              table.selectedAgentId,
                              enabledAgents,
                            ),
                          ),
                          onSwap: notifier.swapGoal,
                        ),
                      _ => null,
                    },
                    onSubmit: ({required bool steer}) =>
                        _submitComposer(steer: steer),
                    onStop: notifier.cancelExecution,
                    onRemoveCard: notifier.returnCard,
                    onSendQueuedNow: notifier.sendQueuedNow,
                    onRemoveQueued: notifier.removeQueued,
                    onResumeQueue: notifier.resumeQueue,
                    onAddCard: () => _openDeckBrowser(intoComposer: true),
                    inHand: {for (final c in table.hand) c.id},
                    cardsFromHand: hasRun,
                    armed: hasRun && _dragOverTable,
                    dragActive: hasRun && dragging,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------

/// The four places a lifted card can be played, numbered in play order,
/// and a place to discard it, over the whole table blurred back.
class _DragSlots extends StatelessWidget {
  final CardTableState table;
  final List<PromptCard?> slots;
  final void Function(String cardId, int index) onPlace;
  final ValueChanged<String> onDiscard;

  const _DragSlots({
    required this.table,
    required this.slots,
    required this.onPlace,
    required this.onDiscard,
  });

  @override
  Widget build(BuildContext context) {
    // Opaque, so nothing underneath takes the drop: let go anywhere but a
    // slot and the card goes back to the hand.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const _ProgressiveBlur(),
          // The card in hand, read out at the bottom: what it is, what it
          // tells the agent, and the hand it would make.
          Positioned(
            left: 0,
            right: 0,
            bottom: 28,
            child: Center(
              child: ValueListenableBuilder<String?>(
                valueListenable: CardAnchors.lifted,
                builder: (context, id, _) {
                  final card = table.hand.where((c) => c.id == id).firstOrNull;
                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 160),
                    child: card == null
                        ? const SizedBox.shrink()
                        : _LiftedCardInfo(
                            key: ValueKey(card.id),
                            card: card,
                            table: table,
                          ),
                  );
                },
              ),
            ),
          ),
          Align(
            alignment: Alignment.center,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Drop it in a slot',
                  style: AppType.serif(
                    size: 22,
                    weight: FontWeight.w500,
                    color: CardVisuals.chalk,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Cards play left to right. Let go anywhere else to put '
                  'it back.',
                  style: AppType.sans(
                    size: 12.5,
                    color: CardVisuals.chalkMuted,
                  ),
                ),
                const SizedBox(height: 22),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, card) in slots.indexed)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        child: _DragSlot(
                          number: i + 1,
                          card: card,
                          next: i == slots.indexWhere((c) => c == null),
                          onPlace: (id) => onPlace(id, i),
                        ),
                      ),
                    const SizedBox(width: 34),
                    _DiscardSpot(onDiscard: onDiscard),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The lifted card, spelled out: its role and title, the prompt it gives
/// the agent, and the hand it makes with the cards already picked.
class _LiftedCardInfo extends StatelessWidget {
  final PromptCard card;
  final CardTableState table;

  const _LiftedCardInfo({super.key, required this.card, required this.table});

  @override
  Widget build(BuildContext context) {
    final picked = table.selectedCards.where((c) => c.id != card.id).toList();
    final combo = ComboDetector.evaluate([...picked, card], table.activeJokers);
    final ink = CardVisuals.ink(card.suit);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 620),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        decoration: BoxDecoration(
          color: CardVisuals.stock,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.4),
              blurRadius: 30,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  card.rank.symbol,
                  style: AppType.serif(
                    size: 16,
                    weight: FontWeight.w700,
                    color: ink,
                  ),
                ),
                const SizedBox(width: 4),
                SuitPip(suit: card.suit, size: 11, color: ink),
                const SizedBox(width: 10),
                Text(
                  card.title,
                  style: AppType.serif(
                    size: 17,
                    weight: FontWeight.w600,
                    color: CardVisuals.inkBlack,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  CardVisuals.suitRole(card.suit).toUpperCase(),
                  style: AppType.sans(
                    size: 10,
                    weight: FontWeight.w700,
                    letterSpacing: 1.2,
                    color: CardVisuals.inkMutedOnStock,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              card.prompt.trim(),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppType.sans(
                size: 13,
                color: CardVisuals.inkBlack.withValues(alpha: 0.8),
              ).copyWith(height: 1.45),
            ),
            // Only worth saying when it builds a hand with what's picked:
            // which cards it joins and what the hand is worth.
            if (picked.isNotEmpty && combo.baseMultiplier > 1) ...[
              const SizedBox(height: 12),
              Text.rich(
                TextSpan(
                  style: AppType.sans(
                    size: 12.5,
                    color: CardVisuals.inkMutedOnStock,
                  ),
                  children: [
                    TextSpan(text: 'With ${_joinTitles(picked)}, it makes '),
                    TextSpan(
                      text: combo.name,
                      style: AppType.serif(
                        size: 13.5,
                        weight: FontWeight.w600,
                        color: CardVisuals.inkBlack,
                      ),
                    ),
                    const TextSpan(text: '  '),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.middle,
                      child: MultBadge(combo: combo),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// "Git Diff", "Git Diff and Patch Bug", "Git Diff, Patch Bug and Add Tests".
String _joinTitles(List<PromptCard> cards) {
  final t = [for (final c in cards) c.title];
  return t.length < 2
      ? t.join()
      : '${t.sublist(0, t.length - 1).join(', ')} and ${t.last}';
}

/// A blur that deepens toward the bottom, where the hand and dock are,
/// under a tint that does the same: side-by-side bands of increasing blur.
class _ProgressiveBlur extends StatelessWidget {
  const _ProgressiveBlur();

  @override
  Widget build(BuildContext context) {
    // Each band blurs only its own strip; stacked, they compounded.
    const bands = [1.0, 2.0, 3.5, 5.0, 7.0, 9.0];
    return LayoutBuilder(
      builder: (context, c) {
        final h = c.maxHeight;
        return Stack(
          children: [
            for (final (i, sigma) in bands.indexed)
              Positioned(
                left: 0,
                right: 0,
                top: h * i / bands.length,
                height: h / bands.length + 0.5,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      CardVisuals.feltDeep.withValues(alpha: 0.35),
                      Color.lerp(
                        CardVisuals.feltDeep,
                        Colors.black,
                        0.4,
                      )!.withValues(alpha: 0.75),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _DragSlot extends StatelessWidget {
  final int number;
  final PromptCard? card;
  final ValueChanged<String> onPlace;

  /// The first open slot: where the card lands if it simply plays next.
  final bool next;

  const _DragSlot({
    this.number = 0,
    this.card,
    this.next = false,
    required this.onPlace,
  });

  static const w = 96.0;
  static const h = 134.0;

  @override
  Widget build(BuildContext context) {
    return DragTarget<CardDrag>(
      onWillAcceptWithDetails: (d) => d.data.cardId != card?.id,
      onAcceptWithDetails: (d) => onPlace(d.data.cardId),
      builder: (context, candidates, _) {
        final over = candidates.isNotEmpty;
        final card = this.card;
        return AnimatedScale(
          scale: over ? 1.08 : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: w,
            height: h,
            decoration: BoxDecoration(
              color: over
                  ? CardVisuals.gold.withValues(alpha: 0.2)
                  : next
                  ? CardVisuals.chalk.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.25),
              borderRadius: BorderRadius.circular(CardVisuals.cardRadius + 2),
              border: Border.all(
                color: over
                    ? CardVisuals.gold
                    : next
                    ? CardVisuals.chalk.withValues(alpha: 0.75)
                    : CardVisuals.chalk.withValues(alpha: 0.35),
                width: over ? 2 : 1.2,
              ),
              boxShadow: over
                  ? [
                      BoxShadow(
                        color: CardVisuals.gold.withValues(alpha: 0.35),
                        blurRadius: 20,
                      ),
                    ]
                  : null,
            ),
            child: card == null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$number',
                        style: AppType.serif(
                          size: 34,
                          weight: FontWeight.w600,
                          color: over
                              ? CardVisuals.gold
                              : next
                              ? CardVisuals.chalk
                              : CardVisuals.chalk.withValues(alpha: 0.5),
                        ),
                      ),
                      if (next) ...[
                        const SizedBox(height: 2),
                        Text(
                          'PLAYS NEXT',
                          style: AppType.sans(
                            size: 9,
                            weight: FontWeight.w700,
                            letterSpacing: 1.2,
                            color: CardVisuals.chalkMuted,
                          ),
                        ),
                      ],
                    ],
                  )
                : Stack(
                    alignment: Alignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(5),
                        child: AnimatedOpacity(
                          opacity: over ? 0.35 : 1,
                          duration: const Duration(milliseconds: 140),
                          child: FittedBox(child: PlayingCard(card: card)),
                        ),
                      ),
                      // Says what letting go will do: the two trade places.
                      AnimatedOpacity(
                        opacity: over ? 1 : 0,
                        duration: const Duration(milliseconds: 140),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: CardVisuals.feltDeep.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: CardVisuals.gold),
                          ),
                          child: Text(
                            'Swap',
                            style: AppType.sans(
                              size: 12,
                              weight: FontWeight.w600,
                              color: CardVisuals.gold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        );
      },
    );
  }
}

/// Where a lifted card can be thrown away instead of played. It is drawn
/// hollow and dashed, unlike the solid play slots, so it never reads as a
/// fifth place to play.
class _DiscardSpot extends StatelessWidget {
  final ValueChanged<String> onDiscard;
  const _DiscardSpot({required this.onDiscard});

  static const _ember = Color(0xFFE8857D);

  @override
  Widget build(BuildContext context) {
    return DragTarget<CardDrag>(
      onAcceptWithDetails: (d) => onDiscard(d.data.cardId),
      builder: (context, candidates, _) {
        final over = candidates.isNotEmpty;
        final ink = over ? _ember : CardVisuals.chalk.withValues(alpha: 0.5);
        // Same size and line as the play slots, with its name inside, so
        // the row reads as one row.
        return AnimatedScale(
          scale: over ? 1.08 : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutBack,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: over ? 1 : 0),
            duration: const Duration(milliseconds: 160),
            builder: (context, t, _) => CustomPaint(
              painter: _DashedSlotPainter(
                color: Color.lerp(
                  CardVisuals.chalk.withValues(alpha: 0.35),
                  _ember,
                  t,
                )!,
                fill: _ember.withValues(alpha: 0.14 * t),
                dashed: t < 0.5,
              ),
              child: SizedBox(
                width: _DragSlot.w,
                height: _DragSlot.h,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Transform.rotate(
                      // The lid tips open as the card comes over.
                      angle: -0.25 * t,
                      child: DeckIcon(DeckGlyph.trash, size: 24, color: ink),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Discard',
                      style: AppType.sans(
                        size: 12,
                        weight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _DashedSlotPainter extends CustomPainter {
  final Color color;
  final Color fill;
  final bool dashed;
  const _DashedSlotPainter({
    required this.color,
    required this.fill,
    required this.dashed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.75),
      const Radius.circular(CardVisuals.cardRadius + 2),
    );
    canvas.drawRRect(rrect, Paint()..color = fill);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = dashed ? 1.5 : 2
      ..color = color;
    if (!dashed) {
      canvas.drawRRect(rrect, paint);
      return;
    }
    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 11) {
        canvas.drawPath(metric.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedSlotPainter old) =>
      old.color != color || old.fill != fill || old.dashed != dashed;
}

/// Everything a finished turn did before answering, folded into one line.
class _WorkFold {
  final String id;
  final List<Object> items;
  final Duration took;
  final int tools;
  final HandScore score;
  const _WorkFold({
    required this.id,
    required this.items,
    required this.took,
    required this.tools,
    this.score = HandScore.none,
  });
}

/// A finished turn's answer message; its copy button sits on the turn's
/// score line.
class _Answer {
  final AgentMessage message;

  /// The whole answer's text, on its last message, for the hover copy.
  final String? replyText;
  const _Answer(this.message, {this.replyText});
}

/// What a finished turn scored.
class _TurnEnd {
  /// From this many chips a hand shows its whole sum; smaller ones just
  /// note their chips on the "Worked for" line.
  static const bigHand = 200;

  final String id;
  final HandScore score;

  /// A small hand with no work line: show only its chips here.
  final bool chipsOnly;

  /// The turn's answer, for the copy button on the same line as the score.
  final String replyText;
  const _TurnEnd({
    required this.id,
    required this.score,
    this.replyText = '',
    this.chipsOnly = false,
  });
}

class _WorkFoldView extends StatefulWidget {
  final _WorkFold fold;
  final bool open;
  final VoidCallback onToggle;
  final Widget Function(Object item) build;

  const _WorkFoldView({
    super.key,
    required this.fold,
    required this.open,
    required this.onToggle,
    required this.build,
  });

  @override
  State<_WorkFoldView> createState() => _WorkFoldViewState();
}

class _WorkFoldViewState extends State<_WorkFoldView> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final fold = widget.fold;
    final secs = fold.took.inSeconds;
    final label = secs < 1
        ? 'Worked briefly'
        : 'Worked for ${formatSeconds(fold.took)}';
    final color = CardVisuals.chalk.withValues(alpha: _hovered ? 0.85 : 0.5);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onToggle,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: AppType.sans(size: 13, color: color)),
                    if (fold.score.total > 0 &&
                        fold.score.total < _TurnEnd.bigHand) ...[
                      Text(
                        '  ·  ',
                        style: AppType.sans(
                          size: 13,
                          color: CardVisuals.chalk.withValues(alpha: 0.32),
                        ),
                      ),
                      Tooltip(
                        message: 'Chips earned this turn',
                        child: Opacity(
                          opacity: 0.8,
                          child: ChipBadge(
                            value: fold.score.total,
                            size: 11,
                            gain: true,
                          ),
                        ),
                      ),
                    ],
                    if (fold.tools > 0)
                      Text(
                        '  ·  ${fold.tools == 1 ? '1 tool' : '${fold.tools} tools'}',
                        style: AppType.sans(
                          size: 13,
                          color: CardVisuals.chalk.withValues(alpha: 0.32),
                        ),
                      ),
                    const SizedBox(width: 4),
                    AnimatedRotation(
                      turns: widget.open ? 0.25 : 0,
                      duration: const Duration(milliseconds: 160),
                      child: DeckIcon(
                        DeckGlyph.chevronRight,
                        size: 13,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topLeft,
            child: widget.open
                ? Padding(
                    padding: const EdgeInsets.only(top: 2, bottom: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final item in fold.items) widget.build(item),
                        // Opened, a small hand shows how its chips were
                        // won; a big one already shows that below.
                        if (fold.score.total > 0 &&
                            fold.score.total < _TurnEnd.bigHand)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: HandTally(
                                chips: fold.score.chips,
                                mult: fold.score.mult,
                                chipItems: fold.score.chipItems,
                                multItems: fold.score.multItems,
                              ),
                            ),
                          ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Fades the transcript out where the hand rests over it, and further while
/// the hand is raised, so text never shows between the cards. The fade is a
/// mask on the text itself, so the table's lighting shows through untouched.
class _FeedFade extends StatelessWidget {
  final ValueListenable<bool> raised;
  final bool sunk;
  final Widget child;
  const _FeedFade({
    required this.raised,
    required this.sunk,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: raised,
      builder: (context, up, child) => TweenAnimationBuilder<double>(
        tween: Tween(end: up || !sunk ? 240 : 134),
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        builder: (context, fade, child) => ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) {
            final h = bounds.height <= 0 ? 1.0 : bounds.height;
            final top = (14 / h).clamp(0.0, 0.2);
            // A long, gentle fade that ends just where the cards begin.
            final solid = (1 - (fade - 60) / h).clamp(top, 1.0);
            final bottom = (solid - 48 / h).clamp(top, solid);
            return LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: const [
                Color(0x00000000),
                Color(0xFF000000),
                Color(0xFF000000),
                Color(0x00000000),
              ],
              stops: [0, top, bottom, solid],
            ).createShader(bounds);
          },
          child: child,
        ),
        child: child,
      ),
      child: child,
    );
  }
}

/// A menu row printed on card stock: a title, an optional line under it,
/// and a check when it is the current choice.
PopupMenuItem<T> _paperItem<T>({
  required T value,
  required String title,
  String? subtitle,
  bool checked = false,
  Widget? leading,
}) {
  return PopupMenuItem<T>(
    value: value,
    padding: EdgeInsets.zero,
    height: 0,
    child: _PaperMenuRow(
      title: title,
      subtitle: subtitle,
      checked: checked,
      leading: leading,
    ),
  );
}

class _PaperMenuRow extends StatefulWidget {
  final String title;
  final String? subtitle;
  final bool checked;
  final Widget? leading;

  const _PaperMenuRow({
    required this.title,
    required this.subtitle,
    required this.checked,
    this.leading,
  });

  @override
  State<_PaperMenuRow> createState() => _PaperMenuRowState();
}

class _PaperMenuRowState extends State<_PaperMenuRow> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final subtitle = widget.subtitle;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 90),
        margin: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
        padding: const EdgeInsets.fromLTRB(11, 7, 10, 7),
        decoration: BoxDecoration(
          color: _hovered
              ? CardVisuals.inkBlack.withValues(alpha: 0.085)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          children: [
            if (widget.leading case final leading?) ...[
              leading,
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.title,
                    style: AppType.sans(
                      size: 13,
                      weight: FontWeight.w500,
                      color: CardVisuals.inkBlack,
                    ),
                  ),
                  if (subtitle != null && subtitle.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppType.sans(
                        size: 11.5,
                        color: CardVisuals.inkMutedOnStock,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 14,
              child: widget.checked
                  ? const DeckIcon(
                      DeckGlyph.check,
                      size: 15,
                      weight: 2.2,
                      color: CardVisuals.inkRed,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// The project in the top bar's breadcrumb. Clicking it starts a new
/// session there; nothing is kept until something is sent in it.
class _ProjectCrumb extends StatefulWidget {
  final Project project;
  final VoidCallback onTap;
  const _ProjectCrumb({required this.project, required this.onTap});

  @override
  State<_ProjectCrumb> createState() => _ProjectCrumbState();
}

class _ProjectCrumbState extends State<_ProjectCrumb> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = _hovered ? CardVisuals.chalk : CardVisuals.chalkMuted;
    return Tooltip(
      message: 'New session in ${widget.project.name}',
      waitDuration: const Duration(milliseconds: 500),
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: _hovered
                  ? CardVisuals.chalk.withValues(alpha: 0.08)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ProjectIcon(project: widget.project, size: 16),
                const SizedBox(width: 7),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 180),
                  child: Text(
                    widget.project.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppType.sans(
                      size: 14,
                      weight: FontWeight.w500,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A text label that opens a cream paper menu. [onPaper] inks the label for
/// sitting on card stock instead of the felt.
class _PaperMenu<T> extends StatefulWidget {
  final String label;
  final String tooltip;
  final List<PopupMenuEntry<T>> items;
  final ValueChanged<T> onSelected;
  final bool onPaper;
  final DeckGlyph? icon;

  /// Drawn before the label in place of [icon], e.g. an agent's mark.
  final Widget? leading;

  const _PaperMenu({
    super.key,
    required this.label,
    required this.tooltip,
    required this.items,
    required this.onSelected,
    this.onPaper = false,
    this.icon,
    this.leading,
  });

  @override
  State<_PaperMenu<T>> createState() => _PaperMenuState<T>();
}

class _PaperMenuState<T> extends State<_PaperMenu<T>> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = widget.onPaper
        ? (_hovered ? CardVisuals.inkBlack : CardVisuals.inkMutedOnStock)
        : (_hovered ? CardVisuals.chalk : CardVisuals.chalkMuted);
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        hoverColor: Colors.transparent,
        highlightColor: CardVisuals.inkBlack.withValues(alpha: 0.05),
        splashFactory: NoSplash.splashFactory,
        dividerTheme: DividerThemeData(
          color: CardVisuals.stockEdge,
          thickness: 1,
          space: 9,
        ),
      ),
      child: _buildMenu(color),
    );
  }

  Widget _buildMenu(Color color) {
    return PopupMenuButton<T>(
      tooltip: widget.tooltip,
      color: CardVisuals.stock,
      elevation: 8,
      offset: Offset(0, widget.onPaper ? -8 : 30),
      position: widget.onPaper
          ? PopupMenuPosition.over
          : PopupMenuPosition.under,
      menuPadding: const EdgeInsets.symmetric(vertical: 5),
      popUpAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 160),
        reverseDuration: Duration(milliseconds: 90),
      ),
      constraints: const BoxConstraints(minWidth: 260, maxWidth: 340),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CardVisuals.controlRadius),
      ),
      onSelected: widget.onSelected,
      itemBuilder: (_) => widget.items,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: widget.onPaper
              ? const EdgeInsets.fromLTRB(7, 4, 4, 4)
              : const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: widget.onPaper && _hovered
                ? CardVisuals.inkBlack.withValues(alpha: 0.06)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.leading case final leading?) ...[
                leading,
                const SizedBox(width: 7),
              ] else if (widget.icon case final icon?) ...[
                DeckIcon(icon, size: 13, color: color),
                const SizedBox(width: 5),
              ],
              Text(
                widget.label,
                style: AppType.sans(
                  size: widget.onPaper ? 12 : 13,
                  weight: widget.onPaper ? FontWeight.w500 : FontWeight.w400,
                  color: color,
                ),
              ),
              const SizedBox(width: 2),
              DeckIcon(DeckGlyph.chevronDown, size: 14, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

/// Four card-sized outlines printed on the felt. A card goes in whichever
/// slot it is dropped on; dropping onto a filled slot trades the two.
class _PlaySlots extends StatefulWidget {
  final List<PromptCard?> slots;

  /// Cards still in the hand; only those fly back when taken off a slot.
  final Set<String> inHand;
  final HandCombo combo;

  /// The suit that would most improve the hand, hinted on the next open
  /// slot.
  final ComboUpgrade? upgrade;
  final bool enabled;
  final void Function(String cardId, int index) onPlace;
  final ValueChanged<String> onReturn;

  /// A card is being dragged somewhere over the table.
  final bool armed;

  const _PlaySlots({
    required this.slots,
    required this.inHand,
    required this.combo,
    this.upgrade,
    required this.onPlace,
    required this.onReturn,
    this.enabled = true,
    this.armed = false,
  });

  // The size cards are in the hand, so a played card doesn't shrink.
  static const double slotWidth = PlayingCard.standardWidth;
  static const double slotHeight =
      slotWidth * PlayingCard.standardHeight / PlayingCard.standardWidth;
  static const double gap = 18;

  @override
  State<_PlaySlots> createState() => _PlaySlotsState();
}

class _PlaySlotsState extends State<_PlaySlots> {
  int? _over;

  int get _firstOpen => widget.slots.indexWhere((c) => c == null);

  /// A card taken off the table flies back to its place in the hand from
  /// wherever it is right now, mid-animation or not.
  @override
  void didUpdateWidget(_PlaySlots oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = {for (final c in widget.slots) ?c?.id};
    for (final card in oldWidget.slots) {
      if (card == null || now.contains(card.id)) continue;
      final dropped = CardAnchors.takeDrop(card.id);
      if (CardAnchors.takeLanded(card.id) ||
          CardAnchors.isDiscarding(card.id)) {
        continue;
      }
      if (!widget.inHand.contains(card.id)) {
        final at = CardAnchors.slotRectOf(card.id);
        if (at != null) {
          CardAnchors.flyAway(
            context,
            from: at,
            child: _SlotFace(card: card),
          );
        }
        continue;
      }
      final from = dropped ?? CardAnchors.slotRectOf(card.id);
      if (from == null) continue;
      CardAnchors.flyHome(
        context,
        id: card.id,
        from: from,
        child: PlayingCard(card: card),
      );
    }
  }

  static double _x(int i) => i * (_PlaySlots.slotWidth + _PlaySlots.gap);

  void _setOver(int? i) {
    if (_over != i) setState(() => _over = i);
  }

  @override
  Widget build(BuildContext context) {
    final slots = widget.slots;
    final combo = widget.combo;
    final shareContext =
        combo.contextCards.isNotEmpty && combo.actionCards.isNotEmpty;

    // One card is just a card: no "step 1" under it.
    final placed = slots.whereType<PromptCard>().length;
    String captionFor(PromptCard card) {
      if (placed < 2) return '';
      if (shareContext && card.role == CardRole.context) return 'shared';
      final stepIndex = combo.actionCards.indexOf(card);
      return stepIndex >= 0 ? 'step ${stepIndex + 1}' : 'step';
    }

    const w = _PlaySlots.slotWidth;
    const h = _PlaySlots.slotHeight;
    final count = slots.length;

    // What the next open slot suggests: context to open a hand, since
    // every step shares it; after that, the suit that would improve it.
    CardSuit? hintFor(int i) {
      if (i != _firstOpen) return null;
      if (placed == 0) return CardSuit.clubs;
      final next = widget.upgrade;
      if (next == null || next.anySuit) return null;
      return next.suit;
    }

    return SizedBox(
      width: _x(count - 1) + w,
      height: h + 8 + 14,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < count; i++)
            Positioned(
              left: _x(i),
              top: 0,
              width: w,
              height: h,
              child: AnimatedScale(
                scale: _over == i && slots[i] == null ? 1.06 : 1,
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutBack,
                child: CustomPaint(
                  // While a card is up, the first open slot is drawn
                  // brightest: dropped anywhere on the felt, it lands there.
                  painter: _SlotOutlinePainter(
                    strength: _over == i
                        ? 1
                        : widget.armed
                        ? (i == _firstOpen ? 1 : 0.6)
                        : 0,
                  ),
                  child: Center(
                    child: ValueListenableBuilder<String?>(
                      valueListenable: CardAnchors.lifted,
                      builder: (context, lifted, _) {
                        final open = slots[i] == null || slots[i]!.id == lifted;
                        return AnimatedScale(
                          scale: open ? 1 : 0.7,
                          duration: Duration(milliseconds: open ? 220 : 120),
                          curve: open ? Curves.easeOutBack : Curves.easeIn,
                          child: AnimatedOpacity(
                            opacity: open ? 1 : 0,
                            duration: Duration(milliseconds: open ? 140 : 90),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${i + 1}',
                                  style: AppType.serif(
                                    size: 24,
                                    color: widget.armed && i == _firstOpen
                                        ? CardVisuals.chalk.withValues(
                                            alpha: 0.6,
                                          )
                                        : CardVisuals.chalk.withValues(
                                            alpha: _over == i ? 0.5 : 0.2,
                                          ),
                                  ),
                                ),
                                AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 200),
                                  child: switch (hintFor(i)) {
                                    final suit? => _SlotHint(
                                      key: ValueKey(suit),
                                      suit: suit,
                                    ),
                                    null => const SizedBox(height: 30),
                                  },
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          for (var i = 0; i < count; i++)
            if (slots[i] case final card?)
              AnimatedPositioned(
                key: ValueKey('slot_${card.id}'),
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                left: _x(i),
                top: 0,
                child: Column(
                  children: [
                    AnimatedScale(
                      scale: _over == i ? 0.94 : 1,
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      child: TableDraggable(
                        ghost: false,
                        data: CardDrag(card.id, fromSlot: true),
                        enabled: widget.enabled,
                        feedback: _SlotFace(card: card),
                        landing: PlayingCard(card: card),
                        onDroppedOutside: () => widget.onReturn(card.id),
                        // Click to put it back in the hand; drag to move
                        // it to another slot.
                        child: MouseRegion(
                          cursor: widget.enabled
                              ? SystemMouseCursors.click
                              : SystemMouseCursors.basic,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: widget.enabled
                                ? () {
                                    HapticFeedback.selectionClick();
                                    widget.onReturn(card.id);
                                  }
                                : null,
                            child: FlyInFromHand(
                              cardId: card.id,
                              child: CardAnchor(
                                id: card.id,
                                slot: true,
                                card: card,
                                child: _SlotFace(card: card),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 14,
                      child: Text(
                        captionFor(card).toUpperCase(),
                        style: AppType.sans(
                          size: 10,
                          weight: FontWeight.w600,
                          letterSpacing: 1.1,
                          color: CardVisuals.chalkFaint,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          // Drop zones on top; they take drags but let taps and pickups
          // through to the cards underneath.
          for (var i = 0; i < count; i++)
            Positioned(
              left: _x(i) - _PlaySlots.gap / 2,
              top: -8,
              width: w + _PlaySlots.gap,
              height: h + 16,
              child: DragTarget<CardDrag>(
                hitTestBehavior: HitTestBehavior.translucent,
                onWillAcceptWithDetails: (_) => widget.enabled,
                onMove: (_) => _setOver(i),
                onLeave: (_) {
                  if (_over == i) _setOver(null);
                },
                onAcceptWithDetails: (details) {
                  HapticFeedback.lightImpact();
                  _setOver(null);
                  if (!details.data.fromSlot) {
                    CardAnchors.justDropped = details.data.cardId;
                  }
                  widget.onPlace(details.data.cardId, i);
                },
                builder: (context, _, _) => const SizedBox.expand(),
              ),
            ),
        ],
      ),
    );
  }
}

/// A faint suit and the role it plays, printed on an empty slot like the
/// markings on a card table.
class _SlotHint extends StatelessWidget {
  final CardSuit suit;
  const _SlotHint({super.key, required this.suit});

  @override
  Widget build(BuildContext context) {
    final color = CardVisuals.chalk.withValues(alpha: 0.34);
    return SizedBox(
      height: 30,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          SuitPip(suit: suit, size: 10, color: color),
          const SizedBox(height: 4),
          Text(
            CardVisuals.suitRole(suit).toUpperCase(),
            style: AppType.sans(
              size: 9,
              weight: FontWeight.w700,
              letterSpacing: 1.3,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _SlotOutlinePainter extends CustomPainter {
  /// 0 at rest, 1 when a card hovers over the slot.
  final double strength;

  const _SlotOutlinePainter({this.strength = 0});

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.5),
      const Radius.circular(CardVisuals.cardRadius - 1),
    );
    if (strength > 0) {
      canvas.drawRRect(
        rrect,
        Paint()..color = CardVisuals.chalk.withValues(alpha: 0.05 * strength),
      );
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1 + strength * 0.5
      ..color = CardVisuals.chalk.withValues(alpha: 0.24 + 0.4 * strength);

    for (final metric in (Path()..addRRect(rrect)).computeMetrics()) {
      double d = 0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 5), paint);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SlotOutlinePainter oldDelegate) =>
      oldDelegate.strength != strength;
}

/// What the hand will send, read in order; the hand it makes, said plainly;
/// and the one card that would make it better.
class _ComboLine extends StatelessWidget {
  final HandCombo combo;
  final List<PromptCard> cards;
  final ComboUpgrade? upgrade;

  const _ComboLine({required this.combo, required this.cards, this.upgrade});

  @override
  Widget build(BuildContext context) {
    final next = upgrade;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          cards.map((c) => c.title).join('  →  '),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppType.sans(
            size: 14,
            weight: FontWeight.w500,
            color: CardVisuals.chalk,
          ),
        ),
        const SizedBox(height: 6),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (child, a) => FadeTransition(
            opacity: a,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, 0.25),
                end: Offset.zero,
              ).animate(a),
              child: child,
            ),
          ),
          // One card, or cards that don't combine, aren't a hand: say
          // nothing rather than name a "hand" worth ×1.
          // A lone card says what it does instead, so the line isn't a gap.
          child: combo.baseMultiplier <= 1
              ? SizedBox(
                  key: const ValueKey('none'),
                  height: 20,
                  child: cards.length == 1
                      ? Text(
                          cards.first.subtitle,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppType.sans(
                            size: 12.5,
                            color: CardVisuals.chalkMuted,
                          ),
                        )
                      : null,
                )
              : Row(
                  key: ValueKey(combo.name),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      combo.name,
                      style: AppType.serif(
                        size: 15,
                        weight: FontWeight.w600,
                        color: CardVisuals.chalk,
                      ),
                    ),
                    const SizedBox(width: 8),
                    MultBadge(combo: combo, onFelt: true),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        combo.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppType.sans(
                          size: 12.5,
                          color: CardVisuals.chalkMuted,
                        ),
                      ),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 6),
        AnimatedOpacity(
          opacity: next == null ? 0 : 1,
          duration: const Duration(milliseconds: 180),
          child: next == null
              ? const SizedBox(height: 16)
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      next.anySuit ? 'Add any card for ' : 'Add a ',
                      style: AppType.sans(
                        size: 12,
                        color: CardVisuals.chalkFaint,
                      ),
                    ),
                    if (!next.anySuit) ...[
                      SuitPip(
                        suit: next.suit,
                        size: 10,
                        color: CardVisuals.chalkMuted,
                      ),
                      Text(
                        ' ${CardVisuals.suitRole(next.suit)} card for ',
                        style: AppType.sans(
                          size: 12,
                          color: CardVisuals.chalkFaint,
                        ),
                      ),
                    ],
                    Text(
                      '${next.combo.name} ${next.combo.multLabel}',
                      style: AppType.sans(
                        size: 12,
                        weight: FontWeight.w600,
                        color: CardVisuals.chalkMuted,
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// How much a hand multiplies what the agent gets done, as a small gold
/// stamp: the one number worth reading before you play.
class MultBadge extends StatelessWidget {
  final HandCombo combo;
  final bool onFelt;
  const MultBadge({super.key, required this.combo, this.onFelt = false});

  @override
  Widget build(BuildContext context) {
    final strong = combo.baseMultiplier > 1;
    final ink = onFelt
        ? (strong ? CardVisuals.gold : CardVisuals.chalkMuted)
        : (strong ? const Color(0xFF8A6A1E) : CardVisuals.inkMutedOnStock);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: strong ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: ink.withValues(alpha: strong ? 0.5 : 0.25)),
      ),
      child: Text(
        combo.multLabel,
        style: AppType.mono(size: 11.5, weight: FontWeight.w700, color: ink),
      ),
    );
  }
}

// -----------------------------------------------------------------------------

/// The forge preview: a full turn of the card whenever its suit changes,
/// the old face going away as the new one comes round.
class _FlipPreview extends StatefulWidget {
  final PromptCard card;
  const _FlipPreview({required this.card});

  @override
  State<_FlipPreview> createState() => _FlipPreviewState();
}

class _FlipPreviewState extends State<_FlipPreview>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  late PromptCard _from = widget.card;

  @override
  void didUpdateWidget(_FlipPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.card.suit != widget.card.suit) {
      // Turn from whatever is showing right now.
      _from = _c.value < 0.5 && _c.isAnimating ? _from : oldWidget.card;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeInOutCubic.transform(_c.value);
        final firstHalf = _c.isAnimating && t < 0.5;
        final angle = firstHalf ? t * math.pi : (t - 1) * math.pi;
        final lift = math.sin(t * math.pi);
        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0014)
            ..rotateY(_c.isAnimating ? angle : 0)
            ..scaleByDouble(1 + 0.04 * lift, 1 + 0.04 * lift, 1, 1),
          child: PlayingCard(card: firstHalf ? _from : widget.card),
        );
      },
    );
  }
}

/// Forge a reusable card, with a live preview of the printed face.
class _ForgeCardDialog extends StatefulWidget {
  final void Function(String title, String prompt, CardSuit suit) onForge;
  final String initialTitle;

  const _ForgeCardDialog({required this.onForge, this.initialTitle = ''});

  @override
  State<_ForgeCardDialog> createState() => _ForgeCardDialogState();
}

class _ForgeCardDialogState extends State<_ForgeCardDialog> {
  late final _titleController = TextEditingController(
    text: widget.initialTitle,
  );
  final _promptController = TextEditingController();
  CardSuit _suit = CardSuit.spades;

  @override
  void initState() {
    super.initState();
    _titleController.addListener(_refresh);
    _promptController.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _titleController.dispose();
    _promptController.dispose();
    super.dispose();
  }

  bool get _canForge =>
      _titleController.text.trim().isNotEmpty &&
      _promptController.text.trim().isNotEmpty;

  void _submit() {
    if (!_canForge) return;
    widget.onForge(
      _titleController.text.trim(),
      _promptController.text.trim(),
      _suit,
    );
    Navigator.pop(context);
  }

  InputDecoration _field({String? hint}) {
    OutlineInputBorder edge(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(CardVisuals.controlRadius),
          borderSide: BorderSide(color: color, width: width),
        );
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: CardVisuals.inkBlack.withValues(alpha: 0.035),
      isDense: true,
      hintStyle: AppType.sans(
        size: 13,
        color: CardVisuals.inkMutedOnStock.withValues(alpha: 0.75),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      border: edge(CardVisuals.stockEdge),
      enabledBorder: edge(CardVisuals.stockEdge),
      focusedBorder: edge(CardVisuals.inkMutedOnStock, 1.4),
    );
  }

  Widget _label(String text, {String? note}) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: [
        Text(
          text,
          style: AppType.sans(
            size: 12,
            weight: FontWeight.w600,
            color: CardVisuals.inkBlack,
          ),
        ),
        if (note != null) ...[
          const SizedBox(width: 8),
          Text(
            note,
            style: AppType.sans(size: 11.5, color: CardVisuals.inkMutedOnStock),
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final title = _titleController.text.trim();
    final firstLine = _promptController.text;
    final preview = PromptCard(
      id: 'forge_preview',
      suit: _suit,
      rank: CardRank.queen,
      title: title.isEmpty ? 'Untitled' : title,
      subtitle: forgedSubtitle(firstLine),
      prompt: _promptController.text,
      emoji: '',
    );

    return Dialog(
      backgroundColor: CardVisuals.stock,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(CardVisuals.dialogRadius),
      ),
      child: SizedBox(
        width: 580,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 26, 28, 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: _FlipPreview(card: preview),
              ),
              const SizedBox(width: 28),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Forge a card',
                      style: AppType.serif(
                        size: 22,
                        weight: FontWeight.w500,
                        color: CardVisuals.inkBlack,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'It goes straight into your hand, already selected.',
                      style: AppType.sans(
                        size: 12.5,
                        color: CardVisuals.inkMutedOnStock,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final suit in const [
                          CardSuit.clubs,
                          CardSuit.spades,
                          CardSuit.diamonds,
                          CardSuit.hearts,
                        ])
                          _SuitChoice(
                            suit: suit,
                            selected: suit == _suit,
                            onTap: () => setState(() => _suit = suit),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _label('Name', note: 'printed on the card'),
                    TextField(
                      controller: _titleController,
                      autofocus: true,
                      cursorColor: CardVisuals.inkBlack,
                      style: AppType.sans(
                        size: 14,
                        color: CardVisuals.inkBlack,
                      ),
                      decoration: _field(hint: 'Split this PR'),
                      onSubmitted: (_) => _submit(),
                    ),
                    const SizedBox(height: 14),
                    _label('Prompt', note: 'what the agent is told'),
                    TextField(
                      controller: _promptController,
                      minLines: 2,
                      maxLines: 4,
                      cursorColor: CardVisuals.inkBlack,
                      style: AppType.mono(
                        size: 12.5,
                        color: CardVisuals.inkBlack,
                        height: 1.45,
                      ),
                      decoration: _field(
                        hint: 'Split the current diff into reviewable commits.',
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          style: TextButton.styleFrom(
                            foregroundColor: CardVisuals.inkMutedOnStock,
                          ),
                          child: Text('Cancel', style: AppType.sans(size: 13)),
                        ),
                        const SizedBox(width: 6),
                        FilledButton(
                          onPressed: _canForge ? _submit : null,
                          style: FilledButton.styleFrom(
                            backgroundColor: CardVisuals.inkBlack,
                            foregroundColor: CardVisuals.stock,
                            disabledBackgroundColor: CardVisuals.stockEdge,
                            disabledForegroundColor:
                                CardVisuals.inkMutedOnStock,
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                CardVisuals.controlRadius,
                              ),
                            ),
                          ),
                          child: Text(
                            'Forge',
                            style: AppType.sans(
                              size: 13,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SuitChoice extends StatelessWidget {
  final CardSuit suit;
  final bool selected;
  final VoidCallback onTap;

  const _SuitChoice({
    required this.suit,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final ink = CardVisuals.ink(suit);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        // The same shape language as the deck's filters: the picked suit
        // rounds into a pill, the others stay squarer, and it springs.
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: selected ? 16 : 8),
          duration: const Duration(milliseconds: 420),
          curve: Curves.elasticOut,
          builder: (context, r, child) => AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: EdgeInsets.symmetric(
              horizontal: selected ? 13 : 10,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: selected ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(r.clamp(0.0, 16.0)),
              border: Border.all(
                color: selected ? CardVisuals.inkBlack : CardVisuals.stockEdge,
              ),
            ),
            child: child,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SuitPip(suit: suit, size: 11, color: ink),
              const SizedBox(width: 6),
              Text(
                CardVisuals.suitRole(suit),
                style: AppType.sans(
                  size: 12,
                  weight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: CardVisuals.inkBlack,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A card in a play slot: the same face as in the hand, at slot size.
class _SlotFace extends StatelessWidget {
  final PromptCard card;
  const _SlotFace({required this.card});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _PlaySlots.slotWidth,
      height: _PlaySlots.slotHeight,
      child: FittedBox(child: PlayingCard(card: card)),
    );
  }
}

/// A quiet icon button for the header; lit while its panel is open.
class _HeaderIcon extends StatefulWidget {
  final DeckGlyph icon;
  final bool active;
  final VoidCallback onTap;
  const _HeaderIcon({
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  State<_HeaderIcon> createState() => _HeaderIconState();
}

class _HeaderIconState extends State<_HeaderIcon> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final lit = widget.active || _hovered;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: DeckButton(
        label: widget.active ? 'Close terminal' : 'Open terminal',
        selected: widget.active,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: CardVisuals.chalk.withValues(alpha: _hovered ? 0.07 : 0),
            borderRadius: BorderRadius.circular(8),
          ),
          // On, the icon fills in, as macOS toolbar toggles do.
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: widget.active ? 1 : 0),
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            builder: (context, fill, _) => DeckIcon(
              widget.icon,
              size: 18,
              fill: fill,
              color: lit ? CardVisuals.chalk : CardVisuals.chalkMuted,
            ),
          ),
        ),
      ),
    );
  }
}

/// What a forged card prints under its title: its prompt's first line, as
/// the forge's preview shows it.
String forgedSubtitle(String prompt) {
  final line = prompt.trim().split('\n').first;
  if (line.isEmpty) return 'Custom move';
  return line.length > 34 ? '${line.substring(0, 33)}…' : line;
}
