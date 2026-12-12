import 'dart:typed_data';

int _toInt(dynamic value) {
  if (value is int) return value;
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

/// Model barang yang dipakai halaman Barang, Katalog, Dashboard, dan Laporan.
///
/// Field `kategori`, `lokasi`, dan `lab` menyimpan nama untuk tampilan,
/// sedangkan `kategoriId`, `lokasiId`, dan `labId` dipakai saat mengirim data
/// ke API. [gambarBytes] hanya untuk pratinjau lokal (belum ada upload gambar).
class ItemBarang {
  const ItemBarang({
    required this.id,
    required this.kode,
    required this.nama,
    required this.kategori,
    required this.lokasi,
    required this.lab,
    required this.stok,
    required this.kondisi,
    this.kategoriId = 0,
    this.lokasiId = 0,
    this.labId,
    this.satuan = 'unit',
    this.stokMinimum = 1,
    this.deskripsi = '',
    this.gambar = '',
    this.gambarBytes,
  });

  factory ItemBarang.fromJson(Map<String, dynamic> json) {
    return ItemBarang(
      id: _toInt(json['id']),
      kode: (json['kode_barang'] ?? '').toString(),
      nama: (json['nama_barang'] ?? '').toString(),
      kategori: (json['nama_kategori'] ?? '').toString(),
      kategoriId: _toInt(json['kategori_id']),
      lokasi: (json['nama_lokasi'] ?? '').toString(),
      lokasiId: _toInt(json['lokasi_id']),
      lab: (json['nama_lab'] ?? '').toString(),
      labId: json['lab_id'] == null ? null : _toInt(json['lab_id']),
      stok: _toInt(json['stok']),
      satuan: (json['satuan'] ?? 'unit').toString(),
      kondisi: (json['kondisi_label'] ?? _labelKondisi(json['kondisi'])).toString(),
      stokMinimum: _toInt(json['stok_minimum']),
      deskripsi: (json['keterangan'] ?? '').toString(),
      gambar: (json['gambar'] ?? '').toString(),
    );
  }

  final int id;
  final String kode;
  final String nama;
  final String kategori;
  final int kategoriId;
  final String lokasi;
  final int lokasiId;
  final String lab;
  final int? labId;
  final int stok;
  final String satuan;
  final String kondisi;
  final int stokMinimum;
  final String deskripsi;
  final String gambar;
  final Uint8List? gambarBytes;

  static String _labelKondisi(dynamic kondisi) {
    switch ((kondisi ?? '').toString().toLowerCase()) {
      case 'rusak ringan':
        return 'Rusak Ringan';
      case 'rusak berat':
        return 'Rusak Berat';
      default:
        return 'Baik';
    }
  }
}
