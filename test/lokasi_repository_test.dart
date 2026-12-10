import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventaris_v_pbm/data/app_database.dart';
import 'package:inventaris_v_pbm/data/lokasi_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late Directory tempDir;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    // Pakai factory desktop (FFI) agar test bisa membuka SQLite sungguhan.
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    sqfliteFfiInit();
    tempDir = await Directory.systemTemp.createTemp('inventaris_lab_test_');
    databaseFactoryFfi.setDatabasesPath(tempDir.path);
  });

  tearDownAll(() async {
    debugDefaultTargetPlatformOverride = null;
    await AppDatabase.instance.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('Data lokasi dari inventaris_lab.sql ikut ter-seed', () async {
    await AppDatabase.instance.database;
    final lokasi = await LokasiRepository.instance.getAll();

    expect(lokasi.length, 5);
    expect(
      lokasi.map((item) => item.namaLokasi),
      containsAll([
        'Lab Komputer 1',
        'Lab Komputer 2',
        'Lemari Kit IoT',
        'Rak Komponen',
        'Ruang Aslab/Teknisi',
      ]),
    );
  });

  test('CRUD lokasi tersimpan permanen di SQLite', () async {
    await LokasiRepository.instance.tambah(
      nama: '  Rak Praktikum  ',
      keterangan: 'Area praktikum',
    );

    // Simulasikan aplikasi ditutup lalu dibuka lagi: koneksi ditutup dan
    // dibuka ulang. Data harus tetap ada karena tersimpan di file SQLite.
    await AppDatabase.instance.close();

    final setelahTambah = await LokasiRepository.instance.getAll();
    final baru = setelahTambah.firstWhere(
      (item) => item.namaLokasi == 'Rak Praktikum',
    );
    expect(baru.keterangan, 'Area praktikum');
    expect(LokasiRepository.instance.names, contains('Rak Praktikum'));

    // Nama duplikat (beda kapitalisasi) harus ditolak.
    await expectLater(
      LokasiRepository.instance.tambah(nama: 'rak praktikum'),
      throwsA(isA<LokasiException>()),
    );

    await LokasiRepository.instance.ubah(
      id: baru.id,
      nama: 'Rak Praktikum 1',
      keterangan: 'Diperbarui',
    );
    final setelahUbah = await LokasiRepository.instance.getAll();
    expect(
      setelahUbah.any((item) => item.namaLokasi == 'Rak Praktikum 1'),
      isTrue,
    );

    await LokasiRepository.instance.hapus(baru.id);
    final setelahHapus = await LokasiRepository.instance.getAll();
    expect(
      setelahHapus.any((item) => item.namaLokasi == 'Rak Praktikum 1'),
      isFalse,
    );
    expect(LokasiRepository.instance.names, isNot(contains('Rak Praktikum 1')));
  });
}
