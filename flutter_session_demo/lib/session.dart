import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api.dart';

enum NoticeKind { info, success, failure }

class RequestEntry {
  const RequestEntry(this.method, this.path, this.status, this.label);
  final String method;
  final String path;
  final int? status;
  final String label;
}

class Tokens {
  Tokens.fromJson(Map<String, dynamic> json)
    : access = json['access_token'] as String,
      refresh = json['refresh_token'] as String;
  final String access;
  final String refresh;
}

class Student {
  Student.fromJson(Map<String, dynamic> json)
    : name = json['name'] as String,
      group = json['group'] as String,
      course = json['course'] as String;
  final String name;
  final String group;
  final String course;
}

class SessionController extends ChangeNotifier {
  final _api = Api();
  Tokens? _tokens;
  bool get signedIn => _tokens != null;
  bool busy = false;
  Student? profile;
  String? notice;
  NoticeKind kind = NoticeKind.info;
  final entries = <RequestEntry>[];

  void _say(String value, NoticeKind style) {
    notice = value;
    kind = style;
  }

  void _clearSession() {
    _tokens = null;
    profile = null;
  }

  void _expired() {
    _clearSession();
    _say('Сессия истекла. Войдите снова.', NoticeKind.failure);
  }

  void _record(String method, String path, int? status, String label) {
    entries.add(RequestEntry(method, path, status, label));
    if (entries.length > 6) entries.removeAt(0);
    notifyListeners();
  }

  Future<void> _act(Future<void> Function() operation) async {
    if (busy) return;
    busy = true;
    notice = null;
    notifyListeners();
    try {
      await operation();
    } on TimeoutException {
      _say('API не ответил вовремя. Повторите действие.', NoticeKind.failure);
    } on http.ClientException {
      _say(
        'Нет связи с API. Проверьте, запущен ли сервер.',
        NoticeKind.failure,
      );
    } on FormatException {
      _say('Получен неожиданный ответ API.', NoticeKind.failure);
    } finally {
      busy = false;
      notifyListeners();
    }
  }

  Future<ApiReply> _request(
    String method,
    String path,
    String success, {
    String? access,
    Map<String, String>? body,
  }) async {
    late ApiReply reply;
    try {
      reply = await _api.send(method, path, access: access, body: body);
    } on Exception {
      _record(method, path, null, 'Ответ не получен или не прочитан');
      rethrow;
    }
    final error = switch (reply.data['error']) {
      'access_expired' => 'Срок access-токена истёк',
      'invalid_access' => 'Access-токен отклонён',
      'invalid_refresh' => 'Refresh-токен отклонён',
      'invalid_credentials' => 'Неверная почта или пароль',
      _ => 'Ошибка запроса',
    };
    _record(method, path, reply.status, reply.status < 300 ? success : error);
    return reply;
  }

  void _serverError(int status) => _say(
    'API вернул ошибку HTTP $status. Повторите действие.',
    NoticeKind.failure,
  );

  Future<void> login(String email, String password) => _act(() async {
    final reply = await _request(
      'POST',
      '/api/login',
      'Пара токенов выдана',
      body: {'email': email.trim(), 'password': password},
    );
    if (reply.status == 200) {
      _tokens = Tokens.fromJson(reply.data);
      profile = null;
    } else if (reply.status == 401) {
      _say('Неверная почта или пароль.', NoticeKind.failure);
    } else {
      _serverError(reply.status);
    }
  });

  Future<ApiReply> _getProfile() =>
      _request('GET', '/api/me', 'Профиль получен', access: _tokens!.access);

  Future<void> loadProfile() => _act(() async {
    var reply = await _getProfile();
    var renewed = false;
    if (reply.status == 401) {
      final refresh = await _request(
        'POST',
        '/api/refresh',
        'Выдана новая пара',
        body: {'refresh_token': _tokens!.refresh},
      );
      if (refresh.status == 401) {
        _expired();
        return;
      }
      if (refresh.status != 200) {
        _serverError(refresh.status);
        return;
      }
      _tokens = Tokens.fromJson(refresh.data);
      renewed = true;
      reply =
          await _getProfile(); // У исходного GET ровно один возможный повтор.
    }
    if (reply.status == 200) {
      profile = Student.fromJson(reply.data);
      if (renewed)
        _say('Сессия обновлена. Профиль получен.', NoticeKind.success);
    } else if (reply.status == 401) {
      _expired();
    } else {
      _serverError(reply.status);
    }
  });

  Future<void> changeCondition({required bool expireAccess}) => _act(() async {
    final path = expireAccess ? '/demo/expire' : '/demo/revoke';
    final label = expireAccess
        ? 'Срок access-токена изменён'
        : 'Refresh-токен отозван';
    final reply = await _request('POST', path, label, access: _tokens!.access);
    if (reply.status == 204) {
      _say(
        expireAccess
            ? 'Срок access-токена истёк. Запросите профиль.'
            : 'Refresh-токен отозван. Следующее обновление будет отклонено.',
        NoticeKind.info,
      );
    } else if (reply.status == 401) {
      _expired();
    } else {
      _serverError(reply.status);
    }
  });

  Future<void> logout() => _act(() async {
    final reply = await _request(
      'POST',
      '/api/logout',
      'Сессия закрыта',
      body: {'refresh_token': _tokens!.refresh},
    );
    if (reply.status == 204) {
      _clearSession();
      _say('Вы вышли из аккаунта.', NoticeKind.success);
    } else {
      _serverError(reply.status);
    }
  });

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }
}
