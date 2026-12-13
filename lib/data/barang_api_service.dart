import 'package:inventaris_v_pbm/data/api_client.dart';
import 'package:inventaris_v_pbm/data/app_exception.dart';
import 'package:inventaris_v_pbm/model/barang_model.dart';

/// Klien HTTP untuk `api/barang.php`, `api/lokasi.php`, dan `api/lab.php`.
///
/// Semua request memakai [ApiClient.instance] yang otomatis mengirim
/// `Authorization: Bearer <token>` setelah login.
class BarangApiService {
  BarangApiService({required this.client});

  BarangApiService._()
      : client = ApiClient.instance;

  static final BarangApiService instance = BarangApiService._();

  final ApiClient client;

  Future<List<ItemBarang>> getAll({
    String? q,
    int? kategoriId,
    int? lokasiId,
    int? labId,
    String? kondisi,
  }) async {
    final data = await client.get(
      'barang.php',
      query: <String, String>{
        if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
        if (kategoriId != null && kategoriId > 0)
          'kategori_id': '$kategoriId',
        if (lokasiId != null && lokasiId > 0) 'lokasi_id': '$lokasiId',
        if (labId != null && labId > 0) 'lab_id': '$labId',
        if (kondisi != null && kondisi.isNotEmpty) 'kondisi': kondisi,
      },
    );
    return _daftarBarang(data);
  }

  Future<ItemBarang> getById(int id) async {
    final data = await client.get('barang.php', query: {'id': '$id'});
    return ItemBarang.fromJson(_sebagaiMap(data));
  }

  Future<ItemBarang> create(
    ItemBarang barang, {
    String? gambarData,
    String? gambarNama,
  }) async {
    final data = await client.post(
      'barang.php',
      body: barang.toRequestBody(
        gambarData: gambarData,
        gambarNama: gambarNama,
      ),
    );
    return ItemBarang.fromJson(_sebagaiMap(data));
  }

  Future<ItemBarang> update(
    int id,
    ItemBarang barang, {
    String? gambarData,
    String? gambarNama,
  }) async {
    final data = await client.put(
      'barang.php',
      query: {'id': '$id'},
      body: barang.toRequestBody(
        gambarData: gambarData,
        gambarNama: gambarNama,
      ),
    );
    return ItemBarang.fromJson(_sebagaiMap(data));
  }

  Future<void> delete(int id) async {
    await client.delete('barang.php', query: {'id': '$id'});
  }

  /// Lokasi berasal dari tabel `locations` di database pusat, bukan dari
  /// tabel `lokasi` lokal yang ID-nya berbeda.
  Future<List<PilihanMaster>> getLokasi() async {
    final data = await client.get('lokasi.php');
    return _daftarMaster(data, 'nama_lokasi');
  }

  Future<List<PilihanMaster>> getLab() async {
    final data = await client.get('lab.php');
    return _daftarMaster(data, 'nama_lab');
  }

  List<ItemBarang> _daftarBarang(dynamic data) {
    if (data is! List) {
      throw const AppException('Format daftar barang dari server tidak valid.');
    }
    return data
        .map((item) => ItemBarang.fromJson(_sebagaiMap(item)))
        .toList();
  }

  List<PilihanMaster> _daftarMaster(dynamic data, String kunciNama) {
    if (data is! List) {
      throw const AppException('Format data master dari server tidak valid.');
    }
    return data.map((item) {
      final map = _sebagaiMap(item);
      return PilihanMaster(
        id: (map['id'] as num?)?.toInt() ?? 0,
        nama: (map[kunciNama] as String?) ?? '',
        keterangan: (map['keterangan'] as String?) ?? '',
      );
    }).where((item) => item.id > 0 && item.nama.isNotEmpty).toList();
  }

  Map<String, dynamic> _sebagaiMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, item) => MapEntry(key.toString(), item));
    }
    throw const AppException('Respons server tidak valid.');
  }
}
