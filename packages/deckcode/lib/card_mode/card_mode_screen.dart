import 'play_slots.dart';
import 'card_receipt.dart';
import 'collection.dart';
import 'feedback.dart';
import 'playing_card.dart';
import 'practice_hand.dart';
import 'forge_card_dialog.dart';
import 'dart:async';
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
import 'repo_chip.dart';
import 'score_panel.dart';
import 'score_tally.dart';
import 'shell_panel.dart';
import 'shell_provider.dart';
import 'composer.dart';
import 'hand_preview.dart';
import 'deck_browser.dart';
import 'turn_report.dart';
import 'table_overlays.dart';
import 'transcript.dart';
import 'turn_state.dart';
import 'table_provider.dart';

/// The card table: Jokers along the top, the play area on the felt, and the
/// hand at the bottom.
class CardModeScreen extends ConsumerStatefulWidget {
  const CardModeScreen({super.key});

  @override
  ConsumerState<CardModeScreen> createState() => _CardModeScreenState();
}

class _CardModeScreenState extends ConsumerState<CardModeScreen> {
  ({PromptCard card, int index})? _lastHoverLine;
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
  final _scoreKey = GlobalKey();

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
    final digit = _digitKeys.indexOf(key);
    if (mod &&
        digit >= 0 &&
        !keyboard.isShiftPressed &&
        !keyboard.isAltPressed) {
      final saved = ref.read(cardTableProvider).progress.savedHands.keys;
      if (digit >= saved.length) return KeyEventResult.ignored;
      notifier.restoreHand(saved.elementAt(digit));
      return KeyEventResult.handled;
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
    if (ref.read(cardTableControllerProvider).discardCard(cardId)) {
      CardAnchors.markDiscarding(cardId);
    } else if (ref.read(cardTableProvider).progress.pins.contains(cardId)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Unpin this card before discarding it.'),
            duration: Duration(seconds: 2),
          ),
        );
    }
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
      ?hand
          .where((c) => c.role == CardRole.verify && stepPhase(c) >= 3)
          .firstOrNull,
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

  void _openForgeCardDialog({
    String initialTitle = '',
    String initialPrompt = '',
  }) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => ForgeCardDialog(
        initialTitle: initialTitle,
        initialPrompt: initialPrompt,
        onForge: (title, prompt, suit, emoji) {
          ref
              .read(cardTableControllerProvider)
              .forgeCustomCard(
                title: title,
                prompt: prompt,
                suit: suit,
                subtitle: forgedSubtitle(prompt),
                emoji: emoji,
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
    final still = MediaQuery.disableAnimationsOf(context);
    ref.listen(cardTableProvider, (old, next) {
      if (old == null) return;
      if (next.progress.sound) {
        if (next.selectedCards.length > old.selectedCards.length) {
          playCue('paper');
        }
        if (next.discardPile.length > old.discardPile.length) playCue('felt');
      }
      if (old.isExecuting &&
          !next.isExecuting &&
          next.playedSteps.isNotEmpty &&
          next.playedSteps.every(
            (s) => s.status == CardExecutionStatus.completed,
          )) {
        final history = ref
            .read(terminalProvider.notifier)
            .activeSession
            .history;
        final score = HandScore.of(history);
        if (score.total > 0) {
          if (next.progress.sound) playCue('chip');
          if (!still) {
            flyChips(context, _scoreKey, score.mult >= 3);
          }
        }
      }
    });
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

    final repeat = repeatSuggestion(history, table.progress.forged.values);
    final tableColumn = Column(
      children: [
        if (table.progress.favorites.isNotEmpty || repeat != null)
          SizedBox(
            height: 34,
            child: ListView(
              scrollDirection: Axis.horizontal,
              shrinkWrap: true,
              children: [
                if (repeat != null)
                  TextButton.icon(
                    icon: const DeckIcon(DeckGlyph.sparkle),
                    onPressed: () =>
                        _openForgeCardDialog(initialPrompt: repeat),
                    label: const Text('Forge repeated request'),
                  ),
                for (final name in table.progress.favorites)
                  TextButton.icon(
                    icon: const DeckIcon(DeckGlyph.cards),
                    onPressed: () =>
                        ref.read(cardTableControllerProvider).restoreHand(name),
                    label: Text(name),
                  ),
              ],
            ),
          ),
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
        _buildComposer(
          table,
          enabledAgents,
          hasRun: hasRun,
          workingDirectory: sessionData.workingDirectory,
        ),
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
                            child: DragSlots(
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
                      key: _scoreKey,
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
              Tooltip(
                message: 'My collection',
                child: _HeaderIcon(
                  icon: DeckGlyph.cards,
                  active: false,
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (_) => const CollectionBook(),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              HouseRules(
                jokers: table.jokers,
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
      tooltip: 'Saved hands and starter decks',
      onSelected: (value) {
        if (value.startsWith('saved:')) {
          ref.read(cardTableControllerProvider).restoreHand(value.substring(6));
        } else if (value == '__demo__') {
          ref.read(cardTableControllerProvider).playCheckout();
        } else if (value == '__export_yaml__') {
          _copyDeckYaml(table);
        } else {
          ref.read(cardTableControllerProvider).selectDeck(value);
        }
      },
      items: [
        for (final (i, e) in table.progress.savedHands.entries.indexed)
          _paperItem(
            value: 'saved:${e.key}',
            title: i < 9 ? '${e.key}   ·   ⌘${i + 1}' : e.key,
            subtitle: 'Saved hand · ${e.value.map((c) => c.title).join(" → ")}',
          ),
        if (table.progress.savedHands.isNotEmpty)
          const PopupMenuDivider(height: 9),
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
        if (table.selectedAgentId == 'demo' &&
            !table.isExecuting &&
            table.queue.isEmpty)
          _paperItem(
            value: '__demo__',
            title: 'Play checkout demo',
            subtitle: 'Simulate a fix and three checks',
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

  Widget _buildTableLayout(CardTableState table, bool practice) {
    final selected = table.selectedCards;
    final combo = table.currentCombo;
    return Align(
      alignment: const Alignment(0, 0.74),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        clipBehavior: Clip.none,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: practice && selected.isEmpty
              ? const PracticeHand()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PlaySlots(
                      slots: table.slotCards,
                      inHand: {for (final c in table.hand) c.id},
                      combo: combo,
                      upgrade: table.currentUpgrade,
                      enabled: true,
                      armed: _dragOverTable,
                      onPlace: (id, index) => ref
                          .read(cardTableControllerProvider)
                          .placeCard(id, index),
                      onReturn: (id) =>
                          ref.read(cardTableControllerProvider).returnCard(id),
                    ),
                    const SizedBox(height: 12),
                    _hoverLine(table),
                    ConstrainedBox(
                      constraints: const BoxConstraints(
                        minWidth: 640,
                        maxWidth: 640,
                        minHeight: 70,
                      ),
                      child: Center(
                        child: selected.isEmpty
                            ? Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 14,
                                children: [
                                  Text(
                                    'Pick cards 1–${table.handInReach.length}, then press Enter',
                                    style: AppType.sans(
                                      size: 14,
                                      color: CardVisuals.chalk,
                                    ),
                                  ),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: CardVisuals.stock,
                                      foregroundColor: CardVisuals.inkBlack,
                                    ),
                                    onPressed: _selectSampleHand,
                                    child: const Text('Deal a sample hand'),
                                  ),
                                ],
                              )
                            : ComboLine(
                                combo: combo,
                                cards: selected,
                                upgrade: table.currentUpgrade,
                              ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  /// The hovered card's prompt, above the sample action or selected plan.
  Widget _hoverLine(CardTableState table) {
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
      sunk: table.isExecuting,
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

    final practice =
        table.selectedAgentId == 'demo' &&
        !table.progress.practiced &&
        ref.watch(projectsProvider).isEmpty &&
        table.progress.savedHands.isEmpty;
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
                  child: ValueListenableBuilder<bool>(
                    valueListenable: CardAnchors.dragging,
                    builder: (_, dragging, _) =>
                        _buildTableLayout(table, practice && !dragging),
                  ),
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
            // Leave a strip of felt between the cards and the composer.
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: felt),
              Positioned(
                left: 0,
                right: 0,
                bottom: CardHand.dockGap,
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
          sunk: table.isExecuting,
          child: ListView.builder(
            controller: _feedScrollController,
            padding: EdgeInsets.fromLTRB(
              24,
              8,
              24,
              table.isExecuting ? CardHand.sunkReserve : CardHand.restReserve,
            ),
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
                  final CardReceipt receipt => receipt,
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
        if (user.hand?.card != null) {
          out.add(
            CardReceipt(
              user: user,
              events: body.whereType<ChatMessage>().toList(),
              animate: user.id == _liveTurnId,
            ),
          );
        }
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
      if (user.hand?.card != null && body.isNotEmpty) {
        out.add(
          CardReceipt(
            key: ValueKey('receipt_${user.id}'),
            user: user,
            events: flat,
            animate: user.id == _liveTurnId,
            onOpen: () => openPracticeProject(ref),
          ),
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
    required String? workingDirectory,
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
                    workingDirectory: workingDirectory,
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
                    onPreview: () => showDialog<void>(
                      context: context,
                      builder: (_) => HandPreview(
                        table: table,
                        note: _wildcardController.text,
                      ),
                    ),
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
    final calls = fold.items.whereType<ToolRun>().expand((run) => run.calls);
    final evidence = TurnReport.fromHistory(calls);
    final checks = evidence.checks;
    final secs = fold.took.inSeconds;
    final label = secs < 1
        ? 'Worked briefly'
        : 'Worked for ${formatSeconds(fold.took)}';
    final color = CardVisuals.chalk.withValues(alpha: _hovered ? 1 : 0.8);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (evidence.editedSinceCheck)
            Text(
              checks.isEmpty
                  ? 'No verification recorded'
                  : 'Changes made since the last check',
              style: AppType.sans(size: 13, color: CardVisuals.chalk),
            ),
          for (final check in checks)
            Text(
              '${check.status == ToolCallStatus.failed ? "Failed" : "Passed"} · ${toolCommand(check.commandOrTitle)}',
              style: AppType.mono(
                size: 13,
                color: check.status == ToolCallStatus.failed
                    ? CardVisuals.alarm
                    : CardVisuals.chalk,
              ),
            ),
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
                    if (fold.tools > 0)
                      Text(
                        '  ·  ${fold.tools == 1 ? '1 tool' : '${fold.tools} tools'}',
                        style: AppType.sans(size: 13, color: color),
                      ),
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
        tween: Tween(
          end: up
              ? 240
              : sunk
              ? CardHand.sunkReserve
              : CardHand.restReserve,
        ),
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
        label: widget.icon == DeckGlyph.cards
            ? 'My collection'
            : widget.active
            ? 'Close terminal'
            : 'Open terminal',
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
