import 'package:deckcode/theme/deck_button.dart';
import 'package:acp_client/acp_client.dart'
    show AcpConfigOption, AcpConfigValue;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:deckcode/theme/agent_mark.dart';
import 'package:deckcode/theme/app_type.dart';
import 'package:deckcode/theme/deck_icons.dart';

import 'card_visuals.dart';

part 'model_picker_options.dart';

/// An agent the picker's rail can switch to.
class PickerAgent {
  final String id;
  final String name;
  final String? subtitle;
  const PickerAgent({required this.id, required this.name, this.subtitle});
}

/// Whether the selected agent's settings are known yet.
enum PickerLink { none, connecting, failed, ready }

/// One button for who plays and how: the agent, its model and how hard it
/// thinks. Opens a panel with the agents down a rail, a searchable list of
/// the agent's models, and its reasoning levels (and any other settings)
/// beside them.
class ModelPicker extends StatefulWidget {
  final List<PickerAgent> agents;
  final String selectedAgentId;

  /// The selected agent's settings, minus its modes (those keep their own
  /// picker in the toolbar).
  final List<AcpConfigOption> options;
  final PickerLink link;
  final String? linkError;
  final ValueChanged<String> onSelectAgent;
  final void Function(String optionId, String value) onSetOption;
  final VoidCallback? onRetry;

  const ModelPicker({
    super.key,
    required this.agents,
    required this.selectedAgentId,
    required this.options,
    required this.link,
    required this.onSelectAgent,
    required this.onSetOption,
    this.linkError,
    this.onRetry,
  });

  @override
  State<ModelPicker> createState() => _ModelPickerState();
}

AcpConfigOption? _modelOption(List<AcpConfigOption> options) =>
    options.where((o) => o.category == 'model' || o.legacyModel).firstOrNull ??
    options.where((o) => o.id.toLowerCase().contains('model')).firstOrNull;

AcpConfigOption? _effortOption(List<AcpConfigOption> options) =>
    options.where((o) => o.category == 'thought_level').firstOrNull;

