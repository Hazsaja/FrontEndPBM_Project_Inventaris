import 'package:inventaris_v_pbm/data/api_client.dart';
import 'package:inventaris_v_pbm/data/app_exception.dart';
import 'package:inventaris_v_pbm/models/user_account.dart';

export 'package:inventaris_v_pbm/data/app_exception.dart';

/// Sumber data user dari API (simlab.db).
///
/// Nama method dibuat mirip dengan versi in-memory sebelumnya, tetapi
/// semuanya sekarang asynchronous karena memanggil HTTP.
class UserRepository {
  UserRepository._();

  static final UserRepository instance = UserRepository._();

  Future<List<UserAccount>> fetchAll({
    UserRole? role,
    String query = '',
  }) async {
    final data = await ApiClient.instance.get(
      'users.php',
      query: {
        if (role != null) 'role': role.apiValue,
        if (query.trim().isNotEmpty) 'q': query.trim(),
      },
    );

    final list = _asMap(data)['users'];
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((row) => UserAccount.fromJson(_asMap(row)))
        .toList();
  }

  Future<UserAccount> create({
    required String nama,
    required String npmNidn,
    required String email,
    required String password,
    required UserRole role,
    String kelas = '',
    String angkatan = '',
    String noHp = '',
  }) async {
    final data = await ApiClient.instance.post(
      'users.php',
      body: {
        'nama': nama.trim(),
        'npm': npmNidn.trim(),
        'email': email.trim(),
        'password': password,
        'role': role.apiValue,
        'kelas': kelas.trim(),
        'angkatan': angkatan.trim(),
        'no_hp': noHp.trim(),
      },
    );
    return UserAccount.fromJson(_asMap(data));
  }

  Future<UserAccount> save(UserAccount account) async {
    final data = await ApiClient.instance.put(
      'users.php',
      query: {'id': account.id},
      body: {
        'nama': account.nama.trim(),
        'npm': account.npmNidn.trim(),
        'email': account.email.trim(),
        'role': account.role.apiValue,
        'kelas': account.kelas.trim(),
        'angkatan': account.angkatan.trim(),
        'no_hp': account.noHp.trim(),
      },
    );
    return UserAccount.fromJson(_asMap(data));
  }

  Future<void> resetPassword(String id, String password) async {
    await ApiClient.instance.patch(
      'users.php',
      query: {'action': 'reset-password', 'id': id},
      body: {'password': password},
    );
  }

  Future<void> delete(String id) async {
    await ApiClient.instance.delete('users.php', query: {'id': id});
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, item) => MapEntry(key.toString(), item));
    }
    throw const AppException('Respons server tidak valid.');
  }
}
