import 'dart:convert';
import 'dart:io' as io;
import 'dart:io';

import 'package:code_text_field/code_text_field.dart';
import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import 'data/action_type.dart';
import 'data/data_bloc.dart';
import 'data/item_model.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({Key? key}) : super(key: key);

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    final textTheme = TextTheme(
      bodyText1: GoogleFonts.inter(),
      bodyText2: GoogleFonts.ibmPlexMono(),
      overline: GoogleFonts.ibmPlexMono(),
      headline5: GoogleFonts.rubikMonoOne(),
      headline6: GoogleFonts.rubik(),
    );

    final textButtonTheme = TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );

    final elevatedButtonTheme = ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: GoogleFonts.rubik(fontWeight: FontWeight.w700),
      ),
    );

    final outlinedButtonTheme = OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: GoogleFonts.rubik(fontWeight: FontWeight.w700),
      ),
    );

    return BlocProvider<DataCubit>(
      create: (context) => DataCubit(),
      child: MaterialApp(
        title: 'Flutter Demo',
        theme: ThemeData(
          colorScheme: const ColorScheme.light(
            primary: Color(0xff162783),
            secondary: Color(0xff059669),
            // background: Color(0xff18170f),
            // surface: Color(0xff201f15),
          ),
          dialogTheme: DialogTheme(
            backgroundColor: const Color(0xff18170f),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          appBarTheme: const AppBarTheme(color: Color(0xFF13B9FF)),
          typography: Typography.material2018(),
          visualDensity: VisualDensity.standard,
          applyElevationOverlayColor: false,
          elevatedButtonTheme: elevatedButtonTheme,
          outlinedButtonTheme: outlinedButtonTheme,
          textButtonTheme: textButtonTheme,
          textTheme: textTheme,
        ),
        darkTheme: ThemeData(
          brightness: Brightness.dark,
          colorScheme: const ColorScheme.dark(
            primary: Color(0xffe4d75a),
            secondary: Color(0xff5ae492),
            background: Color(0xff121212),
            surface: Color(0xff201f15),
          ),
          dialogTheme: DialogTheme(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
          ),
          typography: Typography.material2018(),
          visualDensity: VisualDensity.standard,
          applyElevationOverlayColor: false,
          elevatedButtonTheme: elevatedButtonTheme,
          outlinedButtonTheme: outlinedButtonTheme,
          textButtonTheme: textButtonTheme,
          textTheme: textTheme,
        ),
        home: const Scaffold(body: Home4()),
      ),
    );
  }
}

// String detectFramework(String parentPath, List<io.FileSystemEntity> files) {
//   // Also remove the '/'
//   final List<String> fileNames =
//       files.map((e) => e.path.substring(parentPath.length + 1)).toList();
//
//   if (fileNames.contains('pubspec.yaml') && fileNames.contains('ios')) {
//     return 'flutter';
//   } else {
//     return 'other';
//   }
// }

int computationallyExpensiveTask(int value) {
  var sum = 0;
  for (var i = 0; i <= value; i++) {
    sum += i;
  }
  print('finished');
  return sum;
}

// void getInside(String path) {
//   final List<io.FileSystemEntity> files = io.Directory(path).listSync();
//   for (var file in files) {
//     final stat = file.statSync();
//     if (stat.type == io.FileSystemEntityType.directory) {
//       final List<io.FileSystemEntity> innerFiles =
//           io.Directory(file.path).listSync();
//       final framework = detectFramework(file.path, innerFiles);
//       print("framework: $framework");
//     }
//   }
// }

class CodeEditor extends StatefulWidget {
  final CodeController? codeController;

  const CodeEditor({required this.codeController, Key? key}) : super(key: key);

  @override
  _CodeEditorState createState() => _CodeEditorState();
}

class _CodeEditorState extends State<CodeEditor> {
  @override
  void initState() {
    super.initState();
    final source =
        r'''for i in {1..10}; do echo -n "This is a test in loop $i "; date ; sleep 5; done
''';

    widget.codeController?.text = source;
  }

