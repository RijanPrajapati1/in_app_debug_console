import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../debug_console.dart';
import '../network_entry.dart';

/// Bodies bigger than this are cut off to keep memory use low.
const _maxBodyBytes = 256 * 1024;

/// Wraps every `HttpClient` the app creates so requests are recorded.
void installNetworkCapture(DebugConsole console) {
  final current = HttpOverrides.current;
  if (current is _CaptureOverrides) return; // already installed
  HttpOverrides.global = _CaptureOverrides(console, current);
}

class _CaptureOverrides extends HttpOverrides {
  _CaptureOverrides(this.console, this.previous);

  final DebugConsole console;
  final HttpOverrides? previous;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final inner = previous?.createHttpClient(context) ??
        super.createHttpClient(context);
    return _CaptureHttpClient(inner, console);
  }
}

bool _isText(String? contentType) {
  if (contentType == null) return true;
  final type = contentType.toLowerCase();
  return type.startsWith('text/') ||
      type.contains('json') ||
      type.contains('xml') ||
      type.contains('javascript') ||
      type.contains('x-www-form-urlencoded') ||
      type.contains('graphql');
}

Map<String, String> _headersToMap(HttpHeaders headers) {
  final map = <String, String>{};
  headers.forEach((name, values) => map[name] = values.join(', '));
  return map;
}

/// Collects body bytes up to [_maxBodyBytes].
class _BodyRecorder {
  final _bytes = BytesBuilder(copy: false);
  int size = 0;

  void add(List<int> chunk) {
    size += chunk.length;
    final room = _maxBodyBytes - _bytes.length;
    if (room <= 0) return;
    _bytes.add(chunk.length <= room ? chunk : chunk.sublist(0, room));
  }

  bool get truncated => size > _bytes.length;

  String? text(String? contentType) {
    if (size == 0 || !_isText(contentType)) return null;
    return utf8.decode(_bytes.toBytes(), allowMalformed: true);
  }
}

// -----------------------------------------------------------------------------
// HttpClient
// -----------------------------------------------------------------------------

class _CaptureHttpClient implements HttpClient {
  _CaptureHttpClient(this._inner, this._console);

  final HttpClient _inner;
  final DebugConsole _console;

  Future<HttpClientRequest> _track(
    String method,
    Uri url,
    Future<HttpClientRequest> Function() open,
  ) async {
    final entry = NetworkEntry(method: method, uri: url);
    _console.addNetworkEntry(entry);
    try {
      final request = await open();
      return _CaptureRequest(request, entry, _console);
    } catch (error, stack) {
      // For example no internet or DNS lookup failed.
      entry.fail(error);
      _console.updateNetworkEntry(entry);
      Error.throwWithStackTrace(error, stack);
    }
  }

  Uri _uri(String host, int port, String path) =>
      Uri(scheme: 'http', host: host, port: port).resolve(path);

