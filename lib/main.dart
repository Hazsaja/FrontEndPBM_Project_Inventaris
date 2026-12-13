import 'package:flutter/material.dart';
import 'package:inventaris_v_pbm/auth/role_guard.dart';
import 'package:inventaris_v_pbm/data/app_database.dart';
import 'package:inventaris_v_pbm/data/lokasi_repository.dart';
import 'package:inventaris_v_pbm/page/belum_tersedia.dart';
import 'package:inventaris_v_pbm/page/dashboard_user.dart';
import 'package:inventaris_v_pbm/page/dashboard_admin.dart';
import 'package:inventaris_v_pbm/page/peminjaman.dart';
import 'package:inventaris_v_pbm/page/pengembalian.dart';
import 'package:inventaris_v_pbm/page/admin_peminjaman.dart';
import 'package:inventaris_v_pbm/page/admin_pengembalian.dart';
import 'package:inventaris_v_pbm/page/riwayat.dart';
import 'package:inventaris_v_pbm/page/aktivitas.dart';
import 'package:inventaris_v_pbm/page/laporan.dart';
import 'package:inventaris_v_pbm/page/users.dart';
import 'package:inventaris_v_pbm/page/profil.dart';
import 'page/barang.dart';
import 'page/lokasi.dart';
import 'page/katalog.dart';
import 'page/login.dart';
import 'page/kategori.dart';

//Jadi setiap kalian bikin page baru tolong diimport disini.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _siapkanDatabase();
  runApp(MyApp());
}

/// Membuat/membuka database lokal dan memuat cache nama lokasi sebelum UI
/// dibangun, sehingga dropdown lokasi di form Barang langsung terisi.
Future<void> _siapkanDatabase() async {
  try {
    await AppDatabase.instance.database;
    await LokasiRepository.instance.refreshNames();
  } catch (e, stackTrace) {
    debugPrint('Gagal menyiapkan database lokal: $e');
    debugPrint('$stackTrace');
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: LoginPage(),
      routes: {
        //jangan lupa masukin diroute sesuai contoh.
        //untuk nama kayak main.dart itu bisa lihat di sidebar.dart
        'login.dart': (context) => LoginPage(),
        'main.dart': (context) => const RoleGuard(
              access: PageAccess.staffOnly,
              child: AdminDashboardPage(),
            ),
        'barang.dart': (context) => const RoleGuard(
              access: PageAccess.staffOnly,
              child: Barang(),
            ),
        'lokasi.dart': (context) => const RoleGuard(
              access: PageAccess.staffOnly,
              child: LocationLab(),
            ),
        'katalog.dart': (context) => const RoleGuard(
              access: PageAccess.mahasiswaOnly,
              child: Katalog(),
            ),
        'kategori.dart': (context) => const RoleGuard(
              access: PageAccess.staffOnly,
              child: KategoriPage(),
            ),
        'users.dart': (context) => const RoleGuard(
              access: PageAccess.adminOnly,
              child: UsersPage(),
            ),
        'profil_admin.dart': (context) => const RoleGuard(
              access: PageAccess.staffOnly,
              child: ProfilePage(currentRoute: 'profil_admin.dart'),
            ),
        'admin_peminjaman.dart': (context) => const RoleGuard(
              access: PageAccess.staffOnly,
              child: AdminPeminjamanPage(),
            ),
        'admin_pengembalian.dart': (context) => const RoleGuard(
              access: PageAccess.staffOnly,
              child: AdminPengembalianPage(),
            ),
        'aktivitas.dart': (context) => const RoleGuard(
              access: PageAccess.staffOnly,
              child: AktivitasPage(),
            ),
        'laporan.dart': (context) => const RoleGuard(
              access: PageAccess.staffOnly,
              child: LaporanPage(),
            ),
        'riwayat.dart': (context) => const RoleGuard(
              access: PageAccess.mahasiswaOnly,
              child: RiwayatPage(),
            ),
        'peminjaman.dart': (context) => const RoleGuard(
              access: PageAccess.mahasiswaOnly,
              child: PeminjamanPage(),
            ),
        'pengembalian.dart': (context) => const RoleGuard(
              access: PageAccess.mahasiswaOnly,
              child: PengembalianPage(),
            ),
        'dashboard_user.dart': (context) => const RoleGuard(
              access: PageAccess.mahasiswaOnly,
              child: DashboardUserPage(),
            ),
        'profil_user.dart': (context) => const RoleGuard(
              access: PageAccess.mahasiswaOnly,
              child: ProfilePage(currentRoute: 'profil_user.dart'),
            ),
      },
      onUnknownRoute: (settings) => MaterialPageRoute(
        builder: (_) => BelumTersediaPage(routeName: settings.name ?? '-'),
      ),
    );
  }
}
