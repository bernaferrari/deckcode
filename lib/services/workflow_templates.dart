import 'package:dev_cleaner/data/action_model.dart';
import 'package:dev_cleaner/data/action_type.dart';
import 'package:dev_cleaner/data/home_group.dart';
import 'package:dev_cleaner/data/item_model.dart';
import 'package:dev_cleaner/data/notification_model.dart';
import 'package:dev_cleaner/tailwind_colors.dart';

/// Pre-built workflow templates for common development tasks
class WorkflowTemplates {
  /// Get all available templates
  static List<TemplateGroup> getAllTemplates() {
    return [
      _reactTemplates(),
      _nodeTemplates(),
      _flutterTemplates(),
      _dockerTemplates(),
      _pythonTemplates(),
      _rustTemplates(),
    ];
  }

  /// React/JavaScript templates
  static TemplateGroup _reactTemplates() {
    return TemplateGroup(
      name: 'React',
      icon: '⚛️',
      description: 'JavaScript/React development workflows',
      templates: [
        WorkflowTemplate(
          name: 'Start Dev Server',
          description: 'Start React development server',
          commands: ['npm start'],
        ),
        WorkflowTemplate(
          name: 'Build for Production',
          description: 'Create optimized production build',
          commands: ['npm run build'],
        ),
        WorkflowTemplate(
          name: 'Run Tests',
          description: 'Run Jest test suite',
          commands: ['npm test -- --coverage'],
        ),
        WorkflowTemplate(
          name: 'Lint & Fix',
          description: 'Check and fix code style',
          commands: ['npm run lint', 'npm run format'],
        ),
        WorkflowTemplate(
          name: 'Install Dependencies',
          description: 'Clean install of dependencies',
          commands: ['rm -rf node_modules', 'npm install'],
        ),
      ],
    );
  }

  /// Node.js templates
  static TemplateGroup _nodeTemplates() {
    return TemplateGroup(
      name: 'Node.js',
      icon: '🟢',
      description: 'Node.js backend development workflows',
      templates: [
        WorkflowTemplate(
          name: 'Start Server',
          description: 'Start development server',
          commands: ['npm run dev'],
        ),
        WorkflowTemplate(
          name: 'Run Database Migrations',
          description: 'Apply pending database migrations',
          commands: ['npm run migrate'],
        ),
        WorkflowTemplate(
          name: 'Run Seeds',
          description: 'Populate database with seed data',
          commands: ['npm run seed'],
        ),
        WorkflowTemplate(
          name: 'Build & Deploy',
          description: 'Build and deploy to production',
          commands: ['npm run build', 'npm run deploy'],
        ),
      ],
    );
  }

  /// Flutter templates
  static TemplateGroup _flutterTemplates() {
    return TemplateGroup(
      name: 'Flutter',
      icon: '🔵',
      description: 'Flutter mobile app development workflows',
      templates: [
        WorkflowTemplate(
          name: 'Get Dependencies',
          description: 'Download and update Flutter packages',
          commands: ['flutter pub get'],
        ),
        WorkflowTemplate(
          name: 'Run App (iOS)',
          description: 'Build and run on iOS device',
          commands: ['flutter run -d ios'],
        ),
        WorkflowTemplate(
          name: 'Run App (Android)',
          description: 'Build and run on Android device',
          commands: ['flutter run -d android'],
        ),
        WorkflowTemplate(
          name: 'Build Release APK',
          description: 'Build optimized APK for Android',
          commands: ['flutter build apk --release'],
        ),
        WorkflowTemplate(
          name: 'Build Release IPA',
          description: 'Build optimized IPA for iOS',
          commands: ['flutter build ios --release'],
        ),
        WorkflowTemplate(
          name: 'Analyze Code',
          description: 'Run Dart analyzer',
          commands: ['flutter analyze'],
        ),
        WorkflowTemplate(
          name: 'Run Tests',
          description: 'Run Flutter widget tests',
          commands: ['flutter test'],
        ),
      ],
    );
  }

  /// Docker templates
  static TemplateGroup _dockerTemplates() {
    return TemplateGroup(
      name: 'Docker',
      icon: '🐳',
      description: 'Container and Docker workflows',
      templates: [
        WorkflowTemplate(
          name: 'Build Image',
          description: 'Build Docker image',
          commands: ['docker build -t myapp:latest .'],
        ),
        WorkflowTemplate(
          name: 'Run Container',
          description: 'Start container from image',
          commands: ['docker run -p 3000:3000 myapp:latest'],
        ),
        WorkflowTemplate(
          name: 'Docker Compose Up',
          description: 'Start services with docker-compose',
          commands: ['docker-compose up -d'],
        ),
        WorkflowTemplate(
          name: 'Docker Compose Down',
          description: 'Stop services',
          commands: ['docker-compose down'],
        ),
        WorkflowTemplate(
          name: 'Remove All Containers',
          description: 'Clean up stopped containers',
          commands: ['docker container prune -f'],
        ),
      ],
    );
  }