  @override
  Future<HttpClientRequest> open(
          String method, String host, int port, String path) =>
      _track(method, _uri(host, port, path),
          () => _inner.open(method, host, port, path));

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) =>
      _track(method, url, () => _inner.openUrl(method, url));

  @override
  Future<HttpClientRequest> get(String host, int port, String path) =>
      open('GET', host, port, path);
  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);
  @override
  Future<HttpClientRequest> post(String host, int port, String path) =>
      open('POST', host, port, path);
  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);
  @override
  Future<HttpClientRequest> put(String host, int port, String path) =>
      open('PUT', host, port, path);
  @override
  Future<HttpClientRequest> putUrl(Uri url) => openUrl('PUT', url);
  @override
  Future<HttpClientRequest> delete(String host, int port, String path) =>
      open('DELETE', host, port, path);
  @override
  Future<HttpClientRequest> deleteUrl(Uri url) => openUrl('DELETE', url);
  @override
  Future<HttpClientRequest> patch(String host, int port, String path) =>
      open('PATCH', host, port, path);
  @override
  Future<HttpClientRequest> patchUrl(Uri url) => openUrl('PATCH', url);
  @override
  Future<HttpClientRequest> head(String host, int port, String path) =>
      open('HEAD', host, port, path);
  @override
  Future<HttpClientRequest> headUrl(Uri url) => openUrl('HEAD', url);

  @override
  bool get autoUncompress => _inner.autoUncompress;
  @override
  set autoUncompress(bool value) => _inner.autoUncompress = value;
  @override
  Duration? get connectionTimeout => _inner.connectionTimeout;
  @override
  set connectionTimeout(Duration? value) => _inner.connectionTimeout = value;
  @override
  Duration get idleTimeout => _inner.idleTimeout;
  @override
  set idleTimeout(Duration value) => _inner.idleTimeout = value;
  @override
  int? get maxConnectionsPerHost => _inner.maxConnectionsPerHost;
  @override
  set maxConnectionsPerHost(int? value) => _inner.maxConnectionsPerHost = value;
  @override
  String? get userAgent => _inner.userAgent;
  @override
  set userAgent(String? value) => _inner.userAgent = value;

  @override
  set authenticate(
          Future<bool> Function(Uri url, String scheme, String? realm)? f) =>
      _inner.authenticate = f;
  @override
  set authenticateProxy(
          Future<bool> Function(
                  String host, int port, String scheme, String? realm)?
              f) =>
      _inner.authenticateProxy = f;
  @override
  set badCertificateCallback(
          bool Function(X509Certificate cert, String host, int port)?
              callback) =>
      _inner.badCertificateCallback = callback;
  @override
  set connectionFactory(
          Future<ConnectionTask<Socket>> Function(
                  Uri url, String? proxyHost, int? proxyPort)?
              f) =>
      _inner.connectionFactory = f;
  @override
  set findProxy(String Function(Uri url)? f) => _inner.findProxy = f;
  @override
  set keyLog(Function(String line)? callback) => _inner.keyLog = callback;

  @override
  void addCredentials(
          Uri url, String realm, HttpClientCredentials credentials) =>
      _inner.addCredentials(url, realm, credentials);
  @override
  void addProxyCredentials(String host, int port, String realm,
          HttpClientCredentials credentials) =>
      _inner.addProxyCredentials(host, port, realm, credentials);
  @override
  void close({bool force = false}) => _inner.close(force: force);
}

// -----------------------------------------------------------------------------
// Request
// -----------------------------------------------------------------------------

class _CaptureRequest implements HttpClientRequest {
  _CaptureRequest(this._inner, this._entry, this._console);

  final HttpClientRequest _inner;
  final NetworkEntry _entry;
  final DebugConsole _console;
  final _body = _BodyRecorder();
  Future<HttpClientResponse>? _response;

  void _recordRequest() {
    _entry.requestHeaders = _headersToMap(_inner.headers);
    _entry.requestSize = _body.size;
    _entry.requestBody = _body.text(_inner.headers.contentType?.mimeType);
    _entry.requestBodyTruncated = _body.truncated;
    _console.updateNetworkEntry(_entry);
  }

  Future<HttpClientResponse> _wrap(Future<HttpClientResponse> response) {
    return _response ??= response.then(
      (r) {
        _entry
          ..statusCode = r.statusCode
          ..reasonPhrase = r.reasonPhrase
          ..responseHeaders = _headersToMap(r.headers);
        _console.updateNetworkEntry(_entry);
        return _CaptureResponse(r, _entry, _console);
      },
      onError: (Object error, StackTrace stack) {
        _entry.fail(error);
        _console.updateNetworkEntry(_entry);
        Error.throwWithStackTrace(error, stack);
      },
    );
  }

  @override
  Future<HttpClientResponse> close() {
    _recordRequest();
    return _wrap(_inner.close());
  }

  @override
  Future<HttpClientResponse> get done => _wrap(_inner.done);

  @override
  void add(List<int> data) {
    _body.add(data);
    _inner.add(data);
  }

  @override
  Future<void> addStream(Stream<List<int>> stream) =>
      _inner.addStream(stream.map((chunk) {
        _body.add(chunk);
        return chunk;
      }));

