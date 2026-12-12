import 'package:inventaris_v_pbm/data/api_client.dart';
import 'package:inventaris_v_pbm/data/app_exception.dart';
import 'package:inventaris_v_pbm/models/user_account.dart';

/// Halaman awal setelah login sesuai role akun.
String homeRouteFor(UserRole role) {
  return role.isAdmin ? 'main.dart' : 'dashboard_user.dart';
}

/// Mengelola sesi login (token disimpan di memori aplikasi).
class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  UserAccount? _currentUser;
  String? _token;

  /// Data user yang sedang login.
  UserAccount? get currentUser => _currentUser;

  bool get isLoggedIn => _currentUser != null;

  Future<UserAccount> login(String email, String password) async {
    final data = await ApiClient.instance.post(
      'auth.php',
      query: {'action': 'login'},
      body: {
        'email': email.trim(),
        'password': password,
      },
    );

    final map = _asMap(data);
    final user = UserAccount.fromJson(_asMap(map['user']));
    _token = (map['token'] ?? '').toString();
    ApiClient.instance.setToken(_token);
    _currentUser = user;
    return user;
  }

  Future<void> logout() async {
    final token = _token;
    // Sesi lokal langsung dibersihkan agar UI tidak menunggu server.
    _clearSession();

    if (token != null && token.isNotEmpty) {
      try {
        await ApiClient.instance.post(
          'auth.php',
          query: {'action': 'logout'},
          token: token,
        );
      } catch (_) {
        // Token server akan kedaluwarsa sendiri bila permintaan gagal.
      }
    }
  }

  /// Ambil ulang data user dari server (mis. setelah profil berubah).
  Future<UserAccount> refreshCurrentUser() async {
    final data = await ApiClient.instance.get(
      'auth.php',
      query: {'action': 'me'},
    );
    _currentUser = UserAccount.fromJson(_asMap(_asMap(data)['user']));
    return _currentUser!;
  }

  Future<UserAccount> updateProfile({
    required String nama,
    required String email,
    required String noHp,
    required String kelas,
    required String angkatan,
  }) async {
    final data = await ApiClient.instance.post(
      'auth.php',
      query: {'action': 'update-profile'},
      body: {
        'nama': nama.trim(),
        'email': email.trim(),
        'no_hp': noHp.trim(),
        'kelas': kelas.trim(),
        'angkatan': angkatan.trim(),
      },
    );
    _currentUser = UserAccount.fromJson(_asMap(_asMap(data)['user']));
    return _currentUser!;
  }

  Future<void> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    await ApiClient.instance.post(
      'auth.php',
      query: {'action': 'change-password'},
      body: {
        'old_password': oldPassword,
        'new_password': newPassword,
      },
    );
  }

  void _clearSession() {
    _token = null;
    _currentUser = null;
    ApiClient.instance.setToken(null);
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, item) => MapEntry(key.toString(), item));
    }
    throw const AppException('Respons server tidak valid.');
  }
}
