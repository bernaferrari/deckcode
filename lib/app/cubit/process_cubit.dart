import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bloc/bloc.dart';
import 'package:dev_cleaner/data/action_model.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:rxdart/rxdart.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

enum TerminalLineType {
  input,
  output,
  error,
}

class TerminalLine {
  final String data;
  final TerminalLineType type;
  // DateTime timestamp;

  const TerminalLine({required this.data, required this.type});

  @override
  String toString() => '${type.name}: $data';
}

class ProcessItem extends Equatable {
  final List<String> inputs;
  final List<TerminalLine> outputs;
  final List<ActionModel> queue;
  final bool isRunning;
  final bool isLongRunning;

  const ProcessItem({
    required this.inputs,
    required this.outputs,
    required this.queue,
    required this.isRunning,
    required this.isLongRunning,
  });

  @override
  List<Object> get props => [inputs, outputs, queue, isRunning, isLongRunning];

  ProcessItem copyWith({
    List<String>? inputs,
    List<TerminalLine>? outputs,
    List<ActionModel>? queue,
    bool? isRunning,
    bool? isLongRunning,
  }) =>
      ProcessItem(
        inputs: inputs ?? this.inputs,
        outputs: outputs ?? this.outputs,
        queue: queue ?? this.queue,
        isRunning: isRunning ?? this.isRunning,
        isLongRunning: isLongRunning ?? this.isLongRunning,
      );

  @override
  String toString() =>
      'ProcessItem { inputs: $inputs, outputs: $outputs, isRunning: $isRunning, isLongRunning: $isLongRunning }';
}

class ProcessCubit extends Cubit<ProcessItem> {
  Process? process;
  Timer? processTimer;

  ProcessCubit()
      : super(
          ProcessItem(
            inputs: [],
            outputs: [],
            queue: [],
            isRunning: false,
            isLongRunning: false,
          ),
        );

  @override
  Future<void> close() {
    process?.kill();
    process = null;
    processTimer?.cancel();
    return super.close();
  }

  Future<void> initData() async {}

  void stopRunning() {
    process?.kill();
    process = null;
    emit(state.copyWith(
      // inputs: [],
      // outputs: [],
      isRunning: false,
      isLongRunning: false,
    ));
  }

  void setTimer() {
    processTimer?.cancel();
    processTimer = Timer(Duration(seconds: 10), () async {
      state.copyWith(isLongRunning: true);

      const MacOSNotificationDetails macOSNotificationDetails =
          MacOSNotificationDetails(
        presentSound: true,
        presentAlert: true,
        presentBadge: true,
      );

      await flutterLocalNotificationsPlugin.show(
        1,
        '[!] Action is running for too long',
        '',
        NotificationDetails(macOS: macOSNotificationDetails),
      );
    });
  }

  void queueActions(List<ActionModel> actions) {
    final updatedQueue = [...state.queue, ...actions];
    emit(state.copyWith(queue: updatedQueue));
    print('queue is ${updatedQueue}');
    print('process is ${process}');
    if (process == null && updatedQueue.isNotEmpty) {
      processCommand(item: updatedQueue.first);
    }
  }

  void processCommand({
    ActionModel? item,
    String? manualInput,
  }) async {
    final String input = manualInput ?? item!.value;

    print("input is ${input}");

    emit(
      state.copyWith(
        inputs: [...state.inputs, input],
        outputs: [
          ...state.outputs,
          TerminalLine(type: TerminalLineType.input, data: '~\n➜ $input')
        ],
        isRunning: true,
      ),
    );

    process = await Process.start(
      'sh',
      ['-c', input],
      runInShell: false,
    );
    setTimer();
    await Rx.merge([
      process!.stdout.transform(utf8.decoder).map(
            (line) =>
                TerminalLine(type: TerminalLineType.output, data: line.trim()),
          ),
      process!.stderr.transform(utf8.decoder).map(
            (line) =>
                TerminalLine(type: TerminalLineType.error, data: line.trim()),
          ),
    ]).forEach((element) {
      setTimer();
      emit(
        state.copyWith(
          outputs: [...state.outputs, element],
        ),
      );
    });

    processTimer?.cancel();
    emit(state.copyWith(
      isRunning: false,
      isLongRunning: false,
    ));

    // Make sure process is removed.
    process?.kill();
    process = null;

    if (item != null) {
      final updatedQueue = [...state.queue]..remove(item);
      emit(state.copyWith(queue: updatedQueue));
      if (updatedQueue.isNotEmpty) {
        processCommand(item: updatedQueue.first);
      }
    }
  }

  void sendCommand([String command = 'pastel random']) async {
    if (state.isRunning == true) {
      setTimer();
      print("command is $command");
      emit(state.copyWith(
        inputs: [...state.inputs, command],
        outputs: [
          ...state.outputs,
          TerminalLine(type: TerminalLineType.input, data: command)
        ],
      ));
      process?.stdin.writeln(command);
      return;
    }

    processCommand(manualInput: command);
  }
}
