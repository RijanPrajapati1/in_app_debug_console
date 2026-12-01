import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_debug_console/in_app_debug_console.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('DebugConsole', () {
    test('stores entries with the right level', () {
      final console = DebugConsole();
      console.d('debug');
      console.i('info');
      console.w('warning');
      console.e('error', StateError('boom'));

      expect(console.entries.map((e) => e.level), LogLevel.values);
      expect(console.entries.last.error, isA<StateError>());
    });

    test('drops the oldest entries past maxEntries', () {
      final console = DebugConsole(maxEntries: 3);
      for (var i = 0; i < 5; i++) {
        console.log('$i');
      }
      expect(console.entries.map((e) => e.message), ['2', '3', '4']);
    });

    test('clear and export', () {
      final console = DebugConsole()..i('hello');
      expect(console.export(), contains('INFO: hello'));
      console.clear();
      expect(console.entries, isEmpty);
    });
  });

  group('DebugConsoleOverlay', () {
    Widget app(DebugConsole console, {bool enabled = true}) => MaterialApp(
          builder: (context, child) => DebugConsoleOverlay(
            console: console,
            enabled: enabled,
            child: child!,
          ),
          home: const Scaffold(body: Text('home')),
        );

    testWidgets('opens, shows logs, filters and closes', (tester) async {
      final console = DebugConsole()
        ..i('info message')
        ..w('warning message');
      await tester.pumpWidget(app(console));

      await tester.tap(find.byIcon(Icons.terminal));
      await tester.pumpAndSettle();
      expect(find.text('info message'), findsOneWidget);
      expect(find.text('warning message'), findsOneWidget);

      // Level filter chip.
      await tester.tap(find.text('Warning'));
      await tester.pumpAndSettle();
      expect(find.text('info message'), findsNothing);
      expect(find.text('warning message'), findsOneWidget);

      // Search box.
      await tester.tap(find.text('All'));
      await tester.enterText(find.byType(TextField), 'info');
      await tester.pumpAndSettle();
      expect(find.text('info message'), findsOneWidget);
      expect(find.text('warning message'), findsNothing);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.text('info message'), findsNothing);
      expect(find.byIcon(Icons.terminal), findsOneWidget);
    });

    testWidgets('new logs appear while the console is open', (tester) async {
      final console = DebugConsole();
      await tester.pumpWidget(app(console));
      await tester.tap(find.byIcon(Icons.terminal));
      await tester.pumpAndSettle();

      console.e('late error');
      await tester.pumpAndSettle();
      expect(find.text('late error'), findsOneWidget);
    });

    testWidgets('follows the app theme and the bulb switches it',
        (tester) async {
      Color panelColor() => tester
          .widget<Material>(find.byKey(const ValueKey('debug-console-panel')))
          .color!;

      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        builder: (context, child) =>
            DebugConsoleOverlay(console: DebugConsole(), child: child!),
        home: const Scaffold(),
      ));
      await tester.tap(find.byIcon(Icons.terminal));
      await tester.pumpAndSettle();

      final darkColor = panelColor();
      expect(darkColor.computeLuminance(), lessThan(0.1));

      await tester.tap(find.byTooltip('Switch to light mode'));
      await tester.pumpAndSettle();
      expect(panelColor().computeLuminance(), greaterThan(0.9));

      await tester.tap(find.byTooltip('Switch to dark mode'));
      await tester.pumpAndSettle();
      expect(panelColor(), darkColor);
    });

    testWidgets('button starts on the right side', (tester) async {
      await tester.pumpWidget(app(DebugConsole()));
      final center = tester.getCenter(find.byIcon(Icons.terminal));
      final width =
          tester.view.physicalSize.width / tester.view.devicePixelRatio;
      expect(center.dx, greaterThan(width / 2));
    });

    testWidgets('shows nothing when disabled', (tester) async {
      await tester.pumpWidget(app(DebugConsole(), enabled: false));
      expect(find.byIcon(Icons.terminal), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });
  });
}
