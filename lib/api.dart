import 'dart:io' as io;

class CustomDirectory {
  final String path;
  final int size;
  final DateTime lastModified;
  final io.FileSystemEntity dirEntity;
  final List<io.FileSystemEntity> childrenEntities;

  const CustomDirectory({
    required this.path,
    required this.size,
    required this.lastModified,
    required this.dirEntity,
    required this.childrenEntities,
  });

  @override
  String toString() {
    return "path: $path with size $size";
  }
}

Map<String, CustomDirectory> getDirectoriesData(
  Iterable<io.FileSystemEntity> files,
) {
  final Map<String, List<io.FileSystemEntity>> scopedFiles = {};
  final Map<String, CustomDirectory> directories = {};

  for (var file in files) {
    if (file.statSync().type == io.FileSystemEntityType.directory) {
      // Handle empty directories.
      if (scopedFiles[file.path] == null) {
        final stats = file.statSync();
        directories[file.path] = CustomDirectory(
          path: file.path,
          size: stats.size,
          lastModified: stats.modified,
          dirEntity: file,
          childrenEntities: [],
        );
      } else {
        final statList = scopedFiles[file.path]!.map((e) => e.statSync());

        // Total size of the children.
        final int size = statList.map((e) => e.size).fold(0, (a, b) => a + b);

        // Sort dates, then get the last.
        final List<DateTime> lastModified = statList
            .map((e) => e.modified)
            .toList()
              ..sort((a, b) => a.compareTo(b));

        directories[file.path] = CustomDirectory(
          path: file.path,
          size: size,
          lastModified: lastModified.last,
          dirEntity: file,
          childrenEntities: scopedFiles[file.path]!,
        );

        // Clear the temporary map.
        scopedFiles[file.path]!.clear();
      }
    } else {
      // file example: fileName.pdf | ./test_files/flutter/lib/src
      // directory example: src | ./test_files/flutter/lib
      final split = file.path.split('/')..removeLast();
      final oldPath = split.join("/");

      if (scopedFiles[oldPath] != null) {
        scopedFiles[oldPath]!.add(file);
      } else {
        scopedFiles[oldPath] = [file];
      }
    }
  }

  return directories;
}
