import 'dart:io';
import 'package:deckcode/terminal/logic/prompt_attachments.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'direct and recursive attachment previews exclude sensitive files and aliases',
    () async {
      final dir = await Directory.systemTemp.createTemp('deck-attachments');
      addTearDown(() => dir.delete(recursive: true));
      File('${dir.path}/.env').writeAsStringSync('private fixture');
      Link('${dir.path}/alias').createSync('${dir.path}/.env');
      File('${dir.path}/source.dart').writeAsStringSync('visible fixture');
      final result = await PromptAttachments.resolve(
        PromptAttachments.mentions('@folder:. @alias @.env @git:staged'),
        dir.path,
      );
      expect(result.files, ['source.dart']);
      expect(result.context, contains('visible fixture'));
      expect(result.context, isNot(contains('private fixture')));
    },
  );
}
