# FlowCmd: The Visual Makefile Replacement

Run your Makefiles visually. Import targets with one click. No terminal required.

[![Flutter](https://img.shields.io/badge/Flutter-3.35.5+-blue.svg)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.9.2+-orange.svg)](https://dart.dev)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

## What is FlowCmd?

**Make is powerful but CLI-only.** FlowCmd brings your build scripts to a beautiful, modern UI where anyone can run them—even non-developers.

Transform your Makefile into a visual workflow app:

```bash
# Traditional Make
$ make build
$ make test
$ make deploy

# FlowCmd - Click and Run
Click "Build" → Click "Test" → Click "Deploy"
```

### The Problem

- **Make targets are hidden** - Users must know the target names
- **CLI is intimidating** - Non-developers avoid the terminal
- **No discoverability** - No way to see all available commands
- **No feedback** - No visual confirmation of what's running

### The Solution

FlowCmd imports your Makefile targets and creates a beautiful UI where:
- ✅ Anyone can see available commands
- ✅ One click to run any workflow
- ✅ Live terminal feedback
- ✅ Success/error notifications
- ✅ Cross-platform (macOS, Windows, Linux)

## Features

### 🎯 One-Click Makefile Import

Import all your Makefile targets instantly:

1. Open FlowCmd
2. Click "Import Makefile"
3. Select your Makefile
4. Confirm import
5. All targets appear as workflows

Supports:
- Standard Makefile syntax
- Multi-line commands
- Comments and descriptions
- Target dependencies
- All platforms (macOS, Windows, Linux)

### 📚 30+ Pre-Built Workflow Templates

Pre-configured workflows for popular frameworks:

**React (5 templates)**
- Start Dev Server
- Build for Production
- Run Tests
- Lint & Fix Code
- Install Dependencies

**Node.js (4 templates)**
- Start Server
- Run Database Migrations
- Run Seeds
- Build & Deploy

**Flutter (7 templates)**
- Get Dependencies
- Run App (iOS)
- Run App (Android)
- Build Release APK
- Build Release IPA
- Analyze Code
- Run Tests

**Docker (5 templates)**
- Build Image
- Run Container
- Docker Compose Up
- Docker Compose Down
- Remove All Containers

**Python (5 templates)**
- Create Virtual Environment
- Install Dependencies
- Run Server
- Run Tests
- Freeze Dependencies

**Rust (5 templates)**
- Build Project
- Run Project
- Run Tests
- Format Code
- Lint Code

**Total: 31 templates** ready to import

### 🎨 Beautiful, Modern UI

- Material Design 3 with dark mode support
- Smooth animations and transitions
- Staggered list animations
- Hover effects on desktop
- Color-coded workflows
- Real-time terminal output

### 🔧 Complete Workflow Management

- Create custom workflows
- Edit existing workflows
- Add multiple commands per workflow
- Set up notifications
- Run workflows sequentially or in parallel
- View live output in terminal panel

### 🚀 Developer Experience

- Fast (Makefile parsing <100ms)
- Zero configuration
- Cross-platform out of the box
- Beautiful error messages
- Context-aware help

## Quick Start

### Installation

**macOS** (Intel & Apple Silicon)
```bash
# Download from releases or build from source
```

**Windows**
```bash
# Download from releases or build from source
```

**Linux**
```bash
# Download from releases or build from source
```

### Build from Source

```bash
# Clone the repository
git clone https://github.com/yourusername/flowcmd.git
cd flowcmd

# Install dependencies
flutter pub get

# Run the app
flutter run -d macos  # or windows, linux
```

## How It Works

### Workflow Architecture

```
FlowCmd App
├── Home Panel
│   ├── Workflow Groups
│   │   ├── Workflow 1 (Multiple Commands)
│   │   ├── Workflow 2 (Multiple Commands)
│   │   └── ...
│   └── Import Options
│       ├── Import Makefile
│       └── Choose Template
├── Details Panel
│   ├── Edit Workflow
│   ├── Manage Commands
│   └── Notifications
└── Terminal Panel
    ├── Live Output
    ├── Success/Error Status
    └── Execution History
```

### Makefile Import Process

1. **File Selection** - Native file picker dialog
2. **Parsing** - Regex-based Makefile parser
3. **Validation** - Checks for valid Makefile format
4. **Confirmation** - Shows what will be imported
5. **Import** - Adds targets as workflows
6. **Storage** - Persists to app state

### Command Execution

```
User clicks "Run"
→ Workflow queued
→ Each command executed sequentially
→ Live output streamed to terminal
→ Success/error notification shown
→ Command logged to history
```

## Template Categories

### Web Development
- **React**: Modern JavaScript/React workflows
- **Node.js**: Backend and API development

### Mobile Development
- **Flutter**: Cross-platform mobile apps

### DevOps & Infrastructure
- **Docker**: Container and orchestration workflows

### Backend
- **Python**: Web frameworks and data science
- **Rust**: System programming and performance-critical apps

## Why FlowCmd?

### For Developers
- **Faster**: Click instead of typing
- **Easier**: Share workflows with non-technical teammates
- **Better**: Visual feedback and history
- **Cleaner**: Centralized workflow management

### For Teams
- **Discoverability**: Everyone can see what's available
- **Consistency**: Same commands, same results
- **Safety**: Prevent typos and mistakes
- **Training**: Visual introduction to project workflows

### For CI/CD
- **Quick testing**: Run builds locally before pushing
- **Debugging**: Visual feedback for build failures
- **Monitoring**: See what's running in real-time
- **History**: Track what was executed and when

## Real-World Examples

### Example 1: React Project

```bash
# Traditional
$ npm install
$ npm start
$ npm test
$ npm run build
$ npm run deploy

# With FlowCmd - Visual one-click workflows
```

### Example 2: Flutter App

```bash
# Traditional
$ flutter pub get
$ flutter run -d ios
$ flutter build ios --release
$ flutter test

# With FlowCmd - All available in UI
```

### Example 3: Docker Stack

```bash
# Traditional
$ docker-compose up -d
$ docker-compose exec api npm run migrate
$ docker-compose logs -f

# With FlowCmd - Visual management
```

## Competitive Analysis

| Feature | Make | Shell Scripts | FlowCmd |
|---------|------|---------------|---------|
| Visual UI | ❌ | ❌ | ✅ |
| Makefile Support | ✅ | ❌ | ✅ |
| Predefined Templates | ❌ | ❌ | ✅ |
| Non-technical Friendly | ❌ | ❌ | ✅ |
| Cross-platform | ✅ | ❌ (Unix-only) | ✅ |
| Live Output | Limited | ✅ | ✅ |
| Easy Sharing | ❌ | ❌ | ✅ |

## Technical Details

### Architecture

- **Framework**: Flutter 3.35.5+
- **State Management**: Bloc (Cubit pattern)
- **Theming**: Material Design 3 with FlexColorScheme
- **Icons**: PhosphorIcons (2.1.0)
- **Navigation**: Beamer (declarative routing)
- **Serialization**: JSON annotation + json_serializable
- **File Picker**: file_selector (cross-platform)

### Core Components

**Home Panel**
- Displays workflow groups
- Import button
- Add group button
- Staggered animations

**Details Panel**
- Edit workflow properties
- Manage commands
- Configure notifications
- Delete workflows

**Terminal Panel**
- Live command output
- Success/error status
- Execution history
- Clear output button

**Dialogs**
- Import confirmation
- Create workflow
- Edit workflow
- Delete confirmation

### Data Models

```dart
HomeModel {
  name: String
  description: String
  groups: List<HomeGroup>
}

HomeGroup {
  name: String
  description: String
  items: List<ItemModel>  // Workflows
}

ItemModel {
  name: String
  description: String
  actions: List<ActionModel>  // Commands
  color: AppColorsEnum
  notification: NotificationModel
}

ActionModel {
  type: ActionType (sh, cd, delay)
  value: String (command/path/milliseconds)
}
```

## Roadmap

### Phase 5 (Next)
- [ ] Templates UI and browser
- [ ] Favorites/recent workflows
- [ ] Search and filter
- [ ] Keyboard shortcuts

### Phase 6
- [ ] Export workflows to Makefile
- [ ] Workflow versioning
- [ ] Team collaboration features
- [ ] Cloud sync

### Phase 7
- [ ] Plugin system
- [ ] Custom variables/secrets
- [ ] Webhook integration
- [ ] REST API

### Phase 8
- [ ] Mobile version (iOS/Android)
- [ ] Web version
- [ ] VS Code extension
- [ ] JetBrains IDE plugin

## System Requirements

### macOS
- macOS 10.15 or later
- Intel or Apple Silicon
- 50MB disk space

### Windows
- Windows 10 or later
- 50MB disk space

### Linux
- Ubuntu 16.04 or later (or equivalent)
- 50MB disk space

## Contributing

Contributions are welcome! Here's how to help:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Make your changes
4. Commit your changes (`git commit -m 'Add amazing feature'`)
5. Push to the branch (`git push origin feature/amazing-feature`)
6. Open a Pull Request

## Development Setup

```bash
# Clone
git clone https://github.com/yourusername/flowcmd.git
cd flowcmd

# Install dependencies
flutter pub get

# Run on macOS
flutter run -d macos

# Run on Windows
flutter run -d windows

# Run on Linux
flutter run -d linux

# Run tests
flutter test

# Build release
flutter build macos --release
flutter build windows --release
flutter build linux --release
```

## Code Structure

```
lib/
├── app/
│   ├── cubit/
│   │   ├── home_cubit.dart
│   │   ├── detail_cubit.dart
│   │   ├── process_cubit.dart
│   │   └── ...
│   └── app.dart
├── data/
│   ├── home_model.dart
│   ├── home_group.dart
│   ├── item_model.dart
│   ├── action_model.dart
│   └── ...
├── services/
│   ├── makefile_parser.dart
│   ├── makefile_import_service.dart
│   ├── workflow_templates.dart
│   └── process_service.dart
├── home/
│   ├── home_panel.dart
│   └── superior_home_screen.dart
├── details/
│   ├── details_screen.dart
│   ├── actions_panel.dart
│   ├── terminal_panel.dart
│   └── widgets/
├── theme/
│   ├── design_system.dart
│   ├── app_theme.dart
│   └── tailwind_colors.dart
├── widgets/
│   ├── animation_helpers.dart
│   ├── empty_state.dart
│   └── ...
└── main.dart
```

## FAQ

### Can I import multiple Makefiles?
Yes! Import as many as you want. Each import creates a new workflow group.

### Can I edit imported workflows?
Yes! Click the edit button on any workflow to modify commands and settings.

### Do imported workflows sync with my Makefile?
Not yet, but it's on the roadmap. Currently, FlowCmd stores workflows independently.

### Can I export workflows back to Makefile?
Not yet, but it's coming in Phase 6.

### What if my Makefile has unsupported syntax?
FlowCmd supports standard Makefile syntax. Advanced features like variables and conditionals will be skipped but won't break the import. Simple commands will still import correctly.

### Is my data saved?
Yes! Workflows are saved to disk automatically.

### Can I use FlowCmd for non-Makefile projects?
Absolutely! Create workflows manually for shell scripts, npm scripts, docker commands, or anything you run frequently.

### What's the performance impact?
Minimal! Makefile parsing takes <100ms. Command execution depends on what you're running.

## License

MIT License - see LICENSE file for details

## Support & Feedback

- **GitHub Issues**: [Report bugs and request features](https://github.com/yourusername/flowcmd/issues)
- **Discussions**: [Ask questions and share ideas](https://github.com/yourusername/flowcmd/discussions)
- **Twitter**: [@flowcmd](https://twitter.com/flowcmd)

## Acknowledgments

Built with love using:
- [Flutter](https://flutter.dev) - Beautiful UI framework
- [Bloc](https://bloclibrary.dev) - State management
- [PhosphorIcons](https://phosphoricons.com) - Beautiful icons
- [FlexColorScheme](https://pub.dev/packages/flex_color_scheme) - Theming

## Changelog

See [CHANGELOG.md](CHANGELOG.md) for release history.

---

**Ready to make your workflows beautiful?** Download FlowCmd today and transform how you run your build scripts.

Made with ❤️ for developers who love clean interfaces.
