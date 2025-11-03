import 'package:dev_cleaner/theme/design_system.dart';
import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

typedef OnSearchChanged = void Function(String query);
typedef OnClearSearch = void Function();

/// Workflow search bar widget
class WorkflowSearchBar extends StatefulWidget {
  final OnSearchChanged onSearchChanged;
  final OnClearSearch onClear;
  final String? initialQuery;
  final bool autofocus;

  const WorkflowSearchBar({
    required this.onSearchChanged,
    required this.onClear,
    this.initialQuery,
    this.autofocus = false,
    Key? key,
  }) : super(key: key);

  @override
  State<WorkflowSearchBar> createState() => _WorkflowSearchBarState();
}

class _WorkflowSearchBarState extends State<WorkflowSearchBar> {
  late TextEditingController _controller;
  late FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery ?? '');
    _focusNode = FocusNode();
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _focusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _handleClear() {
    _controller.clear();
    widget.onClear();
  }

  @override
  Widget build(BuildContext context) {
    final hasText = _controller.text.isNotEmpty;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: DesignSystem.md),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _focusNode.hasFocus
              ? Theme.of(context).colorScheme.primary
              : Colors.transparent,
          width: 2,
        ),
      ),
      child: Row(
        children: [
          Icon(
            PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.regular),
            size: DesignSystem.iconSmall,
            color: Theme.of(context).colorScheme.outline,
          ),
          SizedBox(width: DesignSystem.md),
          Expanded(
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              onChanged: widget.onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search workflows...',
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(
                  vertical: DesignSystem.md,
                ),
                hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
              ),
            ),
          ),
          if (hasText)
            Padding(
              padding: EdgeInsets.only(left: DesignSystem.sm),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _handleClear,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: EdgeInsets.all(DesignSystem.xs),
                    child: Icon(
                      PhosphorIcons.x(PhosphorIconsStyle.regular),
                      size: DesignSystem.iconSmall,
                      color: Theme.of(context).colorScheme.outline,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Search results info widget
class SearchResultsInfo extends StatelessWidget {
  final String query;
  final int resultCount;
  final int totalCount;
  final VoidCallback onClear;

  const SearchResultsInfo({
    required this.query,
    required this.resultCount,
    required this.totalCount,
    required this.onClear,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: DesignSystem.lg,
        vertical: DesignSystem.md,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.regular),
            size: DesignSystem.iconSmall,
            color: Theme.of(context).colorScheme.primary,
          ),
          SizedBox(width: DesignSystem.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Searching for "$query"',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
                Text(
                  'Found $resultCount of $totalCount workflows',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          TextButton.icon(
            onPressed: onClear,
            icon: Icon(PhosphorIcons.x(PhosphorIconsStyle.regular)),
            label: const Text('Clear'),
          ),
        ],
      ),
    );
  }
}

/// Empty search results widget
class NoSearchResults extends StatelessWidget {
  final String query;
  final VoidCallback onClear;

  const NoSearchResults({
    required this.query,
    required this.onClear,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            PhosphorIcons.magnifyingGlass(PhosphorIconsStyle.regular),
            size: 48,
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          SizedBox(height: DesignSystem.lg),
          Text(
            'No workflows found',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          SizedBox(height: DesignSystem.sm),
          Text(
            'No workflows match "$query"',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
          SizedBox(height: DesignSystem.lg),
          OutlinedButton.icon(
            onPressed: onClear,
            icon: Icon(PhosphorIcons.x(PhosphorIconsStyle.regular)),
            label: const Text('Clear search'),
          ),
        ],
      ),
    );
  }
}
