import 'package:flutter/foundation.dart';
import 'package:inventaris_v_pbm/auth/auth_service.dart';
import 'package:inventaris_v_pbm/data/api_client.dart';
import 'package:inventaris_v_pbm/data/app_exception.dart';

export 'package:inventaris_v_pbm/data/app_exception.dart';

/// Status dibuat terpisah agar "permintaan baru" dan "pengajuan pengembalian"
/// tidak tercampur (di versi PHP keduanya memakai nilai `pending`).
enum StatusPinjam { menunggu, dipinjam, menungguKembali, selesai, ditolak }

const List<String> _bulan = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

String formatTanggal(DateTime d) => '${d.day} ${_bulan[d.month - 1]} ${d.year}';

class Peminjaman {
  const Peminjaman({
    required this.id,
    required this.userId,
    required this.peminjam,
    required this.npm,
    required this.barang,
    required this.jumlah,
    required this.keperluan,
    required this.tglPinjam,
    required this.batasKembali,
    this.status = StatusPinjam.menunggu,
    this.catatanAdmin = '',
    this.itemId = 0,
  });

  factory Peminjaman.fromJson(Map<String, dynamic> json) {
    return Peminjaman(
      id: _asInt(json['id']),
      userId: (json['user_id'] ?? '').toString(),
      peminjam: (json['peminjam'] ?? '').toString(),
      npm: (json['npm'] ?? '').toString(),
      itemId: _asInt(json['item_id']),
      barang: (json['barang'] ?? '').toString(),
      jumlah: _asInt(json['jumlah']),
      keperluan: (json['keperluan'] ?? '').toString(),
      tglPinjam: _parseDate(json['tanggal_pinjam']),
      batasKembali: _parseDate(json['tanggal_kembali']),
      status: _statusFromApi(json['status'] as String?),
      catatanAdmin: (json['catatan'] ?? '').toString(),
    );
  }

  final int id;
  final String userId;
  final String peminjam;
  final String npm;
  final int itemId;
  final String barang;
  final int jumlah;
  final String keperluan;
  final DateTime tglPinjam;
  final DateTime batasKembali;
  final StatusPinjam status;
  final String catatanAdmin;

  Peminjaman copyWith({StatusPinjam? status, String? catatanAdmin}) {
    return Peminjaman(
      id: id,
      userId: userId,
      peminjam: peminjam,
      npm: npm,
      itemId: itemId,
      barang: barang,
      jumlah: jumlah,
      keperluan: keperluan,
      tglPinjam: tglPinjam,
      batasKembali: batasKembali,
      status: status ?? this.status,
      catatanAdmin: catatanAdmin ?? this.catatanAdmin,
    );
  }

  static int _asInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static DateTime _parseDate(dynamic value) {
    final text = (value ?? '').toString();
    // Dukungan format "YYYY-MM-DD" dan "YYYY-MM-DD HH:MM:SS".
    final parsed = DateTime.tryParse(text);
    if (parsed != null) return DateTime(parsed.year, parsed.month, parsed.day);
    return DateTime.now();
  }

  static StatusPinjam _statusFromApi(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'menunggu':
      case 'pending':
        return StatusPinjam.menunggu;
      case 'dipinjam':
      case 'disetujui':
        return StatusPinjam.dipinjam;
      case 'menunggu_kembali':
      case 'menunggukembali':
        return StatusPinjam.menungguKembali;
      case 'selesai':
      case 'dikembalikan':
        return StatusPinjam.selesai;
      case 'ditolak':
        return StatusPinjam.ditolak;
      default:
        return StatusPinjam.menunggu;
    }
  }
}

enum JenisAktivitas { peminjaman, pengembalian }

/// Satu baris log aktivitas peminjaman/pengembalian.
class Aktivitas {
  const Aktivitas({
    required this.waktu,
    required this.pelaku,
    required this.teks,
    required this.jenis,
  });

  factory Aktivitas.fromJson(Map<String, dynamic> json) {
    final jenisRaw = (json['jenis'] ?? '').toString().toLowerCase();
    return Aktivitas(
      waktu:
          DateTime.tryParse((json['created_at'] ?? '').toString())?.toLocal() ??
              DateTime.now(),
      pelaku: (json['pelaku'] ?? 'Sistem').toString(),
      teks: (json['teks'] ?? json['aktivitas'] ?? '').toString(),
      jenis: jenisRaw == 'pengembalian'
          ? JenisAktivitas.pengembalian
          : JenisAktivitas.peminjaman,
    );
  }

  final DateTime waktu;
  final String pelaku;
  final String teks;
  final JenisAktivitas jenis;
}

String waktuRelatif(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'baru saja';
  if (d.inMinutes < 60) return '${d.inMinutes} menit lalu';
  if (d.inHours < 24) return '${d.inHours} jam lalu';
  return '${d.inDays} hari lalu';
}

