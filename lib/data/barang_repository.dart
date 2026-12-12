import 'package:inventaris_v_pbm/data/app_exception.dart';
import 'package:inventaris_v_pbm/data/barang_api_service.dart';
import 'package:inventaris_v_pbm/model/barang_model.dart';

/// Cache bersama untuk data Barang dan master Lokasi/Lab.
///
/// Halaman Barang memakai repository ini untuk CRUD; halaman lain
/// (katalog, dashboard, laporan, kategori, lokasi) cukup membaca [items]
/// melalui getter `dataBarang` di `page/barang.dart`.
class BarangRepository {
  BarangRepository({required this.service});

  BarangRepository._()
      : service = BarangApiService.instance;

  static final BarangRepository instance = BarangRepository._();

  final BarangApiService service;

  final List<ItemBarang> _items = <ItemBarang>[];
  final List<PilihanMaster> _lokasi = <PilihanMaster>[];
  final List<PilihanMaster> _lab = <PilihanMaster>[];

  bool _loaded = false;
  bool _loading = false;
  String? _error;

  List<ItemBarang> get items => List<ItemBarang>.unmodifiable(_items);
  List<PilihanMaster> get lokasi => List<PilihanMaster>.unmodifiable(_lokasi);
  List<PilihanMaster> get lab => List<PilihanMaster>.unmodifiable(_lab);
  List<String> get namaLokasi => _lokasi.map((item) => item.nama).toList();

  bool get loaded => _loaded;
  bool get loading => _loading;
  String? get error => _error;

  /// Muat ulang seluruh data dari database pusat lewat API.
  Future<void> load() async {
    if (_loading) return;
    _loading = true;
    try {
      final hasil = await Future.wait([
        service.getAll(),
        service.getLokasi(),
        service.getLab(),
      ]);
      _items
        ..clear()
        ..addAll(hasil[0] as List<ItemBarang>);
      _lokasi
        ..clear()
        ..addAll(hasil[1] as List<PilihanMaster>);
      _lab
        ..clear()
        ..addAll(hasil[2] as List<PilihanMaster>);
      _error = null;
      _loaded = true;
    } on AppException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Gagal memuat data barang: $e';
    } finally {
      _loading = false;
    }
  }

  Future<ItemBarang> tambah(
    ItemBarang barang, {
    String? gambarData,
    String? gambarNama,
  }) async {
    final hasil = await service.create(
      barang,
      gambarData: gambarData,
      gambarNama: gambarNama,
    );
    await load();
    return hasil;
  }

  Future<ItemBarang> ubah(
    int id,
    ItemBarang barang, {
    String? gambarData,
    String? gambarNama,
  }) async {
    final hasil = await service.update(
      id,
      barang,
      gambarData: gambarData,
      gambarNama: gambarNama,
    );
    await load();
    return hasil;
  }

  Future<void> hapus(int id) async {
    await service.delete(id);
    await load();
  }
}
