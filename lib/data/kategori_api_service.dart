import 'dart:convert';

import 'package:http/http.dart' as http;

import '../model/kategori_model.dart';

class KategoriApiException implements Exception {
  const KategoriApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// HTTP client for the PHP category API.
///
/// Override with:
/// --dart-define=CATEGORY_API_BASE_URL=http://10.0.2.2/FrontEndPBM_Project_Inventaris/backend/category-api/public
class KategoriApiService {
  KategoriApiService({http.Client? client}) : _client = client ?? http.Client();

  static final KategoriApiService instance = KategoriApiService();
  static const String _configuredBaseUrl = String.fromEnvironment(
    'CATEGORY_API_BASE_URL',
    defaultValue:
        'http://localhost/FrontEndPBM_Project_Inventaris/backend/category-api/public',
  );

  final http.Client _client;
  Uri get _categoriesUri => Uri.parse(
      '${_configuredBaseUrl.replaceFirst(RegExp(r"/+$"), "")}/api/categories');

  Future<List<Kategori>> getAll() async {
    final response = await _send(_categoriesUri);
    final data = _decodeData(response);
    if (data is! List) {
      throw const KategoriApiException(
          'Format data kategori dari server tidak valid.');
    }
    return data
        .map(
            (item) => Kategori.fromJson(Map<String, dynamic>.from(item as Map)))
        .toList();
  }

  Future<Kategori> getById(int id) async {
    final response =
        await _send(_categoriesUri.replace(path: '${_categoriesUri.path}/$id'));
    return _categoryFromData(_decodeData(response));
  }

  Future<Kategori> create({
    required String nama,
    required String deskripsi,
  }) async {
    final response = await _send(
      _categoriesUri,
      method: 'POST',
      body: {'nama_kategori': nama, 'deskripsi': deskripsi},
    );
    return _categoryFromData(_decodeData(response));
  }

  Future<Kategori> update(
    int id, {
    required String nama,
    required String deskripsi,
  }) async {
    final response = await _send(
      _categoriesUri.replace(path: '${_categoriesUri.path}/$id'),
      method: 'PUT',
      body: {'nama_kategori': nama, 'deskripsi': deskripsi},
    );
    return _categoryFromData(_decodeData(response));
  }

  Future<void> delete(int id) async {
    final response = await _send(
      _categoriesUri.replace(path: '${_categoriesUri.path}/$id'),
      method: 'DELETE',
    );
    _decodeData(response);
  }

  Future<http.Response> _send(
    Uri uri, {
    String method = 'GET',
    Map<String, dynamic>? body,
  }) async {
    try {
      final request = http.Request(method, uri)
        ..headers['Accept'] = 'application/json';
      if (body != null) {
        request.headers['Content-Type'] = 'application/json; charset=utf-8';
        request.body = jsonEncode(body);
      }
      final streamed = await _client.send(request).timeout(
            const Duration(seconds: 12),
          );
      return await http.Response.fromStream(streamed).timeout(
        const Duration(seconds: 12),
      );
    } on Exception catch (error) {
      throw KategoriApiException(
        'Tidak dapat terhubung ke server kategori. Periksa alamat API dan koneksi jaringan. ($error)',
      );
    }
  }

  dynamic _decodeData(http.Response response) {
    dynamic payload;
    try {
      payload = jsonDecode(response.body);
    } on FormatException {
      throw KategoriApiException(
        'Respons server bukan JSON yang valid.',
        statusCode: response.statusCode,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = payload is Map ? payload['error'] : null;
      final message = error is Map
          ? (error['message'] as String? ?? 'Permintaan kategori gagal.')
          : 'Permintaan kategori gagal (${response.statusCode}).';
      final fields = error is Map ? error['fields'] : null;
      final fieldMessage = fields is Map && fields.isNotEmpty
          ? fields.values.first.toString()
          : null;
      throw KategoriApiException(
        fieldMessage == null ? message : '$message $fieldMessage',
        statusCode: response.statusCode,
      );
    }
    if (payload is! Map || !payload.containsKey('data')) {
      throw KategoriApiException(
        'Format respons server tidak valid.',
        statusCode: response.statusCode,
      );
    }
    return payload['data'];
  }

  Kategori _categoryFromData(dynamic data) {
    if (data is! Map) {
      throw const KategoriApiException(
          'Format kategori dari server tidak valid.');
    }
    return Kategori.fromJson(Map<String, dynamic>.from(data));
  }
}