  /// Python templates
  static TemplateGroup _pythonTemplates() {
    return TemplateGroup(
      name: 'Python',
      icon: '🐍',
      description: 'Python development workflows',
      templates: [
        WorkflowTemplate(
          name: 'Create Virtual Environment',
          description: 'Set up Python virtual environment',
          commands: ['python3 -m venv venv', 'source venv/bin/activate'],
        ),
        WorkflowTemplate(
          name: 'Install Dependencies',
          description: 'Install from requirements.txt',
          commands: ['pip install -r requirements.txt'],
        ),
        WorkflowTemplate(
          name: 'Run Server',
          description: 'Start Flask/Django development server',
          commands: ['python manage.py runserver'],
        ),
        WorkflowTemplate(
          name: 'Run Tests',
          description: 'Run pytest test suite',
          commands: ['pytest'],
        ),
        WorkflowTemplate(
          name: 'Freeze Dependencies',
          description: 'Save installed packages',
          commands: ['pip freeze > requirements.txt'],
        ),
      ],
    );
  }

  /// Rust templates
  static TemplateGroup _rustTemplates() {
    return TemplateGroup(
      name: 'Rust',
      icon: '🦀',
      description: 'Rust development workflows',
      templates: [
        WorkflowTemplate(
          name: 'Build Project',
          description: 'Compile release binary',
          commands: ['cargo build --release'],
        ),
        WorkflowTemplate(
          name: 'Run Project',
          description: 'Build and run in debug mode',
          commands: ['cargo run'],
        ),
        WorkflowTemplate(
          name: 'Run Tests',
          description: 'Execute all tests',
          commands: ['cargo test'],
        ),
        WorkflowTemplate(
          name: 'Format Code',
          description: 'Format with rustfmt',
          commands: ['cargo fmt'],
        ),
        WorkflowTemplate(
          name: 'Lint Code',
          description: 'Check code with clippy',
          commands: ['cargo clippy'],
        ),
      ],
    );
  }

  /// Convert a template to a HomeGroup for import
  static HomeGroup templateToHomeGroup(
    WorkflowTemplate template, {
    AppColorsEnum? color,
  }) {
    final actions = template.commands
        .map((cmd) => ActionModel(
              value: cmd,
              type: ActionType.sh,
            ))
        .toList();

    return HomeGroup(
      name: template.name,
      description: template.description,
      items: [
        ItemModel(
          name: template.name,
          actions: actions,
          color: color ?? AppColorsEnum.blue,
          notification: const NotificationModel(
            isEnabled: false,
            alert: false,
            sound: false,
          ),
          description: template.description,
        ),
      ],
    );
  }

  /// Convert multiple templates to HomeGroup
  static HomeGroup templateGroupToHomeGroup(
    TemplateGroup group,
    List<WorkflowTemplate> selectedTemplates,
  ) {
    final items = selectedTemplates.map((template) {
      final actions = template.commands
          .map((cmd) => ActionModel(
                value: cmd,
                type: ActionType.sh,
              ))
          .toList();

      return ItemModel(
        name: template.name,
        actions: actions,
        color: _getColorForGroup(group.name),
        notification: const NotificationModel(
          isEnabled: false,
          alert: false,
          sound: false,
        ),
        description: template.description,
      );
    }).toList();

    return HomeGroup(
      name: '${group.name} Templates',
      description: group.description,
      items: items,
    );
  }

  /// Get color for template group
  static AppColorsEnum _getColorForGroup(String groupName) {
    switch (groupName.toLowerCase()) {
      case 'react':
        return AppColorsEnum.cyan;
      case 'node.js':
        return AppColorsEnum.green;
      case 'flutter':
        return AppColorsEnum.blue;
      case 'docker':
        return AppColorsEnum.sky;
      case 'python':
        return AppColorsEnum.yellow;
      case 'rust':
        return AppColorsEnum.orange;
      default:
        return AppColorsEnum.indigo;
    }
  }
}

/// A group of workflow templates
class TemplateGroup {
  final String name;
  final String icon;
  final String description;
  final List<WorkflowTemplate> templates;

  TemplateGroup({
    required this.name,
    required this.icon,
    required this.description,
    required this.templates,
  });
}

/// A single workflow template
class WorkflowTemplate {
  final String name;
  final String description;
  final List<String> commands;

  WorkflowTemplate({
    required this.name,
    required this.description,
    required this.commands,
  });
}