  @override
  void write(Object? object) {
    final text = '$object';
    _body.add(encoding.encode(text));
    _inner.write(text);
  }

  @override
  void writeAll(Iterable<Object?> objects, [String separator = '']) {
    var first = true;
    for (final object in objects) {
      if (!first) write(separator);
      write(object);
      first = false;
    }
  }

  @override
  void writeCharCode(int charCode) => write(String.fromCharCode(charCode));

  @override
  void writeln([Object? object = '']) {
    write(object);
    write('\n');
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) =>
      _inner.addError(error, stackTrace);
  @override
  Future<void> flush() => _inner.flush();
  @override
  void abort([Object? exception, StackTrace? stackTrace]) =>
      _inner.abort(exception, stackTrace);

  @override
  bool get bufferOutput => _inner.bufferOutput;
  @override
  set bufferOutput(bool value) => _inner.bufferOutput = value;
  @override
  int get contentLength => _inner.contentLength;
  @override
  set contentLength(int value) => _inner.contentLength = value;
  @override
  Encoding get encoding => _inner.encoding;
  @override
  set encoding(Encoding value) => _inner.encoding = value;
  @override
  bool get followRedirects => _inner.followRedirects;
  @override
  set followRedirects(bool value) => _inner.followRedirects = value;
  @override
  int get maxRedirects => _inner.maxRedirects;
  @override
  set maxRedirects(int value) => _inner.maxRedirects = value;
  @override
  bool get persistentConnection => _inner.persistentConnection;
  @override
  set persistentConnection(bool value) => _inner.persistentConnection = value;
  @override
  HttpConnectionInfo? get connectionInfo => _inner.connectionInfo;
  @override
  List<Cookie> get cookies => _inner.cookies;
  @override
  HttpHeaders get headers => _inner.headers;
  @override
  String get method => _inner.method;
  @override
  Uri get uri => _inner.uri;
}

// -----------------------------------------------------------------------------
// Response
// -----------------------------------------------------------------------------

class _CaptureResponse extends Stream<List<int>>
    implements HttpClientResponse {
  _CaptureResponse(this._inner, this._entry, this._console);

  final HttpClientResponse _inner;
  final NetworkEntry _entry;
  final DebugConsole _console;
  final _body = _BodyRecorder();

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    final recorded = _inner.transform(
      StreamTransformer<List<int>, List<int>>.fromHandlers(
        handleData: (chunk, sink) {
          _body.add(chunk);
          sink.add(chunk);
        },
        handleError: (error, stack, sink) {
          _entry.fail(error);
          _console.updateNetworkEntry(_entry);
          sink.addError(error, stack);
        },
        handleDone: (sink) {
          _entry
            ..endTime ??= DateTime.now()
            ..responseSize = _body.size
            ..responseBody = _body.text(_inner.headers.contentType?.mimeType)
            ..responseBodyTruncated = _body.truncated;
          _console.updateNetworkEntry(_entry);
          sink.close();
        },
      ),
    );
    return recorded.listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  X509Certificate? get certificate => _inner.certificate;
  @override
  HttpClientResponseCompressionState get compressionState =>
      _inner.compressionState;
  @override
  HttpConnectionInfo? get connectionInfo => _inner.connectionInfo;
  @override
  int get contentLength => _inner.contentLength;
  @override
  List<Cookie> get cookies => _inner.cookies;
  @override
  Future<Socket> detachSocket() => _inner.detachSocket();
  @override
  HttpHeaders get headers => _inner.headers;
  @override
  bool get isRedirect => _inner.isRedirect;
  @override
  bool get persistentConnection => _inner.persistentConnection;
  @override
  String get reasonPhrase => _inner.reasonPhrase;
  @override
  Future<HttpClientResponse> redirect(
          [String? method, Uri? url, bool? followLoops]) =>
      _inner.redirect(method, url, followLoops);
  @override
  List<RedirectInfo> get redirects => _inner.redirects;
  @override
  int get statusCode => _inner.statusCode;
}
