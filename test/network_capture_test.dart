import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_debug_console/in_app_debug_console.dart';

/// Uses a real local HTTP server, so no widgets in this file (widget tests
/// replace HttpClient with a fake one).
void main() {
  late HttpServer server;
  final console = DebugConsole()..captureNetwork();

  setUpAll(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final body = await utf8.decodeStream(request);
      request.response
        ..statusCode = request.uri.path == '/missing' ? 404 : 200
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'path': request.uri.path, 'echo': body}));
      await request.response.close();
    });
  });

  tearDownAll(() => server.close(force: true));

  Future<String> send(String method, String path, [String? body]) async {
    final client = HttpClient();
    final request = await client.openUrl(
        method, Uri.parse('http://127.0.0.1:${server.port}$path'));
    request.headers.contentType = ContentType.json;
    if (body != null) request.write(body);
    final response = await request.close();
    final text = await utf8.decodeStream(response);
    client.close();
    return text;
  }

  test('records request and response', () async {
    final text = await send('POST', '/login', '{"user":"a"}');
    expect(jsonDecode(text)['echo'], '{"user":"a"}');

    final entry = console.network.last;
    expect(entry.method, 'POST');
    expect(entry.uri.path, '/login');
    expect(entry.status, NetworkStatus.completed);
    expect(entry.statusCode, 200);
    expect(entry.requestBody, '{"user":"a"}');
    expect(entry.requestHeaders['content-type'], contains('application/json'));
    expect(entry.responseBody, text);
    expect(entry.responseSize, utf8.encode(text).length);
    expect(entry.duration, isNotNull);
  });

  test('records error status codes', () async {
    await send('GET', '/missing');
    expect(console.network.last.statusCode, 404);
  });

  test('records failed connections', () async {
    // Nothing listens on this port.
    final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = closed.port;
    await closed.close();

    final client = HttpClient();
    await expectLater(
      client.getUrl(Uri.parse('http://127.0.0.1:$port/')),
      throwsA(isA<SocketException>()),
    );
    client.close();

    final entry = console.network.last;
    expect(entry.status, NetworkStatus.failed);
    expect(entry.error, isA<SocketException>());
  });
}
