import 'dart:convert';
import 'dart:math';

class ApiReply {
  const ApiReply(this.status, [this.data = const {}]);
  ApiReply.error(this.status, String code) : data = {'error': code};

  final int status;
  final Map<String, dynamic> data;
}

class _Session {
  _Session(this.access, this.refresh, this.accessUntil, this.refreshUntil);

  final String access;
  final String refresh;
  Duration accessUntil;
  final Duration refreshUntil;
  bool refreshRevoked = false;
}

/// Правила учебного API общие для HTTP-сервера и встроенного демо Flutter.
class SessionApi {
  SessionApi({Duration Function()? elapsed}) {
    final stopwatch = Stopwatch()..start();
    _elapsed = elapsed ?? () => stopwatch.elapsed;
  }

  static const _accessLifetime = Duration(minutes: 5);
  static const _refreshLifetime = Duration(minutes: 30);
  late final Duration Function() _elapsed;
  final _random = Random.secure();
  final _byAccess = <String, _Session>{};
  final _byRefresh = <String, _Session>{};

  String _token(int bytes) {
    final values = List<int>.generate(bytes, (_) => _random.nextInt(256));
    return base64Url.encode(values).replaceAll('=', '');
  }

  ApiReply _issue(Duration now, Duration refreshUntil) {
    final session = _Session(
      _token(24),
      _token(32),
      now + _accessLifetime,
      refreshUntil,
    );
    _byAccess[session.access] = session;
    _byRefresh[session.refresh] = session;
    return ApiReply(200, {
      'access_token': session.access,
      'refresh_token': session.refresh,
    });
  }

  void _remove(_Session session) {
    _byAccess.remove(session.access);
    _byRefresh.remove(session.refresh);
  }

  ApiReply _login(Map<String, dynamic> body, Duration now) {
    if (body['email'] != 'student@example.test' ||
        body['password'] != 'flutter11') {
      return ApiReply.error(401, 'invalid_credentials');
    }
    final expired = _byRefresh.values
        .where((s) => now >= s.refreshUntil && now >= s.accessUntil)
        .toList();
    for (final session in expired) {
      _remove(session);
    }
    return _issue(now, now + _refreshLifetime);
  }

  ApiReply _refresh(Object? token, Duration now) {
    final session = _byRefresh[token];
    if (session == null) return ApiReply.error(401, 'invalid_refresh');
    // Обмен выполняется синхронно. Прежняя пара используется только один раз.
    _remove(session);
    if (session.refreshRevoked || now >= session.refreshUntil) {
      return ApiReply.error(401, 'invalid_refresh');
    }
    return _issue(now, session.refreshUntil);
  }

  ApiReply handle(
    String method,
    String path, {
    String? access,
    Map<String, dynamic> body = const {},
  }) {
    final now = _elapsed();
    switch ((method, path)) {
      case ('POST', '/api/login'):
        return _login(body, now);
      case ('GET', '/api/me'):
        final session = _byAccess[access];
        if (session == null) return ApiReply.error(401, 'invalid_access');
        if (now >= session.accessUntil)
          return ApiReply.error(401, 'access_expired');
        return const ApiReply(200, {
          'name': 'Мария Орлова',
          'group': 'ФЛ-21',
          'course': 'Сетевые приложения',
        });
      case ('POST', '/api/refresh'):
        return _refresh(body['refresh_token'], now);
      case ('POST', '/api/logout'):
        final session = _byRefresh[body['refresh_token']];
        if (session != null) _remove(session);
        return const ApiReply(204);
      case ('POST', '/demo/expire') || ('POST', '/demo/revoke'):
        final session = _byAccess[access];
        if (session == null) return ApiReply.error(401, 'invalid_access');
        if (path == '/demo/expire') {
          session.accessUntil = now;
        } else {
          session.refreshRevoked = true;
        }
        return const ApiReply(204);
      default:
        return ApiReply.error(404, 'not_found');
    }
  }
}
