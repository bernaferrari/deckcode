import 'package:material_ui/material_ui.dart';
import 'package:markdown/markdown.dart' as md;

/// How a [MarkdownView] dresses each kind of block and span.
class MarkdownStyle {
  final TextStyle p;
  final TextStyle h1;
  final TextStyle h2;
  final TextStyle h3;
  final TextStyle code;
  final TextStyle strong;
  final TextStyle em;
  final TextStyle link;
  final Color rule;
  final Color quoteBar;
  final double blockSpacing;

  const MarkdownStyle({
    required this.p,
    required this.h1,
    required this.h2,
    required this.h3,
    required this.code,
    required this.strong,
    required this.em,
    required this.link,
    required this.rule,
    required this.quoteBar,
    this.blockSpacing = 10,
  });
}

/// Builds a fenced code block: its text, the language after the backticks
/// (may be empty), and a filename when written as `lang:path`.
typedef CodeBlockBuilder =
    Widget Function(String code, String language, String? filename);

/// Renders an agent's markdown reply: headings, paragraphs, lists (with
/// task boxes), quotes, rules, tables, inline styles, and fenced code via
/// [codeBlock]. Not selectable on its own; a parent SelectionArea is.
class MarkdownView extends StatelessWidget {
  final String data;
  final MarkdownStyle style;
  final CodeBlockBuilder codeBlock;

  const MarkdownView({
    super.key,
    required this.data,
    required this.style,
    required this.codeBlock,
  });

  @override
  Widget build(BuildContext context) {
    final nodes = md.Document(
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false,
    ).parseLines(data.split('\n'));
    return _Blocks(nodes: nodes, r: _Renderer(style, codeBlock));
  }
}

class _Blocks extends StatelessWidget {
  final List<md.Node> nodes;
  final _Renderer r;
  final double? spacing;
  const _Blocks({required this.nodes, required this.r, this.spacing});

  @override
  Widget build(BuildContext context) {
    final blocks = [for (final n in nodes) ?r.block(n)];
    final gap = spacing ?? r.style.blockSpacing;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, b) in blocks.indexed) ...[
          if (i > 0) SizedBox(height: gap),
          b,
        ],
      ],
    );
  }
}

class _Renderer {
  final MarkdownStyle style;
  final CodeBlockBuilder codeBlock;
  _Renderer(this.style, this.codeBlock);

  Widget? block(md.Node node) {
    if (node is md.Text) {
      final text = node.text.trim();
      return text.isEmpty ? null : Text(text, style: style.p);
    }
    if (node is! md.Element) return null;
    return switch (node.tag) {
      'h1' => _rich(node, style.h1),
      'h2' => _rich(node, style.h2),
      'h3' || 'h4' || 'h5' || 'h6' => _rich(node, style.h3),
      'p' => _rich(node, style.p),
      'pre' => _pre(node),
      'ul' || 'ol' => _list(node),
      'blockquote' => _quote(node),
      'hr' => Container(height: 1, color: style.rule),
      'table' => _table(node),
      _ => _rich(node, style.p),
    };
  }

  Widget _rich(md.Element node, TextStyle base) =>
      Text.rich(TextSpan(style: base, children: inline(node.children, base)));

  Widget _pre(md.Element node) {
    final code = node.children?.whereType<md.Element>().firstOrNull;
    final text = (code ?? node).textContent;
    var language = '';
    String? filename;
    final cls = code?.attributes['class'];
    if (cls != null) {
      final parts = cls.replaceFirst('language-', '').split(':');
      language = parts.first;
      if (parts.length > 1) filename = parts.sublist(1).join(':');
    }
    return codeBlock(text.replaceFirst(RegExp(r'\n$'), ''), language, filename);
  }

