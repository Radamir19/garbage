import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:http/http.dart' as http;

import 'session_api.dart';

export 'session_api.dart' show ApiReply;

class Api {
  static const _configuredOrigin = String.fromEnvironment('API_BASE_URL');
  static const usesEmbeddedApi = kDebugMode && _configuredOrigin == '';
  final _embedded = usesEmbeddedApi ? SessionApi() : null;
  final _client = http.Client();

  Future<ApiReply> send(
    String method,
    String path, {
    String? access,
    Map<String, String>? body,
  }) async {
    if (_embedded case final local?) {
      return local.handle(method, path, access: access, body: body ?? const {});
    }
    final origin = _configuredOrigin.isEmpty
        ? Uri.base.origin
        : _configuredOrigin;
    final request = http.Request(method, Uri.parse(origin).resolve(path));
    request.headers['Accept'] = 'application/json';
    if (access != null) request.headers['Authorization'] = 'Bearer $access';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.bodyBytes = utf8.encode(jsonEncode(body));
    }
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 8));
    final data = response.bodyBytes.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return ApiReply(response.statusCode, data);
  }

  void close() => _client.close();
}