  @override
  void dispose() {
    widget.codeController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CodeField(
      controller: widget.codeController!,
      expands: true,
      textStyle: GoogleFonts.jetBrainsMono(),
    );
  }
}

// Add multiple sequential actions
// Show % complete
// Allow comments
// Allow reordering
// Allow multiplatform cd and remove

AppColorsEnum getColorNameFromActionType(ActionType type) {
  switch (type) {
    case ActionType.sh:
      return AppColorsEnum.gray;
    case ActionType.notification:
      return AppColorsEnum.red;
    case ActionType.rm:
      return AppColorsEnum.rose;
    case ActionType.delay:
      return AppColorsEnum.blue;
    case ActionType.rename:
      return AppColorsEnum.green;
    case ActionType.sound:
      return AppColorsEnum.purple;
    case ActionType.clipboard:
      return AppColorsEnum.yellow;
  }
}

class ActionIcon extends StatelessWidget {
  final ActionType type;
  final double size;

  const ActionIcon({
    required this.type,
    this.size = 24,
    Key? key,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    late final IconData icon;
    final AppColorsEnum colorName = getColorNameFromActionType(type);
    switch (type) {
      case ActionType.sh:
        icon = PhosphorIcons.terminal;
        break;
      case ActionType.notification:
        icon = PhosphorIcons.notification;
        break;
      case ActionType.rm:
        icon = PhosphorIcons.trash;
        break;
      case ActionType.delay:
        icon = PhosphorIcons.clock;
        break;
      case ActionType.rename:
        icon = PhosphorIcons.pencil;
        break;
      case ActionType.sound:
        icon = PhosphorIcons.speakerHigh;
        break;
      case ActionType.clipboard:
        icon = PhosphorIcons.clipboard;
        break;
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(4),
        color: appColorsMap[colorName]![600],
      ),
      child: Icon(
        icon,
        size: size - 10,
        color: Colors.white, //tailwindColors['green']![500],
      ),
    );
  }
}

class Home4 extends StatefulWidget {
  const Home4({Key? key}) : super(key: key);

  @override
  _Home4State createState() => _Home4State();
}