  Widget _list(md.Element node) {
    final ordered = node.tag == 'ol';
    final start = int.tryParse(node.attributes['start'] ?? '') ?? 1;
    final items = node.children!.whereType<md.Element>().toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, item) in items.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 4),
            child: _item(item, ordered ? '${start + i}.' : '•'),
          ),
      ],
    );
  }

  Widget _item(md.Element item, String marker) {
    final children = [...?item.children];
    // GitHub task lists: "- [x] done" arrives as a checkbox input.
    // In a loose list it sits inside the item's first paragraph.
    final holder = switch (children.firstOrNull) {
      md.Element(tag: 'p', children: final inner?) => inner,
      _ => children,
    };
    bool? checked;
    if (holder.firstOrNull case md.Element(tag: 'input') && final box) {
      checked = box.attributes['checked'] != null;
      holder.removeAt(0);
    }
    // A tight list puts inline text straight in the item; a loose one
    // wraps it in paragraphs.
    final inlineOnly = children.every(
      (c) => c is md.Text || (c is md.Element && !_isBlock(c.tag)),
    );
    final body = inlineOnly
        ? Text.rich(
            TextSpan(style: style.p, children: inline(children, style.p)),
          )
        : _Blocks(nodes: children, r: this, spacing: 4);
    final muted = style.p.copyWith(
      color: style.p.color?.withValues(alpha: 0.6),
    );
    final lead = switch (checked) {
      true => Icon(Icons.check_box_rounded, size: 15, color: muted.color),
      false => Icon(
        Icons.check_box_outline_blank_rounded,
        size: 15,
        color: muted.color,
      ),
      null => Text(marker, style: muted),
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 22,
          child: Padding(
            padding: EdgeInsets.only(top: checked == null ? 0 : 2.5),
            child: lead,
          ),
        ),
        Expanded(child: body),
      ],
    );
  }

  Widget _quote(md.Element node) => Container(
    padding: const EdgeInsets.only(left: 12),
    decoration: BoxDecoration(
      border: Border(left: BorderSide(color: style.quoteBar, width: 2)),
    ),
    child: _Blocks(nodes: node.children ?? const [], r: this, spacing: 6),
  );

  Widget _table(md.Element node) {
    final rows = <(bool, md.Element)>[
      for (final section in node.children!.whereType<md.Element>())
        for (final row in section.children!.whereType<md.Element>())
          (section.tag == 'thead', row),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    final header = style.p.merge(style.strong);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        border: TableBorder(
          horizontalInside: BorderSide(color: style.rule),
          bottom: BorderSide(color: style.rule),
          top: BorderSide(color: style.rule),
        ),
        children: [
          for (final (head, row) in rows)
            TableRow(
              children: [
                for (final cell in row.children!.whereType<md.Element>())
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 6, 20, 6),
                    child: Text.rich(
                      TextSpan(
                        style: head ? header : style.p,
                        children: inline(
                          cell.children,
                          head ? header : style.p,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  static bool _isBlock(String tag) => const {
    'p',
    'ul',
    'ol',
    'pre',
    'blockquote',
    'table',
    'hr',
    'h1',
    'h2',
    'h3',
    'h4',
    'h5',
    'h6',
  }.contains(tag);

  List<InlineSpan> inline(List<md.Node>? nodes, TextStyle base) => [
    for (final n in nodes ?? const <md.Node>[]) ..._span(n, base),
  ];

  List<InlineSpan> _span(md.Node node, TextStyle base) {
    if (node is md.Text) return [TextSpan(text: node.text)];
    if (node is! md.Element) return const [];
    TextSpan wrap(TextStyle s) =>
        TextSpan(style: s, children: inline(node.children, base.merge(s)));
    return switch (node.tag) {
      'strong' => [wrap(style.strong)],
      'em' => [wrap(style.em)],
      'del' => [wrap(const TextStyle(decoration: TextDecoration.lineThrough))],
      'a' => [wrap(style.link)],
      'code' => [TextSpan(text: node.textContent, style: style.code)],
      'br' => [const TextSpan(text: '\n')],
      'img' => [TextSpan(text: node.attributes['alt'] ?? '')],
      _ => inline(node.children, base),
    };
  }
}
