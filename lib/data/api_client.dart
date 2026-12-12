import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:inventaris_v_pbm/data/app_exception.dart';

/// Klien HTTP tipis untuk API PHP di folder `api/`.
///
/// Base URL bisa diubah saat menjalankan aplikasi, contoh:
/// `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api`
class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  static const String _baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000/api',
  );

  /// Base URL API, dipakai juga untuk menyusun URL gambar hasil upload.
  String get baseUrl => _baseUrl;

  String? _token;

  String? get token => _token;

  void setToken(String? token) {
    _token = token;
  }

  Future<dynamic> get(String path, {Map<String, String>? query}) {
    return _send('GET', path, query: query);
  }

  Future<dynamic> post(
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    String? token,
  }) {
    return _send('POST', path, query: query, body: body, token: token);
  }

  Future<dynamic> put(
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) {
    return _send('PUT', path, query: query, body: body);
  }

  Future<dynamic> patch(
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) {
    return _send('PATCH', path, query: query, body: body);
  }

  Future<dynamic> delete(String path, {Map<String, String>? query}) {
    return _send('DELETE', path, query: query);
  }

  Uri _uri(String path, {Map<String, String>? query}) {
    final normalized = path.startsWith('/') ? path.substring(1) : path;
    final base = _baseUrl.endsWith('/') ? _baseUrl : '$_baseUrl/';
    final uri = Uri.parse('$base$normalized');
    final cleanQuery = <String, String>{
      for (final entry in (query ?? const <String, String>{}).entries)
        if (entry.value.isNotEmpty) entry.key: entry.value,
    };
    return cleanQuery.isEmpty ? uri : uri.replace(queryParameters: cleanQuery);
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
    String? token,
  }) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) {
      headers['Content-Type'] = 'application/json';
    }
    final activeToken = token ?? _token;
    if (activeToken != null && activeToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $activeToken';
    }

    http.Response response;
    try {
      final request = http.Request(method, _uri(path, query: query))
        ..headers.addAll(headers);
      if (body != null) {
        request.body = jsonEncode(body);
      }
      final streamed = await request.send().timeout(const Duration(seconds: 20));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw const AppException('Server tidak merespons. Silakan coba lagi.');
    } on http.ClientException {
      throw const AppException(
        'Tidak dapat terhubung ke server API. Pastikan backend berjalan.',
      );
    } catch (e) {
      throw AppException(
        'Tidak dapat terhubung ke server API. Pastikan backend berjalan. ($e)',
      );
    }

    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw AppException(
        'Respons server tidak valid (HTTP ${response.statusCode}).',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const AppException('Respons server tidak valid.');
    }

    final success = decoded['success'] == true;
    if (response.statusCode >= 200 && response.statusCode < 300 && success) {
      return decoded['data'];
    }

    final message = decoded['error'] ?? decoded['message'];
    throw AppException(
      message?.toString().trim().isNotEmpty == true
          ? message.toString()
          : 'Terjadi kesalahan pada server (HTTP ${response.statusCode}).',
    );
  }
}
