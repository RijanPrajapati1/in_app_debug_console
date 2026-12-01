import 'dart:convert';

/// Where an HTTP request is in its life.
enum NetworkStatus { pending, completed, failed }

/// One HTTP request and its response.
///
/// Entries are created when a request starts and filled in as it runs, so
/// the fields change over time.
class NetworkEntry {
  NetworkEntry({
    required String method,
    required this.uri,
    DateTime? startTime,
    Map<String, String>? requestHeaders,
  }) : method = method.toUpperCase(),
       startTime = startTime ?? DateTime.now(),
       requestHeaders = requestHeaders ?? {};

  final String method;
  final Uri uri;
  final DateTime startTime;

  Map<String, String> requestHeaders;

  /// Request body as text, or null when there was none or it was binary.
  String? requestBody;

  /// Request body size in bytes.
  int requestSize = 0;

  int? statusCode;
  String? reasonPhrase;
  Map<String, String> responseHeaders = {};

  /// Response body as text, or null when there was none or it was binary.
  String? responseBody;

  /// Response body size in bytes.
  int responseSize = 0;

  /// True when a body was too large and only the start was kept.
  bool requestBodyTruncated = false;
  bool responseBodyTruncated = false;

  /// Set when the request failed before a full response arrived.
  Object? error;

  DateTime? endTime;

  NetworkStatus get status {
    if (error != null) return NetworkStatus.failed;
    if (endTime == null) return NetworkStatus.pending;
    return NetworkStatus.completed;
  }

  Duration? get duration => endTime?.difference(startTime);

  /// Marks the request as failed.
  void fail(Object error) {
    this.error = error;
    endTime ??= DateTime.now();
  }

  /// A cURL command that repeats this request.
  String toCurl() {
    String quote(String s) => "'${s.replaceAll("'", r"'\''")}'";
    final buffer = StringBuffer('curl -X $method ${quote(uri.toString())}');
    requestHeaders.forEach((name, value) {
      if (name.toLowerCase() == 'content-length') return;
      buffer.write(' \\\n  -H ${quote('$name: $value')}');
    });
    final body = requestBody;
    if (body != null && body.isNotEmpty) {
      buffer.write(' \\\n  --data-raw ${quote(body)}');
    }
    return buffer.toString();
  }

  @override
  String toString() {
    final b = StringBuffer('$method $uri\n');
    switch (status) {
      case NetworkStatus.pending:
        b.writeln('Status: pending');
      case NetworkStatus.failed:
        b.writeln('Status: failed ($error)');
      case NetworkStatus.completed:
        b.writeln(
          'Status: $statusCode ${reasonPhrase ?? ''} (${duration!.inMilliseconds} ms)',
        );
    }
    void section(String title, Map<String, String> headers, String? body) {
      b.writeln('\n$title headers:');
      headers.forEach((k, v) => b.writeln('  $k: $v'));
      if (body != null && body.isNotEmpty) b.writeln('$title body:\n$body');
    }

    section('Request', requestHeaders, requestBody);
    section('Response', responseHeaders, responseBody);
    return b.toString();
  }
}

/// Pretty-prints JSON. Other text is returned unchanged.
String prettyBody(String body) {
  final trimmed = body.trimLeft();
  if (!trimmed.startsWith('{') && !trimmed.startsWith('[')) return body;
  try {
    return const JsonEncoder.withIndent('  ').convert(jsonDecode(body));
  } on FormatException {
    return body;
  }
}
