// Many apps still use Flutter's built-in material library, while this package
// may resolve to the separate material_ui package. The console must work
// either way.
// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart' as flutter_material;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_debug_console/in_app_debug_console.dart';

void main() {
  testWidgets('works in an app built with package:flutter/material.dart',
      (tester) async {
    final console = DebugConsole()..e('Payment failed', StateError('declined'));

    await tester.pumpWidget(flutter_material.MaterialApp(
      builder: (context, child) =>
          DebugConsoleOverlay(console: console, child: child!),
      home: const flutter_material.Scaffold(body: Text('home')),
    ));

    await tester.tap(find.byIcon(flutter_material.Icons.terminal));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Logs'));
    await tester.pumpAndSettle();

    // Search field, detail page app bar and tooltips all need Material
    // localizations.
    await tester.enterText(find.byType(EditableText), 'Payment');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Payment failed'));
    await tester.pumpAndSettle();
    expect(find.text('Log details'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
