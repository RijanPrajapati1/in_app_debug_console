import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_debug_console/in_app_debug_console.dart';
import 'package:material_ui/material_ui.dart';

import 'package:in_app_debug_console_example/main.dart';

void main() {
  testWidgets('example app shows the console button', (tester) async {
    await tester.pumpWidget(const ExampleApp());

    expect(find.text('Debug console example'), findsOneWidget);
    expect(find.byIcon(Icons.terminal), findsOneWidget);

    DebugConsole.instance.i('hello from test');
    await tester.tap(find.byIcon(Icons.terminal));
    await tester.pumpAndSettle();

    expect(find.text('hello from test'), findsOneWidget);
  });
}
