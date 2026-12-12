import 'package:flutter/material.dart';
import 'package:inventaris_v_pbm/auth/auth_service.dart';
import 'package:inventaris_v_pbm/auth/form_widgets.dart';
import 'package:inventaris_v_pbm/data/peminjaman_repository.dart';
import 'package:inventaris_v_pbm/sidennavbar/current_user_app_bar.dart';
import 'package:inventaris_v_pbm/sidennavbar/sidebar.dart';
import 'package:inventaris_v_pbm/widgets/peminjaman_widgets.dart';

/// Pengembalian Barang untuk Mahasiswa/Laboran (mobile).
class PengembalianPage extends StatefulWidget {
  const PengembalianPage({super.key});

  @override
  State<PengembalianPage> createState() => _PengembalianPageState();
}

class _PengembalianPageState extends State<PengembalianPage> {
  final PeminjamanRepository _repo = PeminjamanRepository.instance;

  @override
  void initState() {
    super.initState();
    Future.microtask(_repo.fetchSemua);
  }

  Future<void> _kembalikan(Peminjaman p) async {
    final ok = await konfirmasi(context,
        judul: 'Ajukan pengembalian',
        pesan: 'Ajukan pengembalian untuk barang ini?',
        ya: 'Ajukan');
    if (!ok || !mounted) return;
    try {
      await _repo.ajukanPengembalian(p.id);
      if (!mounted) return;
      tampilkanSnack(context, 'Pengembalian diajukan, menunggu admin');
    } on AppException catch (e) {
      if (!mounted) return;
      tampilkanSnack(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    return Scaffold(
      backgroundColor: kLatar,
      appBar: currentUserAppBar(),
      drawer: const MyDrawer(currentroute: 'pengembalian.dart'),
      body: ListenableBuilder(
        listenable: _repo,
        builder: (context, _) {
          final data = _repo
              .milik(user?.id ?? '')
              .where((p) =>
                  p.status == StatusPinjam.dipinjam ||
                  p.status == StatusPinjam.menungguKembali)
              .toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const JudulHalaman(
                judul: 'Pengembalian Barang',
                subjudul: 'Pilih barang yang ingin Anda kembalikan',
              ),
              if (_repo.isLoading && _repo.semua.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_repo.error != null && _repo.semua.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 32),
                  child: Column(
                    children: [
                      const Icon(Icons.cloud_off_outlined,
                          size: 40, color: kTextMuted),
                      const SizedBox(height: 10),
                      Text(_repo.error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: kTextMuted)),
                      const SizedBox(height: 12),
                      OutlinedButton(
                          onPressed: _repo.fetchSemua,
                          child: const Text('Coba lagi')),
                    ],
                  ),
                )
              else if (data.isEmpty)
                const KosongState('Tidak ada barang yang sedang dipinjam.',
                    icon: Icons.inventory_2_outlined)
              else
                for (final p in data)
                  PeminjamanCard(
                    item: p,
                    aksi: [
                      if (p.status == StatusPinjam.dipinjam)
                        AksiTombol(
                            label: 'Kembalikan',
                            utama: true,
                            onPressed: () => _kembalikan(p)),
                    ],
                  ),
            ],
          );
        },
      ),
    );
  }
}
