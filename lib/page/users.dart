import 'package:flutter/material.dart';
import 'package:inventaris_v_pbm/auth/auth_service.dart';
import 'package:inventaris_v_pbm/auth/form_widgets.dart';
import 'package:inventaris_v_pbm/data/user_repository.dart';
import 'package:inventaris_v_pbm/models/user_account.dart';
import 'package:inventaris_v_pbm/page/user_form.dart';
import 'package:inventaris_v_pbm/sidennavbar/current_user_app_bar.dart';
import 'package:inventaris_v_pbm/sidennavbar/sidebar.dart';

const Color _warnaLatar = Color(0xFFF1F5F9);
const Color _warnaUtama = Color(0xFF1E3A8A);
const Color _warnaKartu = Color(0xFFF8FAFC);
const Color _warnaBahaya = Color(0xFFDC2626);

InputDecoration _dekorasi({
  String? hintText,
  Widget? suffixIcon,
  Widget? prefixIcon,
  bool readOnly = false,
}) {
  return inputDecoration(
    hintText: hintText,
    suffixIcon: suffixIcon,
    readOnly: readOnly,
  ).copyWith(
    prefixIcon: prefixIcon,
    focusColor: _warnaUtama,
    hoverColor: _warnaUtama,
  );
}

/// Menu Data User (khusus Admin / Kepala Lab).
class UsersPage extends StatefulWidget {
  const UsersPage({super.key});

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  final _searchController = TextEditingController();
  final List<UserAccount> _accounts = [];
  bool _loading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final accounts = await UserRepository.instance.fetchAll();
      if (!mounted) return;
      setState(() {
        _accounts
          ..clear()
          ..addAll(accounts);
        _loading = false;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Daftar per tab. Admin sengaja tidak dicantumkan, sehingga hanya role
  /// yang diminta yang bisa tampil di kedua tab.
  List<UserAccount> _usersFor(UserRole role) {
    final query = _searchController.text.trim().toLowerCase();
    return _accounts.where((user) {
      final matchesRole = user.role == role;
      final matchesQuery = query.isEmpty ||
          user.nama.toLowerCase().contains(query) ||
          user.npmNidn.toLowerCase().contains(query) ||
          user.email.toLowerCase().contains(query);
      return matchesRole && matchesQuery;
    }).toList();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: _warnaUtama,
      ),
    );
  }

  Future<void> _openForm({UserAccount? account}) async {
    final saved = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => UserFormPage(account: account)),
    );
    if (saved != null && mounted) {
      await _load();
      if (!mounted) return;
      if (account == null) {
        _showMessage('User berhasil ditambahkan.');
      } else if (saved == 'reset') {
        _showMessage('Password user berhasil direset.');
      } else {
        _showMessage('Data user berhasil diperbarui.');
      }
    }
  }

  Future<void> _confirmDelete(UserAccount account) async {
    if (AuthService.instance.currentUser?.id == account.id) {
      _showMessage('Akun yang sedang digunakan tidak dapat dihapus.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text(
          'Konfirmasi Hapus',
          style: TextStyle(fontSize: 20),
        ),
        content: Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Apakah Anda yakin ingin menghapus user '),
              TextSpan(
                text: account.nama,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const TextSpan(text: ' ? Tindakan ini tidak dapat dibatalkan.'),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            style: OutlinedButton.styleFrom(
              foregroundColor: _warnaUtama,
              side: const BorderSide(color: _warnaUtama),
            ),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _warnaBahaya,
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    try {
      await UserRepository.instance.delete(account.id);
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      _showMessage('User berhasil dihapus.');
    } on AppException catch (e) {
      if (!mounted) return;
      _showMessage(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentId = AuthService.instance.currentUser?.id;

    Widget daftarTab(UserRole role) {
      final users = _usersFor(role);
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        children: [
          Text(
            'Daftar ${role.label} · Total: ${users.length}',
            style: const TextStyle(
              color: kTextDark,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          if (users.isEmpty)
            const _KosongState('Tidak ada user yang cocok dengan pencarian.'),
          for (final user in users) ...[
            _UserCard(
              account: user,
              isSelf: user.id == currentId,
              onEdit: () => _openForm(account: user),
              onDelete: () => _confirmDelete(user),
            ),
            const SizedBox(height: 12),
          ],
        ],
      );
    }

    return DefaultTabController(
      length: 2,
      child: Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.fromSeed(
            seedColor: _warnaUtama,
            primary: _warnaUtama,
          ),
        ),
        child: Scaffold(
        backgroundColor: _warnaLatar,
        appBar: currentUserAppBar(),
        drawer: const MyDrawer(currentroute: 'users.dart'),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: _JudulHalaman(
                      judul: 'Data User',
                      subjudul: 'Kelola mahasiswa dan laboran laboratorium',
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: () => _openForm(),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Tambah User'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _warnaUtama,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 48),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                cursorColor: _warnaUtama,
                decoration: _dekorasi(
                  hintText: 'Cari nama, NPM/NIDN, atau email...',
                  prefixIcon: const Icon(Icons.search, color: kTextMuted),
                ),
              ),
            ),
            TabBar(
              isScrollable: true,
              labelColor: kPrimaryBlue,
              unselectedLabelColor: kTextMuted,
              indicatorColor: kPrimaryBlue,
              indicatorWeight: 2,
              labelStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              unselectedLabelStyle: const TextStyle(fontSize: 13),
              tabs: [
                Tab(text: UserRole.mahasiswa.label),
                Tab(text: UserRole.aslab.label),
              ],
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _errorMessage != null
                      ? _ErrorState(
                          message: _errorMessage!,
                          onRetry: _load,
                        )
                      : TabBarView(
                          children: [
                            daftarTab(UserRole.mahasiswa),
                            daftarTab(UserRole.aslab),
                          ],
                        ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.account,
    required this.isSelf,
    required this.onEdit,
    required this.onDelete,
  });

  final UserAccount account;
  final bool isSelf;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final details = [account.kelas, account.angkatan, account.noHp]
        .where((value) => value.isNotEmpty)
        .join(' · ');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _warnaKartu,
        border: Border.all(color: kBorder, width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isSelf ? '${account.nama} (Anda)' : account.nama,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: kTextDark,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _StatusBadge(role: account.role),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            account.npmNidn,
            style: const TextStyle(color: kTextMuted, fontSize: 13),
          ),
          if (details.isNotEmpty)
            Text(
              details,
              style: const TextStyle(color: kTextMuted, fontSize: 13),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onEdit,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: kTextDark,
                    side: const BorderSide(color: kBorder),
                    minimumSize: const Size(0, 44),
                    padding: EdgeInsets.zero,
                  ),
                  child: const Text('Edit'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: onDelete,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _warnaBahaya,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 44),
                    padding: EdgeInsets.zero,
                  ),
                  child: const Text('Hapus'),
                ),
              ),
            ],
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

class _KosongState extends StatelessWidget {
  const _KosongState(this.pesan);

  final String pesan;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          const Icon(Icons.inbox_outlined, size: 40, color: kTextMuted),
          const SizedBox(height: 10),
          Text(
            pesan,
            textAlign: TextAlign.center,
            style: const TextStyle(color: kTextMuted),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 40, color: kTextMuted),
            const SizedBox(height: 10),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: kTextMuted),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(
                foregroundColor: _warnaUtama,
                side: const BorderSide(color: _warnaUtama),
              ),
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
