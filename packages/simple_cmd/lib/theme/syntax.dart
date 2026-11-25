import 'package:flutter/painting.dart';

/// A small, language-agnostic highlighter: comments, strings, numbers,
/// keywords, types and calls. Good enough to make code readable at a
/// glance in a reply; not a parser.
abstract final class Syntax {
  static const keyword = Color(0xFFE8A97C);
  static const string = Color(0xFFA9CF8E);
  static const number = Color(0xFFD7A6E4);
  static const comment = Color(0x80EEE7D5);
  static const type = Color(0xFF8CC4EA);
  static const call = Color(0xFFF1D88F);

  static const _keywords = {
    // Shared across C-family, Dart, JS/TS, Kotlin, Swift, Rust, Go, Python.
    'abstract', 'as', 'async', 'await', 'break', 'case', 'catch', 'class',
    'const', 'continue', 'def', 'default', 'defer', 'do', 'elif', 'else',
    'enum', 'export', 'extends', 'extension', 'false', 'final', 'finally',
    'fn', 'for', 'from', 'fun', 'func', 'function', 'go', 'if', 'impl',
    'implements', 'import', 'in', 'interface', 'is', 'lambda', 'late', 'let',
    'match', 'mixin', 'mod', 'mut', 'new', 'nil', 'None', 'not', 'null',
    'object', 'or', 'and', 'override', 'package', 'pass', 'private',
    'protected', 'pub', 'public', 'raise', 'required', 'return', 'self',
    'static', 'struct', 'super', 'switch', 'this', 'throw', 'trait', 'true',
    'True', 'False', 'try', 'type', 'typeof', 'use', 'val', 'var', 'void',
    'when', 'where', 'while', 'with', 'yield', 'int', 'double', 'bool',
    'string', 'String', 'num', 'dynamic',
  };

  static final _token = RegExp(
    r'(//[^\n]*|#(?![\[!])[^\n]*|/\*[\s\S]*?\*/)' // 1 comment
    r"""|("(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|`(?:\\.|[^`\\])*`)""" // 2 string
    r'|(\b\d[\d_]*(?:\.\d+)?(?:[eE][+-]?\d+)?\b|\b0x[0-9a-fA-F]+\b)' // 3 number
    r'|([A-Za-z_$][A-Za-z0-9_$]*)', // 4 word
  );

  /// [code] as styled spans on top of [base].
  static TextSpan highlight(String code, TextStyle base) {
    final spans = <TextSpan>[];
    var at = 0;
    for (final m in _token.allMatches(code)) {
      if (m.start > at) spans.add(TextSpan(text: code.substring(at, m.start)));
      final text = m.group(0)!;
      Color? color;
      FontStyle? style;
      if (m.group(1) != null) {
        color = comment;
        style = FontStyle.italic;
      } else if (m.group(2) != null) {
        color = string;
      } else if (m.group(3) != null) {
        color = number;
      } else {
        final next = m.end < code.length ? code[m.end] : '';
        if (_keywords.contains(text)) {
          color = keyword;
        } else if (next == '(') {
          color = call;
        } else if (text[0].toUpperCase() == text[0] &&
            text[0] != '_' &&
            text[0] != r'$') {
          color = type;
        }
      }
      spans.add(
        TextSpan(
          text: text,
          style: color == null
              ? null
              : TextStyle(color: color, fontStyle: style),
        ),
      );
      at = m.end;
    }
    if (at < code.length) spans.add(TextSpan(text: code.substring(at)));
    return TextSpan(style: base, children: spans);
  }
}
