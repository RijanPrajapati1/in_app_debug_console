# in_app_debug_console

See your logs, `print()` output and errors directly inside your running Flutter app. Useful when testing on a real device without a computer attached.

## Features

- Draggable button that opens a full-screen console
- Captures `print()`, `debugPrint()`, Flutter errors and uncaught errors
- Log levels (debug, info, warning, error) with color coding
- Search and filter by level
- Tap an entry to see its error and stack trace, long-press to copy it
- Only shown in debug builds by default

## Getting started

```yaml
dependencies:
  in_app_debug_console: ^0.1.0
```

## Usage

```dart
import 'package:in_app_debug_console/in_app_debug_console.dart';

void main() {
  DebugConsole.runGuarded(() => runApp(const MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      builder: (context, child) => DebugConsoleOverlay(child: child!),
      home: const HomePage(),
    );
  }
}
```

Log your own messages:

```dart
DebugConsole.instance.i('User signed in');
DebugConsole.instance.w('Slow response');
DebugConsole.instance.e('Request failed', error, stackTrace);
```

To show the console in release builds too (for testers), pass `enabled: true` to `DebugConsoleOverlay`.
