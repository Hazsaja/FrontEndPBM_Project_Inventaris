import 'package:flutter/material.dart';
import 'package:inventaris_v_pbm/auth/auth_service.dart';
import 'package:inventaris_v_pbm/auth/form_widgets.dart';
import 'package:inventaris_v_pbm/auth/validators.dart';
import 'package:inventaris_v_pbm/data/user_repository.dart';
import 'package:inventaris_v_pbm/models/user_account.dart';
import 'package:inventaris_v_pbm/sidennavbar/current_user_app_bar.dart';
import 'package:inventaris_v_pbm/sidennavbar/sidebar.dart';

const Color _warnaLatar = Color(0xFFF1F5F9);
const Color _warnaUtama = Color(0xFF1E3A8A);

InputDecoration _dekorasi({
  String? hintText,
  Widget? suffixIcon,
  bool readOnly = false,
}) {
  return inputDecoration(
    hintText: hintText,
    suffixIcon: suffixIcon,
    readOnly: readOnly,
  ).copyWith(
    focusColor: _warnaUtama,
    hoverColor: _warnaUtama,
  );
}

/// Halaman Profil untuk Admin / Kepala Lab (profil_admin.dart) dan user biasa
/// (profil_user.dart). Selalu menampilkan data user yang sedang login.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.currentRoute});

  final String currentRoute;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _profileFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  final _namaController = TextEditingController();
  final _npmController = TextEditingController();
  final _emailController = TextEditingController();
  final _noHpController = TextEditingController();
  final _kelasController = TextEditingController();
  final _angkatanController = TextEditingController();

  final _oldPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _savingProfile = false;
  bool _savingPassword = false;

  @override
  void initState() {
    super.initState();
    final user = AuthService.instance.currentUser;
    if (user != null) {
      _namaController.text = user.nama;
      _npmController.text = user.npmNidn;
      _emailController.text = user.email;
      _noHpController.text = user.noHp;
      _kelasController.text = user.kelas;
      _angkatanController.text = user.angkatan;
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _npmController.dispose();
    _emailController.dispose();
    _noHpController.dispose();
    _kelasController.dispose();
    _angkatanController.dispose();
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  bool get _isMahasiswa =>
      AuthService.instance.currentUser?.role == UserRole.mahasiswa;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: _warnaUtama,
      ),
    );
  }

  Future<void> _saveProfile() async {
    if (!_profileFormKey.currentState!.validate()) return;

    final user = AuthService.instance.currentUser;
    if (user == null) {
      _showMessage('Sesi berakhir. Silakan login ulang.');
      return;
    }

    setState(() => _savingProfile = true);
    try {
      // NPM/NIDN dan password sengaja tidak ikut diubah di sini.
      await AuthService.instance.updateProfile(
        nama: _namaController.text,
        email: _emailController.text,
        noHp: _noHpController.text,
        kelas: _kelasController.text,
        angkatan: _angkatanController.text,
      );
      if (!mounted) return;
      setState(() {});
      _showMessage('Profil berhasil disimpan.');
    } on AppException catch (e) {
      if (!mounted) return;
      _showMessage(e.message);
    } finally {
      if (mounted) {
        setState(() => _savingProfile = false);
      }
    }
  }

  Future<void> _updatePassword() async {
    if (!_passwordFormKey.currentState!.validate()) return;

    setState(() => _savingPassword = true);
    try {
      await AuthService.instance.changePassword(
        oldPassword: _oldPasswordController.text,
        newPassword: _newPasswordController.text,
      );
      if (!mounted) return;
      _oldPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      setState(() {});
      _showMessage('Password berhasil diubah.');
    } on AppException catch (e) {
      if (!mounted) return;
      _showMessage(e.message);
    } finally {
      if (mounted) {
        setState(() => _savingPassword = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    if (user == null) {
      return Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.fromSeed(
            seedColor: _warnaUtama,
            primary: _warnaUtama,
          ),
        ),
        child: const Scaffold(
          body: Center(child: Text('Sesi tidak ditemukan. Silakan login ulang.')),
        ),
      );
    }

    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _warnaUtama,
          primary: _warnaUtama,
        ),
      ),
      child: Scaffold(
        backgroundColor: _warnaLatar,
        appBar: currentUserAppBar(),
      drawer: MyDrawer(currentroute: widget.currentRoute),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: _JudulHalaman(
                  judul: 'Profil',
                  subjudul: 'Kelola informasi profil Anda',
                ),
              ),
              ElevatedButton(
                onPressed: _savingProfile ? null : _saveProfile,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _warnaUtama,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 48),
                ),
                child: _savingProfile
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Simpan Profil'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 44,
                  backgroundColor: _warnaUtama,
                  child: Text(
                    user.initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  user.nama,
                  style: const TextStyle(
                    color: kTextDark,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                _StatusBadge(role: user.role),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Form(
            key: _profileFormKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                labeledField(
                  'Nama Lengkap',
                  TextFormField(
                    controller: _namaController,
                    cursorColor: _warnaUtama,
                    decoration: _dekorasi(hintText: 'Nama lengkap'),
                    validator: (value) =>
                        Validators.requiredField(value, 'Nama lengkap'),
                  ),
                ),
                const SizedBox(height: 16),
                labeledField(
                  'Email',
                  TextFormField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    cursorColor: _warnaUtama,
                    decoration: _dekorasi(hintText: 'email@unsika.ac.id'),
                    validator: Validators.email,
                  ),
                ),
                const SizedBox(height: 16),
                labeledField(
                  'Nomor HP / WhatsApp',
                  TextFormField(
                    controller: _noHpController,
                    keyboardType: TextInputType.phone,
                    cursorColor: _warnaUtama,
                    decoration: _dekorasi(hintText: '081234567890'),
                    validator: Validators.phone,
                  ),
                ),
                const SizedBox(height: 16),
                labeledField(
                  'Kelas',
                  TextFormField(
                    controller: _kelasController,
                    enabled: _isMahasiswa,
                    cursorColor: _warnaUtama,
                    decoration: _dekorasi(hintText: 'TI-3A'),
                    validator: (value) => _isMahasiswa
                        ? Validators.requiredField(value, 'Kelas')
                        : null,
                  ),
                ),
                const SizedBox(height: 16),
                labeledField(
                  'Angkatan',
                  TextFormField(
                    controller: _angkatanController,
                    enabled: _isMahasiswa,
                    keyboardType: TextInputType.number,
                    cursorColor: _warnaUtama,
                    decoration: _dekorasi(hintText: '2021'),
                    validator: (value) {
                      if (_isMahasiswa) {
                        final requiredError =
                            Validators.requiredField(value, 'Angkatan');
                        if (requiredError != null) return requiredError;
                      }
                      return Validators.angkatan(value);
                    },
                  ),
                ),
                const SizedBox(height: 16),
                labeledField(
                  'NPM / NIDN (Tidak Dapat Diubah)',
                  TextFormField(
                    controller: _npmController,
                    readOnly: true,
                    cursorColor: _warnaUtama,
                    decoration: _dekorasi(readOnly: true),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          const Text(
            'Ubah Password',
            style: TextStyle(
              color: kTextDark,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Form(
            key: _passwordFormKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                labeledField(
                  'Password Lama',
                  TextFormField(
                    controller: _oldPasswordController,
                    obscureText: _obscureOld,
                    cursorColor: _warnaUtama,
                    decoration: _dekorasi(
                      suffixIcon: _visibilityToggle(
                        _obscureOld,
                        () => setState(() => _obscureOld = !_obscureOld),
                      ),
                    ),
                    validator: (value) =>
                        Validators.requiredField(value, 'Password lama'),
                  ),
                ),
                const SizedBox(height: 16),
                labeledField(
                  'Password Baru',
                  TextFormField(
                    controller: _newPasswordController,
                    obscureText: _obscureNew,
                    cursorColor: _warnaUtama,
                    decoration: _dekorasi(
                      hintText: 'Minimal 8 karakter',
                      suffixIcon: _visibilityToggle(
                        _obscureNew,
                        () => setState(() => _obscureNew = !_obscureNew),
                      ),
                    ),
                    validator: (value) {
                      final passwordError = Validators.password(value);
                      if (passwordError != null) return passwordError;
                      if (value == _oldPasswordController.text) {
                        return 'Password baru harus berbeda dari password lama.';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: 16),
                labeledField(
                  'Konfirmasi Password Baru',
                  TextFormField(
                    controller: _confirmPasswordController,
                    obscureText: _obscureConfirm,
                    cursorColor: _warnaUtama,
                    decoration: _dekorasi(
                      suffixIcon: _visibilityToggle(
                        _obscureConfirm,
                        () => setState(() => _obscureConfirm = !_obscureConfirm),
                      ),
                    ),
                    validator: (value) {
                      final requiredError =
                          Validators.requiredField(value, 'Konfirmasi password');
                      if (requiredError != null) return requiredError;
                      if (value != _newPasswordController.text) {
                        return 'Konfirmasi password tidak cocok.';
                      }
                      return null;
                    },
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _savingPassword ? null : _updatePassword,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _warnaUtama,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 48),
                    ),
                    child: _savingPassword
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Update Password'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
      ),
    );
  }

  Widget _visibilityToggle(bool obscured, VoidCallback onPressed) {
    return IconButton(
      tooltip: obscured ? 'Tampilkan password' : 'Sembunyikan password',
      icon: Icon(
        obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        color: kTextMuted,
      ),
      onPressed: onPressed,
    );
  }
}

class _JudulHalaman extends StatelessWidget {
  const _JudulHalaman({required this.judul, required this.subjudul});

  final String judul;
  final String subjudul;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            judul,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: kTextDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subjudul,
            style: const TextStyle(fontSize: 13, color: kTextMuted),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.role});

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (role) {
      UserRole.mahasiswa => (const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
      UserRole.aslab => (const Color(0xFFFEF3C7), const Color(0xFFB45309)),
      _ => (kBorder, kTextDark),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        role.label,
        style: TextStyle(
          color: foreground,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
