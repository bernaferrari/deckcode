import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bloc/bloc.dart';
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

  const TerminalLine({required this.data, required this.type});

  @override
  String toString() => '${type.name}: $data';
}

class ProcessItem extends Equatable {
  final List<String> inputs;
  final List<TerminalLine> outputs;
  final bool isRunning;
  final bool isLongRunning;

  const ProcessItem({
    required this.inputs,
    required this.outputs,
    required this.isRunning,
    required this.isLongRunning,
  });

  @override
  List<Object> get props => [inputs, outputs, isRunning, isLongRunning];

  ProcessItem copyWith({
    List<String>? inputs,
    List<TerminalLine>? outputs,
    bool? isRunning,
    bool? isLongRunning,
  }) =>
      ProcessItem(
        inputs: inputs ?? this.inputs,
        outputs: outputs ?? this.outputs,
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
      : super(ProcessItem(
            inputs: [], outputs: [], isRunning: false, isLongRunning: false));

  @override
  Future<void> close() {
    process?.kill();
    processTimer?.cancel();
    return super.close();
  }

  Future<void> initData() async {}

  void stopRunning() {
    process?.kill();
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

    process = await Process.start(
      'sh',
      ['-c', command],
      runInShell: true,
    );

    emit(
      state.copyWith(
        inputs: [...state.inputs, command],
        outputs: [
          TerminalLine(type: TerminalLineType.input, data: '~\n➜ $command')
        ],
        isRunning: true,
      ),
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
          inputs: [...state.inputs, command],
          outputs: [...state.outputs, element],
        ),
      );
    });

    emit(state.copyWith(
      isRunning: false,
      isLongRunning: false,
    ));
  }
}
