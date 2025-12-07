import 'dart:async';
import 'dart:convert';
import 'package:uuid/uuid.dart';

import 'package:bloc/bloc.dart';
import 'package:equatable/equatable.dart';
import 'package:dev_cleaner/terminal/models/terminal_entry.dart';
import 'package:dev_cleaner/terminal/models/trace_entry.dart';
import 'package:dev_cleaner/terminal/models/approval_entry.dart';
import 'package:dev_cleaner/services/ai/llm_service.dart';
import 'package:dev_cleaner/services/tools/tool_registry.dart';
import 'package:dev_cleaner/services/tools/file_tools.dart';
import 'package:dev_cleaner/services/session/session_storage.dart';
import 'package:dev_cleaner/services/session/safety_guard.dart';
import 'package:flutter/material.dart';

// Events
abstract class TerminalEvent extends Equatable {
  const TerminalEvent();

  @override
  List<Object> get props => [];
}

class CommandSubmitted extends TerminalEvent {
  final String command;
  const CommandSubmitted(this.command);
  @override
  List<Object> get props => [command];
}

class ToolApproved extends TerminalEvent {
  final String toolCallId;
  const ToolApproved(this.toolCallId);
  @override
  List<Object> get props => [toolCallId];
}

class ToolRejected extends TerminalEvent {
  final String toolCallId;
  const ToolRejected(this.toolCallId);
  @override
  List<Object> get props => [toolCallId];
}

class ClearTerminal extends TerminalEvent {}

class LoadHistory extends TerminalEvent {}

// State
class TerminalState extends Equatable {
  final List<TerminalEntry> entries;
  final bool isBusy;
  final String? statusMessage;

  const TerminalState({
    this.entries = const [],
    this.isBusy = false,
    this.statusMessage,
  });

  TerminalState copyWith({
    List<TerminalEntry>? entries,
    bool? isBusy,
    String? statusMessage,
  }) {
    return TerminalState(
      entries: entries ?? this.entries,
      isBusy: isBusy ?? this.isBusy,
      statusMessage: statusMessage ?? this.statusMessage,
    );
  }

  @override
  List<Object?> get props => [entries, isBusy, statusMessage];
}

// Bloc
class TerminalBloc extends Bloc<TerminalEvent, TerminalState> {
  late final LLMService _llmService;
  late final ToolRegistry _toolRegistry;
  late final SessionStorage _sessionStorage;
  late final SafetyGuard _safetyGuard;

  // Pending approvals: toolCallId -> Completer
  final Map<String, Completer<bool>> _pendingApprovals = {};

  final List<Map<String, dynamic>> _history = [
    {
      "role": "system",
      "content":
          "You are Agentic TermUX. Tools: list_directory, read_file, write_file, run_command. Use them.",
    },
  ];

  TerminalBloc() : super(const TerminalState()) {
    _initServices();
    on<CommandSubmitted>(_onCommandSubmitted);
    on<ToolApproved>(_onToolApproved);
    on<ToolRejected>(_onToolRejected);
    on<ClearTerminal>(_onClearTerminal);
    on<LoadHistory>(_onLoadHistory);

    add(LoadHistory());
  }

  void _initServices() {
    _toolRegistry = ToolRegistry();
    _toolRegistry.register(ListDirectoryTool());
    _toolRegistry.register(ReadFileTool());
    _toolRegistry.register(WriteFileTool());
    _toolRegistry.register(RunCommandTool());
    _toolRegistry.register(GrepTool());
    _toolRegistry.register(ReplaceInFileTool());

    _llmService = LLMService(_toolRegistry);
    _sessionStorage = SessionStorage();
    _safetyGuard = SafetyGuard();
  }

  Future<void> _onLoadHistory(
    LoadHistory event,
    Emitter<TerminalState> emit,
  ) async {
    // Load API Key
    final key = await _sessionStorage.getApiKey();
    if (key != null) {
      _llmService.setApiKey(key);
    }

    // Load History
    final savedHistory = await _sessionStorage.loadHistory();
    if (savedHistory.isNotEmpty) {
      _history.clear();
      _history.addAll(savedHistory);
      // Only show last few messages or a summary entry?
      // For now just show a "Session Resumed" message
      emit(
        state.copyWith(
          entries: [
            ...state.entries,
            const TextOutputEntry("🔄 Session Resumed from JSONL history."),
          ],
        ),
      );
    } else {
      // Welcome default
      add(const CommandSubmitted("help"));
    }
  }

