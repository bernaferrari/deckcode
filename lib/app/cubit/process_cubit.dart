import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bloc/bloc.dart';

class ProcessItem {
  final String input;
  final List<String> output;
  final bool isRunning;

  const ProcessItem({
    required this.input,
    required this.isRunning,
    required this.output,
  });
}

class ProcessCubit extends Cubit<ProcessItem> {
  IOSink? stdIn;

  ProcessCubit() : super(ProcessItem(input: '', isRunning: false, output: []));

  @override
  Future<void> close() {
    stderr.close();
    return super.close();
  }

  Future<void> initData() async {}

  void stopRunning() {
    stdIn = null;
    emit(ProcessItem(
      input: '',
      isRunning: false,
      output: [],
    ));
  }

  void sendCommand([String command = 'pastel random']) async {
    if (state.isRunning == true) {
      emit(ProcessItem(
        input: command,
        isRunning: true,
        output: [...state.output, command],
      ));
      stdIn!.writeln(command);
      return;
    }

    final process = await Process.start(
      'sh',
      ['-c', command],
      runInShell: true,
    );
    stdIn = process.stdin;

    emit(ProcessItem(
      input: command,
      isRunning: true,
      output: [],
    ));

    final output = ['~\n➜ $command'];
    emit(ProcessItem(
      input: command,
      isRunning: true,
      output: [...output],
    ));

    stderr.addStream(process.stderr);
    await process.stdout.transform(utf8.decoder).forEach((line) {
      emit(ProcessItem(
        input: command,
        isRunning: true,
        output: [...state.output, line],
      ));
    });

    emit(ProcessItem(
      input: command,
      isRunning: false,
      output: state.output,
    ));
  }
}
