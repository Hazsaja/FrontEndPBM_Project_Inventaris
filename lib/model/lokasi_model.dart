/// Model lokasi penyimpanan yang dipakai halaman Lokasi dan form Barang.
///
/// Dipisahkan dari `page/lokasi.dart` supaya lapisan data
/// (`LokasiRepository`) dan halaman lain bisa memakainya tanpa saling
/// bergantung pada widget.
class LocationModel {
  final int id;
  String namaLokasi;
  String keterangan;
  int jumlahBarang;

  LocationModel({
    required this.id,
    required this.namaLokasi,
    required this.keterangan,
    this.jumlahBarang = 0,
  });

  /// Baris dari tabel `lokasi` (SQLite).
  factory LocationModel.fromRow(Map<String, Object?> row) {
    return LocationModel(
      id: row['id'] as int,
      namaLokasi: (row['nama_lokasi'] as String?) ?? '',
      keterangan: (row['keterangan'] as String?) ?? '',
      jumlahBarang: (row['jumlah_barang'] as int?) ?? 0,
    );
  }
}
