import 'package:flutter/foundation.dart';
import 'package:inventaris_v_pbm/data/api_client.dart';
import 'package:inventaris_v_pbm/data/app_exception.dart';
import 'package:inventaris_v_pbm/model/barang_model.dart';

/// Satu pilihan metadata dari API (kategori, lokasi, atau laboratorium).
class BarangOption {
  const BarangOption({required this.id, required this.nama});

  factory BarangOption.fromJson(Map<String, dynamic> json) {
    return BarangOption(
      id: _toInt(json['id']),
      nama: (json['nama'] ?? '').toString(),
    );
  }

  final int id;
  final String nama;
}

/// Repository barang berbasis API (simlab.db).
///
/// Menjadi sumber data tunggal untuk halaman Barang, Katalog, Dashboard,
/// Laporan, dan hitungan barang di halaman Lokasi. Metadata dropdown
/// (kategori/lokasi/lab) ikut dimuat agar form mengirim ID yang valid.
class BarangRepository extends ChangeNotifier {
  BarangRepository._();

  static final BarangRepository instance = BarangRepository._();

  final List<ItemBarang> _data = [];
  final List<BarangOption> _kategori = [];
  final List<BarangOption> _lokasi = [];
  final List<BarangOption> _lab = [];
  bool _loading = false;
  String? _error;

  List<ItemBarang> get semua => List.unmodifiable(_data);
  List<BarangOption> get kategori => List.unmodifiable(_kategori);
  List<BarangOption> get lokasi => List.unmodifiable(_lokasi);
  List<BarangOption> get lab => List.unmodifiable(_lab);

  List<String> get namaKategori => _kategori.map((e) => e.nama).toList();
  List<String> get namaLokasi => _lokasi.map((e) => e.nama).toList();
  List<String> get namaLab => _lab.map((e) => e.nama).toList();

  bool get isLoading => _loading;
  String? get error => _error;
  int get total => _data.length;

  /// Tiga barang terbaru (API mengurutkan `id` menurun).
  List<ItemBarang> get terbaru => _data.take(3).toList();

  String namaKategoriDari(int id) => _nama(_kategori, id);
  String namaLokasiDari(int id) => _nama(_lokasi, id);
  String namaLabDari(int? id) => id == null ? '' : _nama(_lab, id);

  /// Muat data sekali saja, dipakai halaman yang tidak butuh data terbaru
  /// setiap dibuka.
  Future<void> ensureLoaded() async {
    if (_data.isNotEmpty || _loading) return;
    await fetch();
  }

  Future<void> fetch() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        ApiClient.instance.get('barang.php'),
        ApiClient.instance.get(
          'barang.php',
          query: const {'action': 'meta'},
        ),
      ]);

      _data
        ..clear()
        ..addAll(_parseItems(results[0]));

      final meta = _asMap(results[1]);
      _kategori
        ..clear()
        ..addAll(_parseOptions(meta['kategori']));
      _lokasi
        ..clear()
        ..addAll(_parseOptions(meta['lokasi']));
      _lab
        ..clear()
        ..addAll(_parseOptions(meta['lab']));
      _error = null;
    } on AppException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Gagal memuat data barang: $e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<ItemBarang> tambah(ItemBarang barang) => _simpan(barang, null);

  Future<ItemBarang> ubah(ItemBarang barang) => _simpan(barang, barang.id);

  Future<void> hapus(int id) async {
    await ApiClient.instance.delete('barang.php', query: {'id': '$id'});
    _data.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  Future<ItemBarang> _simpan(ItemBarang barang, int? id) async {
    final body = _body(barang);
    final data = id == null
        ? await ApiClient.instance.post('barang.php', body: body)
        : await ApiClient.instance.put(
            'barang.php',
            query: {'id': '$id'},
            body: body,
          );
    final item = ItemBarang.fromJson(_asMap(data));
    _data.removeWhere((e) => e.id == item.id);
    _data.insert(0, item);
    _error = null;
    notifyListeners();
    return item;
  }

  Map<String, dynamic> _body(ItemBarang b) {
    return {
      'kode_barang': b.kode,
      'nama_barang': b.nama,
      'kategori_id': b.kategoriId,
      'lokasi_id': b.lokasiId,
      if ((b.labId ?? 0) > 0) 'lab_id': b.labId,
      'stok': b.stok,
      'satuan': b.satuan.isEmpty ? 'unit' : b.satuan,
      'kondisi': _kondisiApi(b.kondisi),
      'stok_minimum': b.stokMinimum,
      'keterangan': b.deskripsi,
    };
  }

  String _kondisiApi(String kondisi) {
    switch (kondisi.toLowerCase()) {
      case 'rusak ringan':
        return 'rusak ringan';
      case 'rusak berat':
        return 'rusak berat';
      default:
        return 'baik';
    }
  }

  List<ItemBarang> _parseItems(dynamic rows) {
    if (rows is! List) return const [];
    return rows
        .whereType<Map>()
        .map((row) => ItemBarang.fromJson(_asMap(row)))
        .toList();
  }

  List<BarangOption> _parseOptions(dynamic rows) {
    if (rows is! List) return const [];
    return rows
        .whereType<Map>()
        .map((row) => BarangOption.fromJson(_asMap(row)))
        .toList();
  }

  String _nama(List<BarangOption> options, int id) {
    for (final option in options) {
      if (option.id == id) return option.nama;
    }
    return '';
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, item) => MapEntry(key.toString(), item));
    }
    throw const AppException('Respons server tidak valid.');
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