class _ModelPickerState extends State<ModelPicker>
    with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController();
  final _triggerKey = GlobalKey();
  late final _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
    reverseDuration: const Duration(milliseconds: 90),
  );
  bool _hovered = false;
  FocusNode? _returnFocus;

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _open() {
    if (_portal.isShowing) return;
    _returnFocus = FocusManager.instance.primaryFocus;
    _portal.show();
    _anim.forward(from: 0);
  }

  Future<void> _close() async {
    if (!_portal.isShowing) return;
    await _anim.reverse();
    if (!mounted) return;
    _portal.hide();
    if (_returnFocus?.context?.mounted == true) _returnFocus?.requestFocus();
    _returnFocus = null;
  }

  PickerAgent get _agent =>
      widget.agents.where((a) => a.id == widget.selectedAgentId).firstOrNull ??
      PickerAgent(id: widget.selectedAgentId, name: widget.selectedAgentId);

  @override
  Widget build(BuildContext context) {
    final agent = _agent;
    final model = _modelOption(widget.options);
    final effort = _effortOption(widget.options);
    final color = _hovered || _portal.isShowing
        ? CardVisuals.inkBlack
        : CardVisuals.inkMutedOnStock;
    final modelName = model?.current?.name ?? model?.currentValue;

    final trigger = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: DeckButton(
        label: 'Choose agent and model. Current agent: ${agent.name}',
        onTap: _portal.isShowing ? _close : _open,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.fromLTRB(5, 4, 4, 4),
          decoration: BoxDecoration(
            color: _hovered || _portal.isShowing
                ? CardVisuals.inkBlack.withValues(alpha: 0.06)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AgentMark(id: agent.id, name: agent.name, size: 16),
              const SizedBox(width: 7),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 220),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: modelName ?? agent.name),
                      if (effort?.current?.name case final e?)
                        TextSpan(
                          text: '  $e',
                          style: TextStyle(
                            color: color.withValues(alpha: 0.62),
                          ),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.sans(
                    size: 12,
                    weight: FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
              if (widget.link == PickerLink.connecting) ...[
                const SizedBox(width: 7),
                SizedBox.square(
                  dimension: 10,
                  child: CircularProgressIndicator(
                    strokeWidth: 1.5,
                    color: color,
                  ),
                ),
              ] else if (widget.link == PickerLink.failed) ...[
                const SizedBox(width: 6),
                const DeckIcon(
                  DeckGlyph.refresh,
                  size: 12,
                  color: CardVisuals.inkRed,
                ),
              ],
              const SizedBox(width: 2),
              DeckIcon(DeckGlyph.chevronDown, size: 14, color: color),
            ],
          ),
        ),
      ),
    );

    return OverlayPortal(
      controller: _portal,
      // Placed from the trigger's rect on screen rather than with a layer
      // link: tooltips inside the panel can't find their place through a
      // follower layer.
      overlayChildBuilder: (context) => LayoutBuilder(
        builder: (context, constraints) {
          final overlay = Overlay.of(context).context.findRenderObject();
          final box = _triggerKey.currentContext?.findRenderObject();
          var left = 8.0;
          var bottom = 8.0;
          if (box is RenderBox && overlay is RenderBox && box.hasSize) {
            final at = box.localToGlobal(Offset.zero, ancestor: overlay);
            left = (at.dx - 6).clamp(8.0, double.infinity);
            bottom = (constraints.maxHeight - at.dy + 8).clamp(
              8.0,
              double.infinity,
            );
          }
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _close,
                ),
              ),
              Positioned.fill(
                child: CustomSingleChildLayout(
                  delegate: _PickerPlacement(left: left, bottom: bottom),
                  child: FadeTransition(
                    opacity: CurvedAnimation(
                      parent: _anim,
                      curve: Curves.easeOut,
                    ),
                    child: ScaleTransition(
                      alignment: Alignment.bottomLeft,
                      scale: Tween(begin: 0.97, end: 1.0).animate(
                        CurvedAnimation(
                          parent: _anim,
                          curve: Curves.easeOutCubic,
                        ),
                      ),
                      child: _Panel(
                        agents: widget.agents,
                        agent: agent,
                        options: widget.options,
                        link: widget.link,
                        linkError: widget.linkError,
                        onRetry: widget.onRetry,
                        onSelectAgent: widget.onSelectAgent,
                        onSetOption: widget.onSetOption,
                        onClose: _close,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
      child: KeyedSubtree(key: _triggerKey, child: trigger),
    );
  }
}

class _PickerPlacement extends SingleChildLayoutDelegate {
  final double left;
  final double bottom;
  const _PickerPlacement({required this.left, required this.bottom});

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen().deflate(const EdgeInsets.all(8));

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    left.clamp(
      8.0,
      (size.width - childSize.width - 8).clamp(8.0, double.infinity),
    ),
    (size.height - bottom - childSize.height).clamp(8.0, double.infinity),
  );

  @override
  bool shouldRelayout(_PickerPlacement old) =>
      old.left != left || old.bottom != bottom;
}

class _Panel extends StatefulWidget {
  final List<PickerAgent> agents;
  final PickerAgent agent;
  final List<AcpConfigOption> options;
  final PickerLink link;
  final String? linkError;
  final VoidCallback? onRetry;
  final ValueChanged<String> onSelectAgent;
  final void Function(String optionId, String value) onSetOption;
  final VoidCallback onClose;

  const _Panel({
    required this.agents,
    required this.agent,
    required this.options,
    required this.link,
    required this.onSelectAgent,
    required this.onSetOption,
    required this.onClose,
    this.linkError,
    this.onRetry,
  });

  @override
  State<_Panel> createState() => _PanelState();
}

class _PanelState extends State<_Panel> {
  final _panelFocus = FocusScopeNode(debugLabel: 'Agent and model picker');
  final _search = TextEditingController();
  late final _searchFocus = FocusNode(
    onKeyEvent: (node, event) => _onKey(node, event, _model, _shown),
  );

  // What the list shows right now, for the keyboard.
  AcpConfigOption? _model;
  List<AcpConfigValue> _shown = const [];
  final _scroll = ScrollController();
  int _highlight = -1;

  static const _rowHeight = 32.0;
  static const _panelHeight = 384.0;

  @override
  void initState() {
    super.initState();
    // Only typing moves the highlight to the top match; the controller also
    // fires for caret and selection changes.
    var lastQuery = '';
    _search.addListener(() {
      if (_search.text == lastQuery) return;
      lastQuery = _search.text;
      setState(() => _highlight = 0);
    });
    _searchFocus.addListener(() => setState(() {}));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_searchFocus.context != null) {
        _searchFocus.requestFocus();
      } else {
        _panelFocus.requestFocus();
      }
    });
  }

  @override
  void didUpdateWidget(_Panel old) {
    super.didUpdateWidget(old);
    if (old.agent.id != widget.agent.id) {
      _search.clear();
      _highlight = -1;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    _panelFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<AcpConfigValue> _filtered(AcpConfigOption? model) {
    if (model == null) return const [];
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return model.values;
    return [
      for (final v in model.values)
        if (v.name.toLowerCase().contains(q) ||
            v.value.toLowerCase().contains(q) ||
            (v.group?.toLowerCase().contains(q) ?? false))
          v,
    ];
  }

  void _pickAgent(String id) {
    if (id != widget.agent.id) widget.onSelectAgent(id);
    if (id == 'demo' || id == 'local') {
      widget.onClose();
    } else if (_searchFocus.context != null) {
      _searchFocus.requestFocus();
    }
  }

  void _pickModel(AcpConfigOption model, AcpConfigValue value) {
    HapticFeedback.selectionClick();
    if (value.value != model.currentValue) {
      widget.onSetOption(model.id, value.value);
    }
    widget.onClose();
  }

  void _ensureVisible(int index) {
    if (!_scroll.hasClients) return;
    final top = index * _rowHeight;
    final view = _scroll.position.viewportDimension;
    if (top < _scroll.offset) {
      _scroll.jumpTo(top);
    } else if (top + _rowHeight > _scroll.offset + view) {
      _scroll.jumpTo(top + _rowHeight - view);
    }
  }

  KeyEventResult _onKey(
    FocusNode node,
    KeyEvent event,
    AcpConfigOption? model,
    List<AcpConfigValue> shown,
  ) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      widget.onClose();
      return KeyEventResult.handled;
    }
    if (model == null || shown.isEmpty) return KeyEventResult.ignored;
    if (key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp) {
      final step = key == LogicalKeyboardKey.arrowDown ? 1 : -1;
      final from = _highlight < 0
          ? shown.indexWhere((v) => v.value == model.currentValue)
          : _highlight;
      setState(() => _highlight = (from + step).clamp(0, shown.length - 1));
      _ensureVisible(_highlight);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      final i = _highlight < 0 ? 0 : _highlight;
      if (i < shown.length) _pickModel(model, shown[i]);
      return KeyEventResult.handled;
    }
    if (HardwareKeyboard.instance.isMetaPressed) {
      const digits = [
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
      final i = digits.indexOf(key);
      if (i >= 0 && i < shown.length) {
        _pickModel(model, shown[i]);
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final model = _modelOption(widget.options);
    final effort = _effortOption(widget.options);
    final others = [
      for (final o in widget.options)
        if (o != model && o != effort) o,
    ];
    final shown = _filtered(model);
    _model = model;
    _shown = shown;
    final hasSide = effort != null || others.isNotEmpty;

    return FocusScope(
      node: _panelFocus,
      onKeyEvent: (node, event) => _onKey(node, event, model, shown),
      child: Material(
        type: MaterialType.transparency,
        child: Container(
          decoration: BoxDecoration(
            color: CardVisuals.stock,
            borderRadius: BorderRadius.circular(CardVisuals.popoverRadius),
            border: Border.all(color: CardVisuals.stockEdge),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.32),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          // Without models to list, the panel is only as tall as the agents
          // down its side need, not a tall empty sheet.
          child: AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: model == null && !hasSide
                ? _AgentList(
                    agents: widget.agents,
                    selectedId: widget.agent.id,
                    link: widget.link,
                    error: widget.linkError,
                    onRetry: widget.onRetry,
                    onSelect: _pickAgent,
                  )
                : SizedBox(
                    height: _panelHeight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Rail(
                          agents: widget.agents,
                          selectedId: widget.agent.id,
                          onSelect: _pickAgent,
                        ),
                        const VerticalDivider(
                          width: 1,
                          thickness: 1,
                          color: CardVisuals.stockEdge,
                        ),
                        SizedBox(width: 272, child: _buildModels(model, shown)),
                        if (hasSide) ...[
                          const VerticalDivider(
                            width: 1,
                            thickness: 1,
                            color: CardVisuals.stockEdge,
                          ),
                          SizedBox(
                            width: 196,
                            child: _Side(
                              model: model,
                              effort: effort,
                              others: others,
                              onSetOption: widget.onSetOption,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildModels(AcpConfigOption? model, List<AcpConfigValue> shown) {
    final focused = _searchFocus.hasFocus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Nothing to search without models.
        if (model != null) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            child: Row(
              children: [
                DeckIcon(
                  DeckGlyph.search,
                  size: 14,
                  color: CardVisuals.inkMutedOnStock,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _search,
                    focusNode: _searchFocus,
                    cursorColor: CardVisuals.inkBlack,
                    cursorWidth: 1.5,
                    style: AppType.sans(size: 13, color: CardVisuals.inkBlack),
                    decoration: InputDecoration(
                      isDense: true,
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      hintText: 'Search ${widget.agent.name} models…',
                      hintStyle: AppType.sans(
                        size: 13,
                        color: CardVisuals.inkMutedOnStock.withValues(
                          alpha: 0.8,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // The rule under the search lights in red ink while it has focus.
          AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            margin: const EdgeInsets.symmetric(horizontal: 10),
            height: focused ? 1.5 : 1,
            color: focused ? CardVisuals.inkRed : CardVisuals.stockEdge,
          ),
        ],
        Expanded(
          child: model == null
              ? _EmptyModels(
                  agent: widget.agent,
                  link: widget.link,
                  error: widget.linkError,
                  onRetry: widget.onRetry,
                )
              : shown.isEmpty
              ? Center(
                  child: Text(
                    'No models match “${_search.text.trim()}”',
                    style: AppType.sans(
                      size: 12.5,
                      color: CardVisuals.inkMutedOnStock,
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 6,
                  ),
                  itemExtent: _rowHeight,
                  itemCount: shown.length,
                  itemBuilder: (context, i) {
                    final v = shown[i];
                    return _ModelRow(
                      value: v,
                      checked: v.value == model.currentValue,
                      highlighted: i == _highlight,
                      shortcut: i < 9 ? '⌘${i + 1}' : null,
                      onHover: () => setState(() => _highlight = i),
                      onTap: () => _pickModel(model, v),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