  Future<void> _onCommandSubmitted(
    CommandSubmitted event,
    Emitter<TerminalState> emit,
  ) async {
    final cmd = event.command.trim();
    if (cmd.isEmpty) return;

    // Slash commands
    if (cmd == "/clear" || cmd == "clear") {
      add(ClearTerminal());
      return;
    }
    if (cmd.startsWith("setup key ")) {
      final key = cmd.replaceFirst("setup key ", "").trim();
      _llmService.setApiKey(key);
      await _sessionStorage.saveApiKey(key);
      emit(
        state.copyWith(
          entries: [
            ...state.entries,
            InputEntry(cmd),
            const TextOutputEntry("API Key saved to secure storage."),
          ],
        ),
      );
      return;
    }
    if (cmd == "help") {
      emit(
        state.copyWith(
          entries: [
            ...state.entries,
            InputEntry(cmd),
            TextOutputEntry("""
# Agentic TermUX v2 🛡️

**Features:**
- **Persistence**: Usage is saved to `~/.agentic_termux/session_history.jsonl`. Key is saved to preferences.
- **Safety**: Dangerous commands (`exec`, `write`) require your approval.
- **Tools**: `ls`, `read`, `write`, `exec`.

**Setup:**
`setup key <sk-...>`: Set API Key.
            """),
          ],
        ),
      );
      return;
    }

    // 1. User Input
    final inputEntry = InputEntry(cmd);
    emit(
      state.copyWith(
        entries: [...state.entries, inputEntry],
        isBusy: true,
        statusMessage: "Thinking...",
      ),
    );

    final userMsg = {"role": "user", "content": cmd};
    _history.add(userMsg);
    _sessionStorage.appendMessage(userMsg);

    String traceId = const Uuid().v4();
    TraceEntry currentTrace = TraceEntry(
      id: traceId,
      steps: [const TraceStep(title: "Thinking...")],
    );
    emit(state.copyWith(entries: [...state.entries, currentTrace]));

    try {
      bool finished = false;
      int loopSafeGuard = 0;

      while (!finished && loopSafeGuard < 15) {
        loopSafeGuard++;

        final responseMessage = await _llmService.sendMessage(_history);
        final content = responseMessage['content'];
        final toolCalls = responseMessage['tool_calls'];

        currentTrace = _updateTraceStep(
          currentTrace,
          "Thinking...",
          isCompleted: true,
        );

        if (content != null && content.toString().isNotEmpty) {
          final assistantMsg = {"role": "assistant", "content": content};
          _history.add(assistantMsg);
          _sessionStorage.appendMessage(assistantMsg);
          emit(
            state.copyWith(
              entries: [...state.entries, TextOutputEntry(content)],
            ),
          );
        }

        if (toolCalls != null && (toolCalls as List).isNotEmpty) {
          final toolCallMsg = {
            "role": "assistant",
            "content": content,
            "tool_calls": toolCalls,
          };
          _history.add(toolCallMsg);
          _sessionStorage.appendMessage(toolCallMsg);

          for (var toolCall in toolCalls) {
            final functionName = toolCall['function']['name'];
            final argsString = toolCall['function']['arguments'];
            final toolCallId = toolCall['id'];
            final args = jsonDecode(argsString);

            // Add trace step
            currentTrace = _addTraceStep(
              currentTrace,
              TraceStep(title: "Running $functionName", detail: argsString),
            );
            _updateTraceEntryInState(emit, currentTrace);

            // SAFETY CHECK
            if (_safetyGuard.requiresApproval(functionName, args)) {
              // Create Approval Entry
              final approvalId = const Uuid()
                  .v4(); // Actually use toolCallId as ID
              final approvalEntry = ApprovalEntry(
                toolName: functionName,
                args: args,
                toolCallId: toolCallId,
                traceId: traceId,
              );
              emit(
                state.copyWith(
                  entries: [...state.entries, approvalEntry],
                  statusMessage: "Waiting for approval call...",
                ),
              );

              // Pause execution until approved/rejected
              final completer = Completer<bool>();
              _pendingApprovals[toolCallId] = completer;

              final isApproved = await completer.future; // Wait here
              _pendingApprovals.remove(toolCallId);

              // Update approval entry UI status
              _updateApprovalEntryInState(emit, toolCallId, isApproved);

              if (!isApproved) {
                currentTrace = _updateTraceStep(
                  currentTrace,
                  "Running $functionName",
                  isCompleted: true,
                  detail: "Rejected by user",
                );
                _updateTraceEntryInState(emit, currentTrace);

                final rejectMsg = {
                  "role": "tool",
                  "tool_call_id": toolCallId,
                  "name": functionName,
                  "content": "Error: User rejected execution.",
                };
                _history.add(rejectMsg);
                _sessionStorage.appendMessage(rejectMsg);
                continue; // Skip execution
              }
            }

            // EXECUTE
            final tool = _toolRegistry.getTool(functionName);
            String toolResult = "Error: Tool not found";
            if (tool != null) {
              toolResult = await tool.execute(args);
            }

            currentTrace = _updateTraceStep(
              currentTrace,
              "Running $functionName",
              isCompleted: true,
              detail: "Result ok",
            );
            _updateTraceEntryInState(emit, currentTrace);

            final toolMsg = {
              "role": "tool",
              "tool_call_id": toolCallId,
              "name": functionName,
              "content": toolResult,
            };
            _history.add(toolMsg);
            _sessionStorage.appendMessage(toolMsg);
          }

          // Next loop think
          currentTrace = _addTraceStep(
            currentTrace,
            const TraceStep(title: "Thinking...", detail: "analyzing results"),
          );
          _updateTraceEntryInState(emit, currentTrace);
        } else {
          finished = true;
        }
      }
      currentTrace = currentTrace.copyWith(isDone: true);
      _updateTraceEntryInState(emit, currentTrace);
    } catch (e) {
      currentTrace = _addTraceStep(
        currentTrace,
        TraceStep(title: "Error", detail: e.toString(), isError: true),
      );
      _updateTraceEntryInState(emit, currentTrace);
      emit(
        state.copyWith(entries: [...state.entries, ErrorEntry(e.toString())]),
      );
    } finally {
      emit(state.copyWith(isBusy: false, statusMessage: null));
    }
  }

