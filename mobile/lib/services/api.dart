import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';

/// An error with a message that can be shown to the user.
class ApiException implements Exception {
  ApiException(this.message, [this.status]);

  final String message;
  final int? status;

  @override
  String toString() => message;
}

/// Small wrapper around the FastAPI backend (all paths start with /api).
class Api {
  /// Sign-in token, sent as `Authorization: Bearer <token>`.
  static String? token;

  static Uri url(String path) => Uri.parse('$apiUrl/api$path');

  /// Full address of a path the API gives back, e.g. "/api/visits/3/photo".
  static String link(String apiPath) => '$apiUrl$apiPath';

  /// Headers for loading a protected picture with Image.network.
  static Map<String, String> get authHeaders => {if (token != null) 'Authorization': 'Bearer $token'};

  static Future<dynamic> get(String path) => _send('GET', path);
  static Future<dynamic> post(String path, [Map<String, dynamic>? body]) => _send('POST', path, body);
  static Future<dynamic> put(String path, Map<String, dynamic> body) => _send('PUT', path, body);
  static Future<dynamic> patch(String path, Map<String, dynamic> body) => _send('PATCH', path, body);
  static Future<dynamic> delete(String path) => _send('DELETE', path);

  /// Downloads a file (e.g. a PDF report) and returns its bytes.
  static Future<List<int>> download(String path) async {
    final http.Response response;
    try {
      response = await http.get(url(path), headers: authHeaders).timeout(const Duration(seconds: 70));
    } catch (_) {
      throw ApiException("Can't reach the server. If it was asleep, try again in a minute.");
    }
    if (response.statusCode >= 400) {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      throw ApiException(data is Map && data['detail'] is String ? data['detail'] : 'Download failed.', response.statusCode);
    }
    return response.bodyBytes;
  }

  static Future<dynamic> _send(String method, String path, [Map<String, dynamic>? body]) async {
    final request = http.Request(method, url(path));
    request.headers['Content-Type'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) request.body = jsonEncode(body);

    final http.Response response;
    try {
      // A free cloud server sleeps when unused and takes about a minute to wake up, so wait long enough.
      final streamed = await request.send().timeout(const Duration(seconds: 70));
      response = await http.Response.fromStream(streamed);
    } catch (_) {
      throw ApiException("Can't reach the server. If it was asleep, try again in a minute.");
    }

    final text = utf8.decode(response.bodyBytes);
    final data = text.isEmpty ? null : jsonDecode(text);

    if (response.statusCode >= 400) {
      // FastAPI sends {"detail": "message"} (or a list for form validation errors).
      final detail = data is Map ? data['detail'] : null;
      throw ApiException(
        detail is String ? detail : 'Please check the form and try again.',
        response.statusCode,
      );
    }
    return data;
  }
}
