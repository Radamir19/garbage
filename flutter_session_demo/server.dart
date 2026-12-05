import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'lib/session_api.dart';

final _webRoot = Directory.fromUri(Platform.script.resolve('build/web/'));
const _bodyLimit = 16 * 1024;
const _mime = {
  'html': 'text/html; charset=utf-8',
  'js': 'text/javascript; charset=utf-8',
  'mjs': 'text/javascript; charset=utf-8',
  'css': 'text/css; charset=utf-8',
  'json': 'application/json; charset=utf-8',
  'map': 'application/json; charset=utf-8',
  'wasm': 'application/wasm',
  'ttf': 'font/ttf',
  'otf': 'font/otf',
  'png': 'image/png',
  'svg': 'image/svg+xml',
  'ico': 'image/x-icon',
};

void _reply(HttpResponse response, ApiReply reply) {
  response.statusCode = reply.status;
  response.headers.set(HttpHeaders.cacheControlHeader, 'no-store');
  if (reply.status == HttpStatus.noContent) return;
  response.headers.contentType = ContentType.json;
  response.add(utf8.encode(jsonEncode(reply.data)));
}

void _allowLocalOrigin(HttpRequest request) {
  final origin = request.headers['origin']?.first;
  if (origin == null) return;
  final uri = Uri.tryParse(origin);
  if (uri == null ||
      uri.scheme != 'http' ||
      !{'localhost', '127.0.0.1', '::1'}.contains(uri.host)) {
    return;
  }
  request.response.headers
    ..set('Access-Control-Allow-Origin', origin)
    ..set('Vary', 'Origin')
    ..set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
    ..set('Access-Control-Allow-Headers', 'Authorization, Content-Type');
}

Future<void> _serveApi(HttpRequest request, SessionApi api) async {
  final response = request.response;
  var body = <String, dynamic>{};
  if (request.method == 'POST') {
    final bytes = <int>[];
    if (request.contentLength > _bodyLimit) {
      _reply(response, ApiReply.error(413, 'body_too_large'));
      return;
    }
    await for (final chunk in request) {
      if (bytes.length + chunk.length > _bodyLimit) {
        _reply(response, ApiReply.error(413, 'body_too_large'));
        return;
      }
      bytes.addAll(chunk);
    }
    if (bytes.isNotEmpty) {
      try {
        final decoded = jsonDecode(utf8.decode(bytes));
        if (decoded is! Map<String, dynamic>) throw const FormatException();
        body = decoded;
      } on FormatException {
        _reply(response, ApiReply.error(400, 'invalid_json'));
        return;
      }
    }
  }
  final header = request.headers[HttpHeaders.authorizationHeader]?.first ?? '';
  final access = header.toLowerCase().startsWith('bearer ')
      ? header.substring(7)
      : null;
  final reply = api.handle(
    request.method,
    request.uri.path,
    access: access,
    body: body,
  );
  if (reply.status == 401 && request.uri.path == '/api/me') {
    response.headers.set(
      HttpHeaders.wwwAuthenticateHeader,
      'Bearer realm="session-demo", error="invalid_token"',
    );
  }
  _reply(response, reply);
}

Future<void> _serveFile(HttpRequest request) async {
  final response = request.response;
  final index = request.uri.path == '/';
  final parts = index ? ['index.html'] : request.uri.pathSegments;
  if (parts.isEmpty ||
      parts.any(
        (p) =>
            p.isEmpty ||
            p == '.' ||
            p == '..' ||
            p.contains('/') ||
            p.contains('\\') ||
            p.contains(':') ||
            p.contains('\u0000'),
      )) {
    _reply(response, ApiReply.error(404, 'not_found'));
    return;
  }
  final file = File.fromUri(_webRoot.uri.resolveUri(Uri(pathSegments: parts)));
  if (!await file.exists()) {
    _reply(
      response,
      index
          ? ApiReply.error(
              503,
              'Нет build/web. Выполните flutter build web --release --no-web-resources-cdn.',
            )
          : ApiReply.error(404, 'not_found'),
    );
    return;
  }
  final root = await _webRoot.resolveSymbolicLinks();
  final resolved = await file.resolveSymbolicLinks();
  if (!resolved.startsWith(root + Platform.pathSeparator)) {
    _reply(response, ApiReply.error(404, 'not_found'));
    return;
  }
  final asset = File(resolved);
  final extension = parts.last.split('.').last.toLowerCase();
  response.headers.set(
    HttpHeaders.contentTypeHeader,
    _mime[extension] ?? 'application/octet-stream',
  );
  response.contentLength = await asset.length();
  if (request.method == 'GET') await response.addStream(asset.openRead());
}

Future<void> _handle(HttpRequest request, SessionApi api) async {
  try {
    _allowLocalOrigin(request);
    final path = request.uri.path;
    if (request.method == 'OPTIONS') {
      _reply(request.response, const ApiReply(204));
    } else if (path.startsWith('/api/') ||
        path.startsWith('/demo/') ||
        request.method == 'POST') {
      await _serveApi(request, api);
    } else if (request.method == 'GET' || request.method == 'HEAD') {
      await _serveFile(request);
    } else {
      _reply(request.response, ApiReply.error(405, 'method_not_allowed'));
    }
  } on FormatException {
    _reply(request.response, ApiReply.error(400, 'invalid_request'));
  } on FileSystemException {
    _reply(request.response, ApiReply.error(404, 'not_found'));
  } finally {
    await request.response.close();
  }
}

const _usage = 'Запуск: dart server.dart [--port 8765]';

Future<void> main(List<String> args) async {
  final int? port;
  switch (args) {
    case []:
      port = 8765;
    case ['--port', final value]:
      port = int.tryParse(value);
    case [final value] when value.startsWith('--port='):
      port = int.tryParse(value.substring('--port='.length));
    case ['--help'] || ['-h']:
      stdout.writeln(_usage);
      return;
    default:
      port = null;
  }
  if (port == null || port < 0 || port > 65535) {
    stderr.writeln(_usage);
    exitCode = 64;
    return;
  }
  late final HttpServer server;
  try {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  } on SocketException catch (error) {
    stderr.writeln(
      'Не удалось открыть порт $port. ${error.message}. Укажите другой через --port.',
    );
    exitCode = 1;
    return;
  }
  final api = SessionApi();
  stdout.writeln(
    'Откройте http://127.0.0.1:${server.port}  |  Для остановки нажмите Ctrl+C',
  );
  final interrupt = ProcessSignal.sigint.watch().listen((_) {
    unawaited(server.close(force: true));
  });
  try {
    await for (final request in server) {
      unawaited(
        _handle(request, api).catchError((Object error) {
          stderr.writeln('Ошибка HTTP-запроса: $error');
        }),
      );
    }
  } finally {
    await interrupt.cancel();
  }
}
