import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiReply {
  const ApiReply(this.status, this.data);
  final int status;
  final Map<String, dynamic> data;
}

class Api {
  static const _configuredOrigin = String.fromEnvironment('API_BASE_URL');
  final _client = http.Client();

  Future<ApiReply> send(
    String method,
    String path, {
    String? access,
    Map<String, String>? body,
  }) async {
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
