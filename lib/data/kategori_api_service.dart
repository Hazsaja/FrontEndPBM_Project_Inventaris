import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/api_client.dart';
import '../model/kategori_model.dart';

class KategoriApiException implements Exception {
  const KategoriApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// HTTP client untuk endpoint kategori di `api/kategori.php`.
///
/// Base URL dan token mengikuti [ApiClient] (`--dart-define=API_BASE_URL=...`),
/// sehingga data kategori selalu berasal dari `simlab.db` yang sama dengan
/// data barang. Parameter [client], [baseUrl], dan [token] hanya dipakai
/// pengujian.
class KategoriApiService {
  KategoriApiService({
    http.Client? client,
    String? baseUrl,
    String? Function()? token,
  })  : _client = client ?? http.Client(),
        _baseUrl = baseUrl,
        _token = token;

  static final KategoriApiService instance = KategoriApiService();

  final http.Client _client;
  final String? _baseUrl;
  final String? Function()? _token;

  Uri _uri({int? id}) {
    final root = (_baseUrl ?? ApiClient.instance.baseUrl)
        .replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.parse('$root/kategori.php');
    return id == null ? uri : uri.replace(queryParameters: {'id': '$id'});
  }

  Future<List<Kategori>> getAll() async {
    final response = await _send(_uri());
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
    final response = await _send(_uri(id: id));
    return _categoryFromData(_decodeData(response));
  }

  Future<Kategori> create({
    required String nama,
    required String deskripsi,
  }) async {
    final response = await _send(
      _uri(),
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
      _uri(id: id),
      method: 'PUT',
      body: {'nama_kategori': nama, 'deskripsi': deskripsi},
    );
    return _categoryFromData(_decodeData(response));
  }

  Future<void> delete(int id) async {
    final response = await _send(_uri(id: id), method: 'DELETE');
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
      final activeToken = _token?.call() ?? ApiClient.instance.token;
      if (activeToken != null && activeToken.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $activeToken';
      }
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
      var message = 'Permintaan kategori gagal (${response.statusCode}).';
      String? fieldMessage;
      if (error is Map) {
        message = error['message'] as String? ?? message;
        final fields = error['fields'];
        if (fields is Map && fields.isNotEmpty) {
          fieldMessage = fields.values.first.toString();
        }
      } else if (error is String && error.trim().isNotEmpty) {
        message = error.trim();
      }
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
