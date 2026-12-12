import 'package:flutter/material.dart';
import 'package:inventaris_v_pbm/auth/form_widgets.dart';
import 'package:inventaris_v_pbm/auth/validators.dart';
import 'package:inventaris_v_pbm/data/user_repository.dart';
import 'package:inventaris_v_pbm/models/user_account.dart';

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

/// Form Tambah User (account == null) dan Edit User (account != null).
/// Mengembalikan true ke halaman sebelumnya jika data berhasil disimpan.
class UserFormPage extends StatefulWidget {
  const UserFormPage({super.key, this.account});

  final UserAccount? account;

  @override
  State<UserFormPage> createState() => _UserFormPageState();
}

class _UserFormPageState extends State<UserFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;
  late final TextEditingController _npmController;
  late final TextEditingController _emailController;
  late final TextEditingController _kelasController;
  late final TextEditingController _angkatanController;
  late final TextEditingController _noHpController;
  final _passwordController = TextEditingController();
  late final TextEditingController _roleController;
  late UserRole _role;
  bool _obscurePassword = true;
  bool _saving = false;
  String? _errorMessage;

  bool get _isEdit => widget.account != null;

  /// Saat tambah hanya Mahasiswa dan Laboran (Asisten Lab) yang boleh dibuat.
  /// Saat edit role tidak dapat diubah.
  List<UserRole> get _roleOptions => _isEdit
      ? UserRole.values
      : const [UserRole.mahasiswa, UserRole.aslab];

  @override
  void initState() {
    super.initState();
    final account = widget.account;
    _namaController = TextEditingController(text: account?.nama ?? '');
    _npmController = TextEditingController(text: account?.npmNidn ?? '');
    _emailController = TextEditingController(text: account?.email ?? '');
    _kelasController = TextEditingController(text: account?.kelas ?? '');
    _angkatanController = TextEditingController(text: account?.angkatan ?? '');
    _noHpController = TextEditingController(text: account?.noHp ?? '');
    _role = account?.role ?? UserRole.mahasiswa;
    _roleController = TextEditingController(text: account?.role.label ?? '');
  }

  @override
  void dispose() {
    _namaController.dispose();
    _npmController.dispose();
    _emailController.dispose();
    _kelasController.dispose();
    _angkatanController.dispose();
    _noHpController.dispose();
    _passwordController.dispose();
    _roleController.dispose();
    super.dispose();
  }

  String? _validateKelas(String? value) {
    if (_role != UserRole.mahasiswa) return null;
    return Validators.requiredField(value, 'Kelas');
  }

  String? _validateAngkatan(String? value) {
    if (_role != UserRole.mahasiswa) return null;
    final requiredError = Validators.requiredField(value, 'Angkatan');
    if (requiredError != null) return requiredError;
    return Validators.angkatan(value);
  }

  Future<void> _save() async {
    setState(() => _errorMessage = null);
    if (!_formKey.currentState!.validate()) return;

    final repository = UserRepository.instance;
    final password = _passwordController.text;
    var result = 'update';

    setState(() => _saving = true);
    try {
      final account = widget.account;
      final isMahasiswa = _role == UserRole.mahasiswa;
      if (account == null) {
        await repository.create(
          nama: _namaController.text,
          npmNidn: _npmController.text,
          email: _emailController.text,
          password: password,
          role: _role,
          kelas: isMahasiswa ? _kelasController.text : '',
          angkatan: isMahasiswa ? _angkatanController.text : '',
          noHp: _noHpController.text,
        );
      } else {
        final updated = account.copyWith(
          nama: _namaController.text.trim(),
          npmNidn: _npmController.text.trim(),
          email: _emailController.text.trim(),
          role: account.role,
          kelas: isMahasiswa ? _kelasController.text.trim() : '',
          angkatan: isMahasiswa ? _angkatanController.text.trim() : '',
          noHp: _noHpController.text.trim(),
        );
        await repository.save(updated);
        if (password.isNotEmpty) {
          await repository.resetPassword(account.id, password);
          result = 'reset';
        }
      }
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _warnaUtama,
          primary: _warnaUtama,
        ),
      ),
      child: Scaffold(
        backgroundColor: _warnaLatar,
        appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: kTextDark,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          _isEdit ? 'Edit User' : 'Tambah User Baru',
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: kBorder),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_errorMessage != null) ...[
                FormErrorBanner(message: _errorMessage!),
                const SizedBox(height: 16),
              ],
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
                'NPM / NIDN',
                TextFormField(
                  controller: _npmController,
                  keyboardType: TextInputType.number,
                  cursorColor: _warnaUtama,
                  decoration: _dekorasi(hintText: 'NPM / NIDN'),
                  validator: Validators.npm,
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
                'Password',
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  cursorColor: _warnaUtama,
                  decoration: _dekorasi(
                    hintText: _isEdit
                        ? 'Kosongkan jika tidak diubah'
                        : 'Minimal 8 karakter',
                    suffixIcon: IconButton(
                      tooltip: _obscurePassword
                          ? 'Tampilkan password'
                          : 'Sembunyikan password',
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: kTextMuted,
                      ),
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  validator: (value) =>
                      Validators.password(value, optional: _isEdit),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _isEdit
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              labeledField(
                                'Role',
                                TextFormField(
                                  controller: _roleController,
                                  readOnly: true,
                                  decoration: _dekorasi(readOnly: true),
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Role tidak dapat diubah',
                                style: TextStyle(color: kTextMuted, fontSize: 12),
                              ),
                            ],
                          )
                        : labeledField(
                            'Role',
                            DropdownButtonFormField<UserRole>(
                              initialValue: _role,
                              dropdownColor: Colors.white,
                              focusColor: _warnaUtama,
                              decoration: _dekorasi(),
                              items: [
                                for (final role in _roleOptions)
                                  DropdownMenuItem<UserRole>(
                                    value: role,
                                    child: Text(role.label),
                                  ),
                              ],
                              onChanged: (value) {
                                if (value == null) return;
                                setState(() {
                                  _role = value;
                                  if (value != UserRole.mahasiswa) {
                                    _kelasController.clear();
                                    _angkatanController.clear();
                                  }
                                });
                              },
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: labeledField(
                      'Kelas',
                      TextFormField(
                        controller: _kelasController,
                        enabled: _role == UserRole.mahasiswa,
                        cursorColor: _warnaUtama,
                        decoration: _dekorasi(hintText: 'TI-3A'),
                        validator: _validateKelas,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: labeledField(
                      'Angkatan',
                      TextFormField(
                        controller: _angkatanController,
                        enabled: _role == UserRole.mahasiswa,
                        keyboardType: TextInputType.number,
                        cursorColor: _warnaUtama,
                        decoration: _dekorasi(hintText: '2021'),
                        validator: _validateAngkatan,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: labeledField(
                      'No HP',
                      TextFormField(
                        controller: _noHpController,
                        keyboardType: TextInputType.phone,
                        cursorColor: _warnaUtama,
                        decoration: _dekorasi(hintText: '0812...'),
                        validator: Validators.phone,
                      ),
                    ),
                  ),
                ],
              ),
              if (_isEdit) ...[
                const SizedBox(height: 12),
                const Text(
                  'Saat edit: kosongkan kolom Password jika tidak ingin diubah.',
                  style: TextStyle(color: kTextMuted, fontSize: 12),
                ),
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _warnaUtama,
                          side: const BorderSide(color: _warnaUtama),
                          minimumSize: const Size(0, 48),
                        ),
                        child: const Text('Batal'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _saving ? null : _save,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _warnaUtama,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 48),
                        ),
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Simpan'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
