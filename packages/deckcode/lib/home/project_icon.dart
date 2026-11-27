import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:deckcode/projects/projects_provider.dart';
import 'package:deckcode/theme/app_type.dart';

/// A project's own icon (favicon or app icon) when it has one; otherwise a
/// monogram tile in a colour picked from its name, so every project is
/// recognisable at a glance.
class ProjectIcon extends ConsumerWidget {
  final Project project;
  final double size;

  const ProjectIcon({super.key, required this.project, this.size = 18});

  static const _tints = [
    Color(0xFFB4533C),
    Color(0xFF3F7A5A),
    Color(0xFF4A6FA5),
    Color(0xFF8A5A9E),
    Color(0xFFB08A3A),
    Color(0xFF3E8A8A),
    Color(0xFF9E4F6E),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = ref.watch(projectIconProvider(project.path)).value;
    final radius = BorderRadius.circular(size * 0.24);

    if (file != null) {
      return ClipRRect(
        borderRadius: radius,
        child: Image.file(
          file,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          cacheWidth: (size * 3).round(),
          errorBuilder: (_, _, _) => _monogram(radius),
        ),
      );
    }
    return _monogram(radius);
  }

  Widget _monogram(BorderRadius radius) {
    final name = project.name;
    final tint =
        _tints[name.codeUnits.fold(0, (a, b) => a + b) % _tints.length];
    final letter = name.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.22),
        borderRadius: radius,
        border: Border.all(color: tint.withValues(alpha: 0.5), width: 0.8),
      ),
      child: Text(
        letter.isEmpty ? '·' : letter.characters.first.toUpperCase(),
        style: AppType.sans(
          size: size * 0.58,
          weight: FontWeight.w700,
          color: Color.lerp(tint, Colors.white, 0.55),
        ).copyWith(height: 1),
      ),
    );
  }
}
