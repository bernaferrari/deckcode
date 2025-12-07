import 'package:flutter/material.dart';

enum TerminalEntryType { input, output, error, widget }

abstract class TerminalEntry {
  final int timestamp;

  const TerminalEntry() : timestamp = 0;
}

class InputEntry extends TerminalEntry {
  final String command;

  const InputEntry(this.command);
}

class TextOutputEntry extends TerminalEntry {
  final String text;
  final bool isMarkdown;

  const TextOutputEntry(this.text, {this.isMarkdown = true});
}

class ErrorEntry extends TerminalEntry {
  final String error;

  const ErrorEntry(this.error);
}

class WidgetEntry extends TerminalEntry {
  final Widget widget;

  const WidgetEntry(this.widget);
}
