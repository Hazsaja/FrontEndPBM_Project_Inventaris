/// Role akun yang dipakai sistem (Mahasiswa, Aslab, Admin / Kepala Lab).
///
/// Nama enum tetap `aslab` agar kode UI tidak berubah, tetapi nilai yang
/// dikirim ke API adalah `laboran` (lihat [apiValue]).
enum UserRole {
  mahasiswa('Mahasiswa', 'mahasiswa'),
  aslab('Laboran (Asisten Lab)', 'laboran'),
  admin('Admin / Kepala Lab', 'admin');

  const UserRole(this.label, this.apiValue);

  final String label;

  /// Nilai role di database/API.
  final String apiValue;

  /// Admin dan laboran memakai panel admin yang sama.
  bool get isStaff => this == UserRole.admin || this == UserRole.aslab;

  /// Hanya Admin / Kepala Lab yang boleh mengelola data user.
  bool get canManageUsers => this == UserRole.admin;

  /// Hanya Admin / Kepala Lab.
  bool get isAdmin => this == UserRole.admin;

  /// Konversi nilai dari API (`laboran`) ke enum (`aslab`).
  static UserRole fromApi(String? value) {
    final key = (value ?? '').trim().toLowerCase();
    for (final role in UserRole.values) {
      if (role.apiValue == key || role.name == key) return role;
    }
    return UserRole.mahasiswa;
  }
}

class UserAccount {
  const UserAccount({
    required this.id,
    required this.nama,
    required this.npmNidn,
    required this.email,
    required this.role,
    required this.kelas,
    required this.angkatan,
    required this.noHp,
  });

  factory UserAccount.fromJson(Map<String, dynamic> json) {
    return UserAccount(
      id: (json['id'] ?? '').toString(),
      nama: (json['nama'] ?? '').toString(),
      npmNidn: (json['npm'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: UserRole.fromApi(json['role'] as String?),
      kelas: (json['kelas'] ?? '').toString(),
      angkatan: (json['angkatan'] ?? '').toString(),
      noHp: (json['no_hp'] ?? '').toString(),
    );
  }

  final String id;
  final String nama;
  final String npmNidn;
  final String email;
  final UserRole role;
  final String kelas;
  final String angkatan;
  final String noHp;

  UserAccount copyWith({
    String? nama,
    String? npmNidn,
    String? email,
    UserRole? role,
    String? kelas,
    String? angkatan,
    String? noHp,
  }) {
    return UserAccount(
      id: id,
      nama: nama ?? this.nama,
      npmNidn: npmNidn ?? this.npmNidn,
      email: email ?? this.email,
      role: role ?? this.role,
      kelas: kelas ?? this.kelas,
      angkatan: angkatan ?? this.angkatan,
      noHp: noHp ?? this.noHp,
    );
  }

  /// Inisial untuk avatar, contoh: "Anisa Diyah" -> "AD".
  String get initials {
    final words = nama
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.isEmpty) return '?';
    final first = words.first[0];
    final second = words.length > 1 ? words[1][0] : '';
    return (first + second).toUpperCase();
  }
}
