import 'dart:typed_data';

/// Representasi satu barang dari tabel `items` di database pusat (simlab.db).
///
///- [kategoriId], [lokasiId], dan [labId] adalah foreign key asli di database.
///- [kode], [nama], [kategori], [lokasi], [lab], [deskripsi], dan [kondisi]
///  adalah label yang ditampilkan ke pengguna.
class ItemBarang {
  int id;
  String kode;
  String nama;
  String kategori;
  int? kategoriId;
  String lokasi;
  int? lokasiId;
  String lab;
  int? labId;
  int stok;
  String satuan;
  String kondisi;
  int stokMinimum;
  String deskripsi;
  String gambar;
  String? gambarUrl;
  Uint8List? gambarBytes;

  /// Ketersediaan stok real-time dari `GET barang.php?id=` (opsional).
  /// Hanya terisi saat detail barang dimuat ulang dari API.
  int? dipesan;
  int? dipinjam;
  int? selesai;
  int? tersedia;
  String? statusStok;

  ItemBarang({
    required this.id,
    required this.kode,
    required this.nama,
    required this.kategori,
    this.kategoriId,
    required this.lokasi,
    this.lokasiId,
    required this.lab,
    this.labId,
    required this.stok,
    this.satuan = 'unit',
    required this.kondisi,
    this.stokMinimum = 1,
    this.deskripsi = '',
    this.gambar = '',
    this.gambarUrl,
    this.gambarBytes,
    this.dipesan,
    this.dipinjam,
    this.selesai,
    this.tersedia,
    this.statusStok,
  });

  factory ItemBarang.fromJson(Map<String, dynamic> json) {
    final int? kategoriId = (json['kategori_id'] as num?)?.toInt();
    final int? lokasiId = (json['lokasi_id'] as num?)?.toInt();
    final int? labId = (json['lab_id'] as num?)?.toInt();
    final String kondisiApi = (json['kondisi'] as String? ?? 'baik').toLowerCase();

    return ItemBarang(
      id: (json['id'] as num?)?.toInt() ?? 0,
      kode: json['kode_barang'] as String? ?? '',
      nama: json['nama_barang'] as String? ?? '',
      kategori: json['nama_kategori'] as String? ?? '',
      kategoriId: kategoriId == null || kategoriId <= 0 ? null : kategoriId,
      lokasi: json['nama_lokasi'] as String? ?? '',
      lokasiId: lokasiId == null || lokasiId <= 0 ? null : lokasiId,
      lab: json['nama_lab'] as String? ?? '',
      labId: labId == null || labId <= 0 ? null : labId,
      stok: (json['stok'] as num?)?.toInt() ?? 0,
      satuan: json['satuan'] as String? ?? 'unit',
      kondisi: json['kondisi_label'] as String? ?? _labelKondisi(kondisiApi),
      stokMinimum: (json['stok_minimum'] as num?)?.toInt() ?? 1,
      deskripsi: json['keterangan'] as String? ?? '',
      gambar: json['gambar'] as String? ?? '',
      gambarUrl: json['gambar_url'] as String?,
      dipesan: (json['dipesan'] as num?)?.toInt(),
      dipinjam: (json['dipinjam'] as num?)?.toInt(),
      selesai: (json['selesai'] as num?)?.toInt(),
      tersedia: (json['tersedia'] as num?)?.toInt(),
      statusStok: json['status_stok'] as String?,
    );
  }

  /// Body JSON untuk POST/PUT ke `api/barang.php`.
  Map<String, dynamic> toRequestBody({
    String? gambarData,
    String? gambarNama,
  }) {
    return {
      'kode_barang': kode.trim(),
      'nama_barang': nama.trim(),
      'kategori_id': kategoriId ?? 0,
      'lokasi_id': lokasiId ?? 0,
      'lab_id': labId ?? 0,
      'stok': stok,
      'satuan': satuan.trim().isEmpty ? 'unit' : satuan.trim(),
      'kondisi': _kondisiApi(kondisi),
      'stok_minimum': stokMinimum,
      'keterangan': deskripsi.trim(),
      'gambar': gambar,
      if (gambarData != null && gambarData.isNotEmpty) 'gambar_data': gambarData,
      if (gambarNama != null && gambarNama.isNotEmpty) 'gambar_nama': gambarNama,
    };
  }

  static String _kondisiApi(String label) {
    switch (label.trim().toLowerCase()) {
      case 'rusak ringan':
        return 'rusak ringan';
      case 'rusak berat':
        return 'rusak berat';
      default:
        return 'baik';
    }
  }

  static String _labelKondisi(String nilai) {
    switch (nilai) {
      case 'rusak ringan':
        return 'Rusak Ringan';
      case 'rusak berat':
        return 'Rusak Berat';
      default:
        return 'Baik';
    }
  }
}

/// Opsi master (lokasi/laboratorium) dari database pusat.
class PilihanMaster {
  final int id;
  final String nama;
  final String keterangan;

  const PilihanMaster({
    required this.id,
    required this.nama,
    this.keterangan = '',
  });
}