  void _onToolApproved(ToolApproved event, Emitter<TerminalState> emit) {
    if (_pendingApprovals.containsKey(event.toolCallId)) {
      _pendingApprovals[event.toolCallId]?.complete(true);
    }
  }

  void _onToolRejected(ToolRejected event, Emitter<TerminalState> emit) {
    if (_pendingApprovals.containsKey(event.toolCallId)) {
      _pendingApprovals[event.toolCallId]?.complete(false);
    }
  }

  void _updateApprovalEntryInState(
    Emitter<TerminalState> emit,
    String toolCallId,
    bool isApproved,
  ) {
    final index = state.entries.indexWhere(
      (e) => e is ApprovalEntry && e.toolCallId == toolCallId,
    );
    if (index != -1) {
      final entry = state.entries[index] as ApprovalEntry;
      final newEntry = entry.copyWith(isApproved: isApproved);
      final newEntries = List<TerminalEntry>.from(state.entries);
      newEntries[index] = newEntry;
      emit(state.copyWith(entries: newEntries));
    }
  }

  // Reuse existing trace helpers...
  void _updateTraceEntryInState(
    Emitter<TerminalState> emit,
    TraceEntry updatedEntry,
  ) {
    final index = state.entries.indexWhere(
      (e) => e is TraceEntry && e.id == updatedEntry.id,
    );
    if (index != -1) {
      final newEntries = List<TerminalEntry>.from(state.entries);
      newEntries[index] = updatedEntry;
      emit(state.copyWith(entries: newEntries));
    } else {
      emit(state.copyWith(entries: [...state.entries, updatedEntry]));
    }
  }

  TraceEntry _addTraceStep(TraceEntry entry, TraceStep step) {
    return entry.copyWith(steps: [...entry.steps, step]);
  }

  TraceEntry _updateTraceStep(
    TraceEntry entry,
    String titlePrefix, {
    bool? isCompleted,
    String? detail,
  }) {
    final steps = List<TraceStep>.from(entry.steps);
    final index = steps.lastIndexWhere((s) => s.title.startsWith(titlePrefix));
    if (index != -1) {
      steps[index] = steps[index].copyWith(
        isCompleted: isCompleted,
        detail: detail,
      );
    }
    return entry.copyWith(steps: steps);
  }

  void _onClearTerminal(ClearTerminal event, Emitter<TerminalState> emit) {
    emit(const TerminalState());
    _history.clear();
    _history.add({"role": "system", "content": "You are Agentic TermUX."});
    _sessionStorage.clearHistory();
  }
}
