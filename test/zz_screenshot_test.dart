// Temporary: renders console screens to PNG files for a visual check.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_debug_console/in_app_debug_console.dart';
import 'package:material_ui/material_ui.dart';

const outDir = String.fromEnvironment('OUT');
const fonts =
    '/home/rijan/Development/flutter_linux_3.44.6-stable/flutter/bin/cache/artifacts/material_fonts';

Future<void> loadFont(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(
      Future.value(ByteData.sublistView(File(f).readAsBytesSync())),
    );
  }
  await loader.load();
}

void main() {
  testWidgets('screenshots', (tester) async {
    await tester.runAsync(() async {
      await loadFont('Roboto', [
        '$fonts/Roboto-Regular.ttf',
        '$fonts/Roboto-Medium.ttf',
        '$fonts/Roboto-Bold.ttf',
        '$fonts/Roboto-Black.ttf',
      ]);
      await loadFont('MaterialIcons', ['$fonts/MaterialIcons-Regular.otf']);
      await loadFont('monospace', [
        '/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf',
        '/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf',
      ]);
    });

    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 24 * 3);
    addTearDown(tester.view.reset);

    final console = DebugConsole();
    final t = DateTime(2026, 12, 1, 21, 3, 13, 120);
    const base = 'http://10.0.2.2:4000/api/v1';

    NetworkEntry ok(
      String method,
      String path,
      int code,
      int ms,
      int size, {
      String? body,
      String? requestBody,
    }) =>
        NetworkEntry(
            method: method,
            uri: Uri.parse('$base$path'),
            startTime: t,
            requestHeaders: {
              'accept': 'application/json',
              'authorization': 'Bearer xxxxxxxxxxxxxxxx',
              if (requestBody != null) 'content-type': 'application/json',
            },
          )
          ..requestBody = requestBody
          ..requestSize = requestBody?.length ?? 0
          ..statusCode = code
          ..reasonPhrase = code == 200
              ? 'OK'
              : code == 201
              ? 'Created'
              : 'Unauthorized'
          ..responseHeaders = {
            'content-type': 'application/json; charset=utf-8',
            'x-powered-by': 'Express',
            'etag': 'W/"5c-1a2b3c"',
          }
          ..responseBody = body ?? '{"success":true,"data":[]}'
          ..responseSize = size
          ..endTime = t.add(Duration(milliseconds: ms));

    NetworkEntry failed(String path) =>
        NetworkEntry(method: 'GET', uri: Uri.parse('$base$path'), startTime: t)
          ..fail(const SocketException('Connection refused'));

    console
      ..addNetworkEntry(failed('/posts'))
      ..addNetworkEntry(failed('/rides?category=riding&limit=100'))
      ..addNetworkEntry(
        ok(
          'POST',
          '/auth/login',
          401,
          88,
          40,
          body: '{"errors":["Invalid login credentials"]}',
          requestBody: '{"email":"someone@example.com","password":"••••"}',
        ),
      )
      ..addNetworkEntry(
        ok(
          'POST',
          '/rides',
          201,
          212,
          180,
          requestBody: '{"title":"Morning ride","distanceKm":24}',
        ),
      )
      ..addNetworkEntry(ok('GET', '/notifications', 200, 143, 1320))
      ..addNetworkEntry(
        ok(
          'GET',
          '/places/nearby?lat=27.7154&lng=85.3123&radiusKm=100.0&active=true',
          200,
          489,
          102,
          body: '{"success":true,"data":[{"id":12,"name":"Nagarkot View Tower","distanceKm":21.4}],"meta":{"page":1,"total":1}}',
        ),
      );

    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Roboto'),
          builder: (context, child) => DebugConsoleOverlay(
            console: console,
            themeMode: ConsoleThemeMode.light,
            child: child!,
          ),
          home: const Scaffold(),
        ),
      ),
    );

    Future<void> shot(String name) async {
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final render =
            boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final image = await render.toImage(pixelRatio: 1.5);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('$outDir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
      });
    }

    await tester.tap(find.byIcon(Icons.terminal));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Network'));
    await shot('4_network_list');

    await tester.tap(find.textContaining('places/nearby'));
    await shot('5_request');

    await tester.tap(find.text('Response'));
    await shot('6_response');
  }, skip: outDir.isEmpty); // run with --dart-define=OUT=<dir>
}
