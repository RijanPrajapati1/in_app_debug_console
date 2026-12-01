import 'package:material_ui/material_ui.dart';
import 'package:in_app_debug_console/in_app_debug_console.dart';

void main() {
  // Captures print(), Flutter errors and uncaught errors.
  DebugConsole.runGuarded(() => runApp(const ExampleApp()));
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Debug console example',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.dark,
      ),
      // Follows the device setting. The console matches it automatically.
      themeMode: ThemeMode.system,
      builder: (context, child) => DebugConsoleOverlay(child: child!),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final console = DebugConsole.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Debug console example')),
      body: Center(
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            ElevatedButton(
              // ignore: avoid_print
              onPressed: () => print('Hello from print()'),
              child: const Text('print()'),
            ),
            ElevatedButton(
              onPressed: () => console.i('User tapped the info button'),
              child: const Text('Info'),
            ),
            ElevatedButton(
              onPressed: () => console.w('Cache is almost full'),
              child: const Text('Warning'),
            ),
            ElevatedButton(
              onPressed: () => throw StateError('Something broke'),
              child: const Text('Throw error'),
            ),
          ],
        ),
      ),
    );
  }
}
