import 'package:flutter/rendering.dart';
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

    test('NetworkEntry builds a cURL command', () {
      final entry = NetworkEntry(
        method: 'post',
        uri: Uri.parse('https://api.example.com/login'),
        requestHeaders: {'content-type': 'application/json'},
      )..requestBody = '{"name":"it\'s me"}';

      expect(
        entry.toCurl(),
        "curl -X POST 'https://api.example.com/login' \\\n"
        "  -H 'content-type: application/json' \\\n"
        "  --data-raw '{\"name\":\"it'\\''s me\"}'",
      );
    });
  });

  group('DebugConsoleOverlay', () {
    Widget app(DebugConsole console, {bool enabled = true, Widget? home}) =>
        MaterialApp(
          builder: (context, child) => DebugConsoleOverlay(
            console: console,
            enabled: enabled,
            child: child!,
          ),
          home: home ?? const Scaffold(body: Text('home')),
        );

    Future<void> openConsole(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.terminal));
      await tester.pumpAndSettle();
    }

    Future<void> openLogs(WidgetTester tester) async {
      await openConsole(tester);
      await tester.tap(find.text('Logs'));
      await tester.pumpAndSettle();
    }

    Future<void> pressBack(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    testWidgets('opens, shows logs, filters and closes', (tester) async {
      final console = DebugConsole()
        ..i('info message')
        ..w('warning message');
      await tester.pumpWidget(app(console));
      await openLogs(tester);

      expect(find.text('info message'), findsOneWidget);
      expect(find.text('warning message'), findsOneWidget);

      await tester.tap(find.text('Warning'));
      await tester.pumpAndSettle();
      expect(find.text('info message'), findsNothing);
      expect(find.text('warning message'), findsOneWidget);

      await tester.tap(find.text('All'));
      await tester.enterText(find.byType(TextField), 'info');
      await tester.pumpAndSettle();
      expect(find.text('info message'), findsOneWidget);
      expect(find.text('warning message'), findsNothing);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.text('info message'), findsNothing);
      expect(find.byIcon(Icons.terminal), findsOneWidget);
    });

    testWidgets('tapping a log opens its details', (tester) async {
      final console = DebugConsole()
        ..e('Payment failed', StateError('card declined'));
      await tester.pumpWidget(app(console));
      await openLogs(tester);

      await tester.tap(find.text('Payment failed'));
      await tester.pumpAndSettle();
      expect(find.text('Log details'), findsOneWidget);
      expect(find.text('Bad state: card declined'), findsOneWidget);

      // Back closes the details page, then the console.
      await pressBack(tester);
      expect(find.text('Log details'), findsNothing);
      expect(find.text('Payment failed'), findsOneWidget);

      await pressBack(tester);
      expect(find.text('Payment failed'), findsNothing);
      expect(find.byIcon(Icons.terminal), findsOneWidget);
    });

    testWidgets('back closes the console, not the app screen under it',
        (tester) async {
      final navigatorKey = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MaterialApp(
        navigatorKey: navigatorKey,
        builder: (context, child) =>
            DebugConsoleOverlay(console: DebugConsole(), child: child!),
        home: const Scaffold(body: Text('first screen')),
      ));
      navigatorKey.currentState!.push(MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('second screen')),
      ));
      await tester.pumpAndSettle();

      await openConsole(tester);
      await pressBack(tester);

      expect(find.byKey(const ValueKey('debug-console-panel')), findsNothing);
      expect(find.text('second screen'), findsOneWidget);
    });

    testWidgets('newest log is at the top', (tester) async {
      final console = DebugConsole()
        ..i('older log')
        ..i('newer log');
      await tester.pumpWidget(app(console));
      await openLogs(tester);

      expect(
        tester.getTopLeft(find.text('newer log')).dy,
        lessThan(tester.getTopLeft(find.text('older log')).dy),
      );
    });

    testWidgets('new logs appear while the console is open', (tester) async {
      final console = DebugConsole();
      await tester.pumpWidget(app(console));
      await openLogs(tester);

      console.e('late error');
      await tester.pumpAndSettle();
      expect(find.text('late error'), findsOneWidget);
    });

    testWidgets('network tab lists requests and shows details', (tester) async {
      final console = DebugConsole();
      console.addNetworkEntry(
        NetworkEntry(
          method: 'GET',
          uri: Uri.parse('https://api.example.com/users?page=2'),
          requestHeaders: {'accept': 'application/json'},
        )
          ..statusCode = 200
          ..reasonPhrase = 'OK'
          ..responseHeaders = {'content-type': 'application/json'}
          ..responseBody = '{"users":[{"id":1}]}'
          ..responseSize = 20
          ..endTime = DateTime.now(),
      );
      console.addNetworkEntry(
        NetworkEntry(
            method: 'POST', uri: Uri.parse('https://api.example.com/login'))
          ..fail(const SocketExceptionLike('No internet')),
      );

      await tester.pumpWidget(app(console));
      await openConsole(tester);
      await tester.tap(find.text('Network'));
      await tester.pumpAndSettle();

      expect(find.text('https://api.example.com/users?page=2'), findsOneWidget);
      expect(find.text('https://api.example.com/login'), findsOneWidget);
      expect(find.text('Failed'), findsWidgets);

      await tester.tap(find.text('https://api.example.com/users?page=2'));
      await tester.pumpAndSettle();
      expect(find.text('Request'), findsOneWidget);
      expect(find.text('https://api.example.com/users?page=2'), findsOneWidget);

      await tester.tap(find.text('Response'));
      await tester.pumpAndSettle();
      // JSON is pretty-printed.
      expect(find.textContaining('"users": ['), findsOneWidget);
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
      await openConsole(tester);

      final darkColor = panelColor();
      expect(darkColor.computeLuminance(), lessThan(0.1));

      await tester.tap(find.byTooltip('Switch to light mode'));
      await tester.pumpAndSettle();
      expect(panelColor().computeLuminance(), greaterThan(0.9));

      await tester.tap(find.byTooltip('Switch to dark mode'));
      await tester.pumpAndSettle();
      expect(panelColor(), darkColor);
    });

    testWidgets('tools tab switches debug flags', (tester) async {
      await tester.pumpWidget(app(DebugConsole()));
      await openConsole(tester);
      await tester.tap(find.text('Tools'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Layout bounds'));
      await tester.pumpAndSettle();
      expect(debugPaintSizeEnabled, isTrue);

      await tester.tap(find.text('Performance overlay'));
      await tester.pumpAndSettle();
      expect(find.byType(PerformanceOverlay), findsOneWidget);

      await tester.drag(find.text('Slow animations'), const Offset(0, -400));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Turn everything off'));
      await tester.pumpAndSettle();
      expect(debugPaintSizeEnabled, isFalse);
      expect(find.byType(PerformanceOverlay), findsNothing);
    });

    testWidgets('info tab shows device details', (tester) async {
      await tester.pumpWidget(app(DebugConsole()));
      await openConsole(tester);
      await tester.tap(find.text('Info').first);
      await tester.pumpAndSettle();

      expect(find.text('Build mode'), findsOneWidget);
      expect(find.text('Debug'), findsOneWidget);
      expect(find.text('Frames / sec'), findsOneWidget);

      // Closing stops the once-a-second refresh timer.
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
    });

    testWidgets('button starts at the top right', (tester) async {
      await tester.pumpWidget(app(DebugConsole()));
      final size = tester.view.physicalSize / tester.view.devicePixelRatio;
      final center = tester.getCenter(find.byIcon(Icons.terminal));
      expect(center.dx, greaterThan(size.width * 0.8));
      expect(center.dy, lessThan(size.height * 0.3));
    });

    testWidgets('dragged button settles on the nearest edge', (tester) async {
      await tester.pumpWidget(app(DebugConsole()));
      final size = tester.view.physicalSize / tester.view.devicePixelRatio;

      // Drag most of the way to the left and down, then let go.
      await tester.drag(
        find.byIcon(Icons.terminal),
        Offset(-size.width * 0.7, 200),
      );
      await tester.pumpAndSettle();

      final center = tester.getCenter(find.byIcon(Icons.terminal));
      expect(center.dx, lessThan(size.width * 0.1));
      expect(center.dy, greaterThan(size.height * 0.3));

      // Still opens with a tap after dragging.
      await openConsole(tester);
      expect(find.byKey(const ValueKey('debug-console-panel')), findsOneWidget);
    });

    testWidgets('shows nothing when disabled', (tester) async {
      await tester.pumpWidget(app(DebugConsole(), enabled: false));
      expect(find.byIcon(Icons.terminal), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });
  });
}

class SocketExceptionLike implements Exception {
  const SocketExceptionLike(this.message);
  final String message;
  @override
  String toString() => message;
}