class _Home4State extends State<Home4> {
  final List<String> output = [];

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DataCubit, ItemModel?>(builder: (context, state) {
      final colorScheme = ColorScheme.fromSeed(
        seedColor: appColorsMap[AppColorsEnum.amber]![500]!,
        brightness: Brightness.dark,
      );

      if (state == null) {
        return const SizedBox();
      } else {
        return Row(
          children: [
            Expanded(
              child: Scaffold(
                backgroundColor: colorScheme.background,
                appBar: AppBar(
                  title: Text(state.name),
                  backgroundColor: colorScheme.background,
                  actions: [],
                  elevation: 0,
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(36),
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        elevation: 0,
                        primary: colorScheme.onBackground.withOpacity(0.10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                      onPressed: () {},
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            PhosphorIcons.folderBold,
                            color: colorScheme.onBackground,
                            size: 16,
                          ),
                          SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'codelessly/firebase',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall!
                                  .copyWith(
                                      color: colorScheme.onBackground,
                                      fontWeight: FontWeight.w400,
                                      fontSize: 14),
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                floatingActionButton: FloatingActionButton(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  onPressed: () async {
                    for (int i = 0; i < state.actions.length; i++) {
                      final action = state.actions[i];
                      if (action.type == ActionType.sh) {
                        final command = 'pastel random';

                        var process = await Process.start(
                          'sh',
                          ['-c', command],
                          runInShell: true,
                        );

                        output.add('~\n➜ $command');

                        io.stderr.addStream(process.stderr);
                        await process.stdout
                            .transform(utf8.decoder)
                            .forEach((event) {
                          print(event);
                          setState(() {
                            output.add(event);
                          });
                        });
                      }
                    }
                  },
                  backgroundColor: colorScheme.primary,
                  child: Icon(PhosphorIcons.playFill),
                ),
                body: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        padding: EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color:
                              colorScheme.secondaryContainer.withOpacity(0.10),
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(16),
                            topRight: Radius.circular(16),
                            bottomLeft: Radius.circular(16),
                            // bottomRight: Radius.circular(16),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (int i = 0; i < state.actions.length; i++) ...[
                              if (i != 0) SizedBox(height: 16),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  elevation: 0,
                                  padding: EdgeInsets.zero,
                                  // backgroundColor: colorScheme.onBackground
                                  //     .withOpacity(0.10),
                                  // backgroundColor: colorScheme.onBackground.withOpacity(0.20),
                                  // primary: appColorsMap[
                                  //     getColorNameFromActionType(
                                  //         state.actions[i].type)]![200],
                                  primary: appColorsMap[
                                      getColorNameFromActionType(
                                          state.actions[i].type)]![500],
                                ),
                                onPressed: () {},
                                child: Padding(
                                  padding: const EdgeInsets.all(12.0),
                                  child: Row(
                                    children: [
                                      ActionIcon(type: state.actions[i].type),
                                      SizedBox(width: 16),
                                      Text(
                                        state.actions[i].value,
                                        style: GoogleFonts.jetBrainsMono(
                                          fontSize: 14,
                                          color: Colors.white,
                                          fontWeight: FontWeight.w400,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            SizedBox(height: 16),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                padding: EdgeInsets.zero,
                                elevation: 0,
                                primary:
                                    colorScheme.onBackground.withOpacity(0.75),
                              ),
                              onPressed: () {},
                              child: Container(
                                padding: EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: colorScheme.onBackground
                                      .withOpacity(0.75),
                                  backgroundBlendMode: BlendMode.hardLight,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Icon(
                                  PhosphorIcons.plusBold,
                                  size: 16,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Container(
                          padding: EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: colorScheme.secondaryContainer
                                .withOpacity(0.10),
                            borderRadius: BorderRadius.only(
                              bottomLeft: Radius.circular(16),
                              bottomRight: Radius.circular(16),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 36,
                                height: 36,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    elevation: 0,
                                    primary: colorScheme.onBackground
                                        .withOpacity(0.75),
                                  ),
                                  onPressed: () {},
                                  child: Icon(
                                    PhosphorIcons.speakerHigh,
                                    size: 16,
                                  ),
                                ),
                              ),
                              SizedBox(width: 8),
                              SizedBox(
                                width: 36,
                                height: 36,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    elevation: 0,
                                    primary: colorScheme.onBackground
                                        .withOpacity(0.75),
                                  ),
                                  onPressed: () {},
                                  child: Icon(
                                    PhosphorIcons.notification,
                                    size: 16,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              child: Scaffold(
                backgroundColor: colorScheme.background,
                body: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Container(
                    clipBehavior: Clip.hardEdge,
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16.0),
                      itemCount: output.length,
                      itemBuilder: (context, index) {
                        return Text(
                          output[index],
                          style: GoogleFonts.jetBrainsMono(
                            fontSize: 13,
                            color: Color(0xffc7c7c7),
                            fontWeight: FontWeight.w300,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            )
          ],
        );
      }
    });
  }
}

// class Home3 extends StatefulWidget {
//   const Home3({Key? key}) : super(key: key);
//
//   @override
//   _Home3State createState() => _Home3State();
// }

// class _Home3State extends State<Home3> {
//   late final CodeController? _codeController = CodeController(
//     language: bash,
//     theme: monokaiSublimeTheme,
//   );
//
//   @override
//   Widget build(BuildContext context) {
//     return Row(
//       children: [
//         Expanded(
//           child: CodeEditor(codeController: _codeController),
//         ),
//         Expanded(
//           child: Column(
//             children: [
//               ElevatedButton(
//                 onPressed: () async {
//                   print("data is ${_codeController!.rawText}");
//                   var process = await Process.run(
//                     'sh',
//                     ['-c', _codeController!.rawText],
//                   );
//                   print(process.stdout);
//                   print(process.stderr);
//                 },
//                 child: Icon(Icons.play_arrow),
//               ),
//               Text('output'),
//             ],
//           ),
//         )
//       ],
//     );
//   }
// }

// class Home2 extends StatelessWidget {
//   const Home2({Key? key}) : super(key: key);
//
//   @override
//   Widget build(BuildContext context) {
//     return GridView.builder(
//         padding: const EdgeInsets.all(20),
//         gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
//           maxCrossAxisExtent: 200,
//           childAspectRatio: 5 / 3,
//           crossAxisSpacing: 20,
//           mainAxisSpacing: 20,
//         ),
//         itemCount: 8,
//         itemBuilder: (BuildContext ctx, index) {
//           return ElevatedButton(
//             style: ElevatedButton.styleFrom(
//               primary: appColorsMap[AppColorsEnum.yellow]![600],
//               padding: EdgeInsets.zero,
//               shape: RoundedRectangleBorder(
//                 borderRadius: BorderRadius.circular(10),
//               ),
//             ),
//             child: Container(
//                 height: double.infinity,
//                 width: double.infinity,
//                 decoration: BoxDecoration(
//                   borderRadius: BorderRadius.circular(10),
//                   gradient: const LinearGradient(
//                     colors: [
//                       Color(0x0AFFFFFF),
//                       Color(0x00000000),
//                     ],
//                     begin: Alignment.topCenter,
//                     end: Alignment.bottomCenter,
//                   ),
//                 ),
//                 child: Padding(
//                   padding: const EdgeInsets.all(16.0),
//                   child: Column(
//                     mainAxisAlignment: MainAxisAlignment.start,
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       Icon(
//                         Icons.map,
//                         color: Colors.white,
//                         size: 24,
//                       ),
//                       Spacer(),
//                       Text(
//                         'Firebase',
//                         style: TextStyle(
//                           color: Colors.white,
//                           fontSize: 16,
//                         ),
//                       ),
//                     ],
//                   ),
//                 )),
//             onPressed: () {},
//           );
//         });
//   }
// }

// class HomePage extends StatefulWidget {
//   const HomePage({Key? key}) : super(key: key);
//
//   @override
//   _HomePageState createState() => _HomePageState();
// }
//
// class _HomePageState extends State<HomePage> {
//   String? selected;
//   List<io.FileSystemEntity>? files;
//
//   @override
//   Widget build(BuildContext context) {
//     if (files != null) {
//       return Column(
//         mainAxisAlignment: MainAxisAlignment.center,
//         crossAxisAlignment: CrossAxisAlignment.center,
//         mainAxisSize: MainAxisSize.min,
//         children: [
//           Text("$selected"),
//           const SizedBox(height: 16),
//           for (final file in files!)
//             Padding(
//               padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4),
//               child: SizedBox(
//                 width: double.infinity,
//                 height: 56,
//                 child: OutlinedButton(
//                   style: OutlinedButton.styleFrom(),
//                   onPressed: () {},
//                   child: Column(
//                     children: [
//                       Text(file.path.substring(selected!.length + 1)),
//                       const Text('Kotlin | 22MB'),
//                     ],
//                   ),
//                 ),
//               ),
//             )
//         ],
//       );
//     }
//
//     return Center(
//       child: ElevatedButton(
//         onPressed: () async {
//           final String? path = await getDirectoryPath();
//           // final sum = await compute(computationallyExpensiveTask, 1000000000);
//
//           if (path != null) {
//             getInside(path);
//             setState(() {
//               selected = path;
//               files = io.Directory(path).listSync();
//             });
//           }
//         },
//         child: const Text("Button"),
//       ),
//     );
//   }
// }