/// Repository peminjaman berbasis API (simlab.db).
class PeminjamanRepository extends ChangeNotifier {
  PeminjamanRepository._();

  static final PeminjamanRepository instance = PeminjamanRepository._();

  final List<Peminjaman> _data = [];
  final List<Aktivitas> _log = [];
  bool _loading = false;
  String? _error;
  String? _errorAktivitas;

  List<Peminjaman> get semua => List.unmodifiable(_data);

  /// Log aktivitas, terbaru di urutan pertama.
  List<Aktivitas> get aktivitas => List.unmodifiable(_log);

  bool get isLoading => _loading;
  String? get error => _error;
  String? get errorAktivitas => _errorAktivitas;

  List<Peminjaman> milik(String userId) =>
      _data.where((e) => e.userId == userId).toList();

  Future<void> refresh() async {
    final role = AuthService.instance.currentUser?.role;
    if (role != null && role.isAdmin) {
      await Future.wait([fetchSemua(), fetchAktivitas()]);
    } else {
      await fetchSemua();
    }
  }

  Future<void> fetchSemua() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await ApiClient.instance.get(
        'peminjaman.php',
        query: {'action': 'list'},
      );
      final rows = _asMap(data)['peminjaman'];
      _data
        ..clear()
        ..addAll(_parsePeminjamanList(rows));
      _error = null;
    } on AppException catch (e) {
      _error = e.message;
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> fetchAktivitas() async {
    try {
      final data = await ApiClient.instance.get(
        'peminjaman.php',
        query: {'action': 'activity'},
      );
      final rows = _asMap(data)['aktivitas'];
      _log
        ..clear()
        ..addAll(_parseAktivitasList(rows));
      _errorAktivitas = null;
      notifyListeners();
    } on AppException catch (e) {
      _errorAktivitas = e.message;
      notifyListeners();
    }
  }

  /// Dipanggil dari Katalog saat mahasiswa mengajukan peminjaman.
  Future<void> ajukan({
    required int itemId,
    required int jumlah,
    required String keperluan,
    required DateTime tglPinjam,
    required DateTime batasKembali,
  }) async {
    final data = await ApiClient.instance.post(
      'peminjaman.php',
      query: {'action': 'create'},
      body: {
        'item_id': itemId,
        'jumlah': jumlah,
        'keperluan': keperluan,
        'tanggal_pinjam': _fmtDate(tglPinjam),
        'tanggal_kembali': _fmtDate(batasKembali),
      },
    );
    final item = Peminjaman.fromJson(_asMap(data));
    _data.removeWhere((e) => e.id == item.id);
    _data.insert(0, item);
    notifyListeners();
  }

  /// Hanya permintaan yang masih menunggu yang boleh dibatalkan.
  Future<void> batalkan(int id) async {
    await ApiClient.instance.post(
      'peminjaman.php',
      query: {'action': 'cancel', 'id': '$id'},
    );
    _data.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  Future<void> setujui(int id, {String catatan = ''}) async {
    await _aksi('approve', id, catatan: catatan);
  }

  Future<void> tolak(int id, {String catatan = ''}) async {
    await _aksi('reject', id, catatan: catatan);
  }

  Future<void> ajukanPengembalian(int id) async {
    await _aksi('request_return', id);
  }

  Future<void> selesaikanPengembalian(int id, {String catatan = ''}) async {
    await _aksi('approve_return', id, catatan: catatan);
  }

  Future<void> tolakPengembalian(int id, {String catatan = ''}) async {
    await _aksi('reject_return', id, catatan: catatan);
  }

  Future<void> _aksi(String action, int id, {String? catatan}) async {
    final data = await ApiClient.instance.post(
      'peminjaman.php',
      query: {'action': action, 'id': '$id'},
      body: {
        if (catatan != null) 'catatan': catatan,
      },
    );
    final updated = Peminjaman.fromJson(_asMap(data));
    final index = _data.indexWhere((e) => e.id == updated.id);
    if (index >= 0) {
      _data[index] = updated;
    } else {
      _data.insert(0, updated);
    }
    notifyListeners();
  }

  List<Peminjaman> _parsePeminjamanList(dynamic rows) {
    if (rows is! List) return const [];
    return rows
        .whereType<Map>()
        .map((row) => Peminjaman.fromJson(_asMap(row)))
        .toList();
  }

  List<Aktivitas> _parseAktivitasList(dynamic rows) {
    if (rows is! List) return const [];
    return rows
        .whereType<Map>()
        .map((row) => Aktivitas.fromJson(_asMap(row)))
        .toList();
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((key, item) => MapEntry(key.toString(), item));
    }
    throw const AppException('Respons server tidak valid.');
  }

  String _fmtDate(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    return '${d.year}-$m-$day';
  }
}
