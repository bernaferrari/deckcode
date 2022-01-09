import 'package:code_text_field/code_text_field.dart';
import 'package:dev_cleaner/tailwind_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app/app.dart';
import 'app/bloc_observer.dart';
import 'data/action_type.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  BlocOverrides.runZoned(
    () => runApp(App()),
    blocObserver: AppBlocObserver(),
  );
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

// int computationallyExpensiveTask(int value) {
//   var sum = 0;
//   for (var i = 0; i <= value; i++) {
//     sum += i;
//   }
//   print('finished');
//   return sum;
// }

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
    // case ActionType.notification:
    //   return AppColorsEnum.red;
    case ActionType.rm:
      return AppColorsEnum.rose;
    case ActionType.delay:
      return AppColorsEnum.blue;
    case ActionType.rename:
      return AppColorsEnum.green;
    case ActionType.cd:
      return AppColorsEnum.purple;
    // case ActionType.sound:
    //   return AppColorsEnum.purple;
    // case ActionType.clipboard:
    //   return AppColorsEnum.yellow;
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
