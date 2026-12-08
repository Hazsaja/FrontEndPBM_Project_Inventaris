import 'package:sqflite/sqflite.dart' show DatabaseException;

import '../model/lokasi_model.dart';
import 'app_database.dart';

/// Error yang aman ditampilkan ke pengguna (mis. nama lokasi duplikat).
class LokasiException implements Exception {
  const LokasiException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Sumber data tunggal untuk tabel `lokasi`.
///
/// Halaman Lokasi memakai repository ini untuk CRUD, sedangkan halaman Barang
/// memakai [names] untuk dropdown/filter. Dengan begitu lokasi baru langsung
/// tersedia di seluruh aplikasi.
class LokasiRepository {
  LokasiRepository._();

  static final LokasiRepository instance = LokasiRepository._();

  final List<String> _names = <String>[];

  /// Nama lokasi terbaru, dipakai dropdown Barang dan filter Laporan.
  List<String> get names => List<String>.unmodifiable(_names);

  /// Muat ulang cache nama lokasi dari database.
  Future<void> refreshNames() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'lokasi',
      columns: ['nama_lokasi'],
      orderBy: 'nama_lokasi ASC',
    );
    _names
      ..clear()
      ..addAll(rows.map((row) => (row['nama_lokasi'] as String?) ?? ''));
  }

  Future<List<LocationModel>> getAll() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'lokasi',
      columns: ['id', 'nama_lokasi', 'keterangan'],
      orderBy: 'nama_lokasi ASC',
    );
    return rows.map(LocationModel.fromRow).toList();
  }

  Future<bool> namaTerpakai(String nama, {int? kecualiId}) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery(
      'SELECT id FROM lokasi WHERE LOWER(nama_lokasi) = LOWER(?) LIMIT 1',
      [nama.trim()],
    );
    if (rows.isEmpty) return false;
    if (kecualiId != null && rows.first['id'] == kecualiId) return false;
    return true;
  }

  Future<void> tambah({
    required String nama,
    String keterangan = '',
  }) async {
    final namaBersih = _validasiNama(nama);
    final keteranganBersih = _validasiKeterangan(keterangan);

    if (await namaTerpakai(namaBersih)) {
      throw LokasiException('Nama lokasi "$namaBersih" sudah digunakan.');
    }

    final db = await AppDatabase.instance.database;
    try {
      await db.insert('lokasi', {
        'nama_lokasi': namaBersih,
        'keterangan': keteranganBersih,
      });
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw LokasiException('Nama lokasi "$namaBersih" sudah digunakan.');
      }
      throw LokasiException('Gagal menyimpan lokasi: ${e.toString()}');
    }
    await refreshNames();
  }

  Future<void> ubah({
    required int id,
    required String nama,
    String keterangan = '',
  }) async {
    final namaBersih = _validasiNama(nama);
    final keteranganBersih = _validasiKeterangan(keterangan);

    if (await namaTerpakai(namaBersih, kecualiId: id)) {
      throw LokasiException('Nama lokasi "$namaBersih" sudah digunakan.');
    }

    final db = await AppDatabase.instance.database;
    try {
      final jumlah = await db.update(
        'lokasi',
        {'nama_lokasi': namaBersih, 'keterangan': keteranganBersih},
        where: 'id = ?',
        whereArgs: [id],
      );
      if (jumlah == 0) {
        throw const LokasiException('Lokasi tidak ditemukan.');
      }
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        throw LokasiException('Nama lokasi "$namaBersih" sudah digunakan.');
      }
      throw LokasiException('Gagal memperbarui lokasi: ${e.toString()}');
    }
    await refreshNames();
  }

  Future<void> hapus(int id) async {
    final db = await AppDatabase.instance.database;
    try {
      final jumlah = await db.delete(
        'lokasi',
        where: 'id = ?',
        whereArgs: [id],
      );
      if (jumlah == 0) {
        throw const LokasiException('Lokasi tidak ditemukan.');
      }
    } on DatabaseException catch (e) {
      throw LokasiException(
        'Lokasi tidak dapat dihapus karena masih dipakai oleh barang. '
        '${e.toString()}',
      );
    }
    await refreshNames();
  }

  String _validasiNama(String nama) {
    final hasil = nama.trim();
    if (hasil.isEmpty) {
      throw const LokasiException('Nama lokasi wajib diisi.');
    }
    if (hasil.length > 100) {
      throw const LokasiException('Nama lokasi maksimal 100 karakter.');
    }
    return hasil;
  }

  String _validasiKeterangan(String keterangan) {
    final hasil = keterangan.trim();
    if (hasil.length > 500) {
      throw const LokasiException('Keterangan maksimal 500 karakter.');
    }
    return hasil;
  }
}
