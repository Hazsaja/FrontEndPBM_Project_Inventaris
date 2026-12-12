import 'package:flutter/material.dart';
import 'package:inventaris_v_pbm/data/app_exception.dart';
import 'package:inventaris_v_pbm/data/barang_api_service.dart';
import 'package:inventaris_v_pbm/data/barang_repository.dart';
import 'package:inventaris_v_pbm/data/kategori_api_service.dart';
import 'package:inventaris_v_pbm/model/barang_model.dart';
import 'package:inventaris_v_pbm/model/kategori_model.dart';
import 'package:inventaris_v_pbm/sidennavbar/customAppBar.dart';
import 'package:inventaris_v_pbm/sidennavbar/sidebar.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:convert';
import 'dart:typed_data';

// Halaman lain mengimpor ItemBarang/dataBarang dari file ini.
export 'package:inventaris_v_pbm/model/barang_model.dart' show ItemBarang, PilihanMaster;

const Color warnaUtama = Color(0xFF1E3A8A);
const Color warnaTulisan = Color(0xFF0F172A);
const Color warnaAbu = Color(0xFF64748B);
const Color warnaGaris = Color(0xFFE2E8F0);
const Color warnaLatar = Color(0xFFF1F5F9);

/// Sumber data barang adalah database pusat `simlab.db` (tabel `items`)
/// melalui [BarangRepository], bukan data dummy.
List<ItemBarang> get dataBarang => BarangRepository.instance.items;

/// Nama lokasi untuk dropdown/filter, diambil dari tabel `locations` pusat.
List<String> get daftarLokasi => BarangRepository.instance.namaLokasi;

const List<String> daftarKondisi = ['Baik', 'Rusak Ringan', 'Rusak Berat'];

class Lencana extends StatelessWidget {
  final String teks;
  final Color fg;
  final Color bg;

  const Lencana(this.teks, this.fg, this.bg, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        teks,
        style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w500),
      ),
    );
  }
}

class GambarBarang extends StatelessWidget {
  final String url;
  final Uint8List? bytes;
  final double lebar;
  final double tinggi;
  final double radius;
  final BoxFit fit;

  const GambarBarang({
    super.key,
    required this.url,
    this.bytes,
    required this.lebar,
    required this.tinggi,
    this.radius = 8,
    this.fit = BoxFit.contain,
  });

  Widget _ikon() {
    return Container(
      width: lebar,
      height: tinggi,
      color: warnaLatar,
      child: Icon(
        Icons.inventory_2_outlined,
        size: tinggi < 60 ? 20 : 52,
        color: const Color(0xFF94A3B8),
      ),
    );
  }

  Widget _isi() {
    if (bytes != null) {
      return Image.memory(
        bytes!,
        width: lebar,
        height: tinggi,
        fit: fit,
        errorBuilder: (context, error, stackTrace) => _ikon(),
      );
    }
    if (url.isEmpty) return _ikon();
    return Image.network(
      url,
      width: lebar,
      height: tinggi,
      fit: fit,
      // Di web, render lewat elemen <img> HTML agar tidak diblokir CORS
      // (file statis di api/uploads tidak mengirim header CORS).
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      errorBuilder: (context, error, stackTrace) => _ikon(),
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return SizedBox(
          width: lebar,
          height: tinggi,
          child: const Center(
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        width: lebar,
        height: tinggi,
        color: Colors.white,
        child: _isi(),
      ),
    );
  }
}

Lencana lencanaKondisi(String kondisi) {
  if (kondisi == 'Baik') {
    return const Lencana('Baik', Color(0xFF15803D), Color(0xFFDCFCE7));
  } else if (kondisi == 'Rusak Ringan') {
    return const Lencana('Rusak Ringan', Color(0xFFA16207), Color(0xFFFEF9C3));
  }
  return const Lencana('Rusak Berat', Color(0xFFB91C1C), Color(0xFFFEE2E2));
}

/// Status stok memakai aturan yang sama dengan `api/barang.php`:
/// habis bila stok <= 0, minimum bila stok <= stok minimum, selain itu aman.
Lencana lencanaStok(int stok, {int stokMinimum = 1}) {
  if (stok <= 0) {
    return const Lencana('Stok Habis', Color(0xFFB91C1C), Color(0xFFFEE2E2));
  } else if (stok <= stokMinimum) {
    return const Lencana('Stok Minimum', Color(0xFFC2410C), Color(0xFFFFEDD5));
  }
  return const Lencana('Aman', Color(0xFF15803D), Color(0xFFDCFCE7));
}

double progresStok(int stok, {int stokMinimum = 1}) {
  if (stok <= 0) return 0;
  if (stok <= stokMinimum) return 0.25;
  if (stok <= stokMinimum * 2) return 0.5;
  return 0.8;
}

InputDecoration dekorasi(String hint) {
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: warnaAbu, fontSize: 14),
    filled: true,
    fillColor: Colors.white,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: warnaGaris),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: warnaGaris),
    ),
  );
}

/// Menampilkan detail barang. Ketersediaan stok dimuat ulang dari API
/// (`GET barang.php?id=`) agar angka dipesan/dipinjam/tersedia real-time.
void showDetailBarang(BuildContext context, ItemBarang b) {
  showDialog(
    context: context,
    builder: (_) => DetailBarangDialog(barang: b),
  );
}

class DetailBarangDialog extends StatefulWidget {
  final ItemBarang barang;

  const DetailBarangDialog({super.key, required this.barang});

  @override
  State<DetailBarangDialog> createState() => _DetailBarangDialogState();
}

class _DetailBarangDialogState extends State<DetailBarangDialog> {
  late ItemBarang _barang = widget.barang;
  bool _memuat = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muatKetersediaan();
  }

  Future<void> _muatKetersediaan() async {
    try {
      final detail = await BarangApiService.instance.getById(widget.barang.id);
      if (!mounted) return;
      setState(() {
        _barang = detail;
        _memuat = false;
        _error = null;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _memuat = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _memuat = false;
        _error = 'Gagal memuat ketersediaan stok: $e';
      });
    }
  }

  Widget _sel(String label, String isi) {
    return SizedBox(
      width: 120,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: warnaAbu, fontSize: 12)),
          const SizedBox(height: 2),
          Text(isi, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int stokTersedia = _barang.tersedia ?? _barang.stok;
    final Lencana status =
        lencanaStok(stokTersedia, stokMinimum: _barang.stokMinimum);

    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('Detail Barang', style: TextStyle(fontSize: 20)),
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close, size: 20),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 16,
              runSpacing: 14,
              children: [
                _sel('Kode Barang', _barang.kode),
                _sel('Nama Barang', _barang.nama),
                _sel('Kategori', _barang.kategori),
                _sel('Lokasi', _barang.lokasi),
                if (_barang.lab.isNotEmpty) _sel('Laboratorium', _barang.lab),
                _sel('Stok Total', '${_barang.stok}'),
                _sel('Satuan', _barang.satuan),
                _sel('Kondisi', _barang.kondisi),
                _sel('Stok Minimum', '${_barang.stokMinimum}'),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Deskripsi',
                style: TextStyle(color: warnaAbu, fontSize: 12)),
            Text(_barang.deskripsi.isEmpty
                ? 'Tidak ada deskripsi'
                : _barang.deskripsi),
            const SizedBox(height: 16),
            const Text('Ketersediaan Stok',
                style: TextStyle(color: warnaAbu, fontSize: 12)),
            const SizedBox(height: 6),
            if (_memuat)
              const Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 8),
                  Text('Memuat data ketersediaan...'),
                ],
              )
            else if (_error != null)
              Text(
                'Data real-time tidak dapat dimuat: $_error',
                style: TextStyle(color: Colors.red.shade700, fontSize: 12),
              )
            else
              Wrap(
                spacing: 16,
                runSpacing: 14,
                children: [
                  _sel('Dipesan', '${_barang.dipesan ?? 0}'),
                  _sel('Dipinjam', '${_barang.dipinjam ?? 0}'),
                  _sel('Tersedia', '${_barang.tersedia ?? _barang.stok}'),
                ],
              ),
            const SizedBox(height: 12),
            const Text('Status Stok',
                style: TextStyle(color: warnaAbu, fontSize: 12)),
            const SizedBox(height: 6),
            status,
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value:
                    progresStok(stokTersedia, stokMinimum: _barang.stokMinimum),
                minHeight: 8,
                color: status.fg,
                backgroundColor: warnaGaris,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class KartuFilter extends StatelessWidget {
  final TextEditingController cari;
  final String? kategori;
  final String? lokasi;
  final String? kondisi;
  final List<String> kategoriOptions;
  final ValueChanged<String?> onKategori;
  final ValueChanged<String?> onLokasi;
  final ValueChanged<String?> onKondisi;
  final VoidCallback onFilter;
  final VoidCallback onReset;

  const KartuFilter({
    super.key,
    required this.cari,
    required this.kategori,
    required this.lokasi,
    required this.kondisi,
    required this.kategoriOptions,
    required this.onKategori,
    required this.onLokasi,
    required this.onKondisi,
    required this.onFilter,
    required this.onReset,
  });

  Widget _label(String teks, {double atas = 12}) {
    return Padding(
      padding: EdgeInsets.only(bottom: 6, top: atas),
      child: Text(
        teks,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _dropdown(String semua, String? nilai, List<String> opsi,
      ValueChanged<String?> onChanged) {
    return InputDecorator(
      decoration: dekorasi(''),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: nilai,
          isExpanded: true,
          isDense: true,
          items: [
            DropdownMenuItem<String>(value: null, child: Text(semua)),
            ...opsi.map(
              (o) => DropdownMenuItem<String>(value: o, child: Text(o)),
            ),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _kolom(String label, Widget isi) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label, atas: 0),
        isi,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final Widget fCari = _kolom(
      'Cari Barang',
      TextField(
        controller: cari,
        decoration: dekorasi('Nama atau kode barang'),
      ),
    );
    final Widget fKategori = _kolom(
      'Kategori',
      _dropdown('Semua Kategori', kategori, kategoriOptions, onKategori),
    );
    final Widget fLokasi = _kolom(
      'Lokasi',
      _dropdown('Semua Lokasi', lokasi, daftarLokasi, onLokasi),
    );
    final Widget fKondisi = _kolom(
      'Kondisi',
      _dropdown('Semua Kondisi', kondisi, daftarKondisi, onKondisi),
    );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: warnaGaris),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth >= 700) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: fCari),
                    const SizedBox(width: 16),
                    Expanded(child: fKategori),
                    const SizedBox(width: 16),
                    Expanded(child: fLokasi),
                    const SizedBox(width: 16),
                    Expanded(child: fKondisi),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  fCari,
                  const SizedBox(height: 12),
                  fKategori,
                  const SizedBox(height: 12),
                  fLokasi,
                  const SizedBox(height: 12),
                  fKondisi,
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: onFilter,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: warnaUtama,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Filter'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: onReset,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: warnaTulisan,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text('Reset'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class FormBarang extends StatefulWidget {
  final ItemBarang? barang;
  final KategoriApiService? kategoriApiService;

  const FormBarang({
    super.key,
    this.barang,
    this.kategoriApiService,
  });

  @override
  State<FormBarang> createState() => _FormBarangState();
}

class _FormBarangState extends State<FormBarang> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _kode;
  late TextEditingController _nama;
  late TextEditingController _stok;
  late TextEditingController _satuan;
  late TextEditingController _stokMinimum;
  late TextEditingController _deskripsi;
  String? _kategori;
  int? _kategoriId;
  List<Kategori> _kategoriOptions = [];
  bool _memuatKategori = true;
  String? _errorKategori;
  int? _lokasiId;
  List<PilihanMaster> _lokasiOptions = [];
  int? _labId;
  List<PilihanMaster> _labOptions = [];
  String _kondisi = 'Baik';
  String _linkLama = '';
  Uint8List? _bytes;
  String _namaFile = '';
  String? _errorSimpan;
  bool _menyimpan = false;

  @override
  void initState() {
    super.initState();
    final b = widget.barang;
    _kode = TextEditingController(text: b?.kode ?? '');
    _nama = TextEditingController(text: b?.nama ?? '');
    _stok = TextEditingController(text: b == null ? '' : '${b.stok}');
    _satuan = TextEditingController(text: b?.satuan ?? 'unit');
    _stokMinimum = TextEditingController(text: '${b?.stokMinimum ?? 1}');
    _deskripsi = TextEditingController(text: b?.deskripsi ?? '');
    _kategori = b?.kategori;
    _kategoriId = b?.kategoriId;
    final repoMaster = BarangRepository.instance;
    _lokasiOptions = repoMaster.lokasi;
    _labOptions = repoMaster.lab;
    _lokasiId = b?.lokasiId ?? _cariIdMaster(_lokasiOptions, b?.lokasi);
    _labId = b?.labId ?? _cariIdMaster(_labOptions, b?.lab);
    _kondisi = b?.kondisi ?? 'Baik';
    _linkLama = b?.gambar ?? '';
    _bytes = b?.gambarBytes;
    _muatKategori();
  }

  int? _cariIdMaster(List<PilihanMaster> opsi, String? nama) {
    if (nama == null) return null;
    for (final item in opsi) {
      if (item.nama == nama) return item.id;
    }
    return null;
  }

  String? _labelMaster(List<PilihanMaster> opsi, int? id) {
    if (id == null) return null;
    for (final item in opsi) {
      if (item.id == id) return item.nama;
    }
    return null;
  }

  Future<void> _muatKategori() async {
    try {
      final categories =
          await (widget.kategoriApiService ?? KategoriApiService.instance)
              .getAll();
      if (!mounted) return;
      final matchedCategory = categories
              .where((category) => category.id == _kategoriId)
              .firstOrNull ??
          categories
              .where((category) => category.nama == _kategori)
              .firstOrNull;
      setState(() {
        _kategoriOptions = categories;
        _kategoriId = matchedCategory?.id;
        _kategori = matchedCategory?.nama ?? _kategori;
        _memuatKategori = false;
        _errorKategori = null;
      });
    } on KategoriApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _memuatKategori = false;
        _errorKategori = error.message;
      });
    }
  }

  @override
  void dispose() {
    _kode.dispose();
    _nama.dispose();
    _stok.dispose();
    _satuan.dispose();
    _stokMinimum.dispose();
    _deskripsi.dispose();
    super.dispose();
  }

  Future<void> _pilihFile() async {
    final hasil = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (hasil != null && hasil.files.single.bytes != null) {
      setState(() {
        _bytes = hasil.files.single.bytes;
        _namaFile = hasil.files.single.name;
      });
    }
  }

  Widget _field(String label, Widget isi) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          isi,
        ],
      ),
    );
  }

  Widget _dua(Widget a, Widget b) {
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < 460) {
          return Column(children: [a, b]);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: a),
            const SizedBox(width: 20),
            Expanded(child: b),
          ],
        );
      },
    );
  }

  String? _wajib(String? v) {
    if (v == null || v.trim().isEmpty) return 'Wajib diisi';
    return null;
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;

    final selectedCategory = _kategoriOptions
        .where((category) => category.id == _kategoriId)
        .firstOrNull;
    if (selectedCategory == null) {
      setState(() => _errorSimpan = 'Pilih kategori yang tersedia dari server.');
      return;
    }
    final String? lokasiLabel = _labelMaster(_lokasiOptions, _lokasiId);
    final String? labLabel = _labelMaster(_labOptions, _labId);
    if (lokasiLabel == null || labLabel == null) {
      setState(() => _errorSimpan = 'Pilih lokasi dan laboratorium dari server.');
      return;
    }

    final barang = ItemBarang(
      id: widget.barang?.id ?? 0,
      kode: _kode.text.trim(),
      nama: _nama.text.trim(),
      kategori: selectedCategory.nama,
      kategoriId: selectedCategory.id,
      lokasi: lokasiLabel,
      lokasiId: _lokasiId,
      lab: labLabel,
      labId: _labId,
      stok: int.tryParse(_stok.text) ?? 0,
      satuan: _satuan.text.trim().isEmpty ? 'unit' : _satuan.text.trim(),
      kondisi: _kondisi,
      stokMinimum: int.tryParse(_stokMinimum.text) ?? 1,
      deskripsi: _deskripsi.text.trim(),
      gambar: _linkLama,
      gambarUrl: widget.barang?.gambarUrl,
      gambarBytes: _bytes,
    );

    setState(() {
      _menyimpan = true;
      _errorSimpan = null;
    });

    try {
      final String? gambarData =
          _bytes == null ? null : base64Encode(_bytes!);
      final String? gambarNama = _bytes == null
          ? null
          : (_namaFile.isEmpty ? 'gambar.png' : _namaFile);
      final repo = BarangRepository.instance;
      final hasil = widget.barang == null
          ? await repo.tambah(
              barang,
              gambarData: gambarData,
              gambarNama: gambarNama,
            )
          : await repo.ubah(
              widget.barang!.id,
              barang,
              gambarData: gambarData,
              gambarNama: gambarNama,
            );
      if (mounted) Navigator.pop(context, hasil);
    } on AppException catch (e) {
      if (mounted) setState(() => _errorSimpan = e.message);
    } catch (e) {
      if (mounted) setState(() => _errorSimpan = 'Gagal menyimpan: $e');
    } finally {
      if (mounted) setState(() => _menyimpan = false);
    }
  }

  Widget _uploadGambar() {
    final bool adaGambar = _bytes != null || _linkLama.isNotEmpty;
    return InkWell(
      onTap: _pilihFile,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: warnaGaris),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFEFEFEF),
                border: Border.all(color: const Color(0xFF767676)),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'Choose File',
                style: TextStyle(fontSize: 13, color: warnaTulisan),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _namaFile.isNotEmpty
                    ? _namaFile
                    : (adaGambar ? 'Gambar saat ini' : 'No file chosen'),
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, color: warnaTulisan),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool edit = widget.barang != null;
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 12, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    edit ? 'Edit Barang' : 'Tambah Barang Baru',
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w600),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 20),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: warnaGaris),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      _dua(
                        _field(
                          'Kode Barang',
                          TextFormField(
                            controller: _kode,
                            decoration: dekorasi('BRG-001'),
                            validator: _wajib,
                          ),
                        ),
                        _field(
                          'Nama Barang',
                          TextFormField(
                            controller: _nama,
                            decoration: dekorasi('Nama Barang'),
                            validator: _wajib,
                          ),
                        ),
                      ),
                      _dua(
                        _field(
                          'Kategori',
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              DropdownButtonFormField<int>(
                                key: ValueKey(
                                    'kategori-options-${_kategoriOptions.length}'),
                                initialValue: _kategoriId,
                                isExpanded: true,
                                decoration: dekorasi(''),
                                items: _kategoriOptions
                                    .where((category) => category.id != null)
                                    .map((category) => DropdownMenuItem<int>(
                                          value: category.id,
                                          child: Text(category.nama),
                                        ))
                                    .toList(),
                                onChanged: _memuatKategori
                                    ? null
                                    : (id) {
                                        setState(() {
                                          _kategoriId = id;
                                          _kategori = _kategoriOptions
                                              .where((category) =>
                                                  category.id == id)
                                              .firstOrNull
                                              ?.nama;
                                        });
                                      },
                                validator: (value) => value == null
                                    ? 'Pilih kategori dari server'
                                    : null,
                              ),
                              if (_memuatKategori)
                                const Padding(
                                  padding: EdgeInsets.only(top: 6),
                                  child: LinearProgressIndicator(),
                                ),
                              if (_errorKategori != null)
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _errorKategori!,
                                        style: TextStyle(
                                          color: Colors.red.shade700,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Muat ulang kategori',
                                      onPressed: _muatKategori,
                                      icon: const Icon(Icons.refresh),
                                    ),
                                  ],
                                ),
                              if (!_memuatKategori &&
                                  _errorKategori == null &&
                                  _kategoriId == null &&
                                  _kategori != null)
                                const Padding(
                                  padding: EdgeInsets.only(top: 6),
                                  child: Text(
                                    'Kategori lama tidak ditemukan di API. Pilih kategori yang tersedia.',
                                    style: TextStyle(
                                      color: Colors.deepOrange,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        _field(
                          'Lokasi',
                          DropdownButtonFormField<int>(
                            initialValue: _lokasiId,
                            isExpanded: true,
                            decoration: dekorasi(''),
                            items: _lokasiOptions
                                .map(
                                  (o) => DropdownMenuItem<int>(
                                    value: o.id,
                                    child: Text(o.nama),
                                  ),
                                )
                                .toList(),
                            onChanged: (id) =>
                                setState(() => _lokasiId = id),
                            validator: (v) =>
                                v == null ? 'Pilih lokasi dari server' : null,
                          ),
                        ),
                      ),
                      _dua(
                        _field(
                          'Laboratorium',
                          DropdownButtonFormField<int>(
                            initialValue: _labId,
                            isExpanded: true,
                            decoration: dekorasi(''),
                            items: _labOptions
                                .map(
                                  (o) => DropdownMenuItem<int>(
                                    value: o.id,
                                    child: Text(o.nama),
                                  ),
                                )
                                .toList(),
                            onChanged: (id) => setState(() => _labId = id),
                            validator: (v) => v == null
                                ? 'Pilih laboratorium dari server'
                                : null,
                          ),
                        ),
                        _field(
                          'Stok',
                          TextFormField(
                            controller: _stok,
                            keyboardType: TextInputType.number,
                            decoration: dekorasi('0'),
                            validator: (v) {
                              final n = int.tryParse(v ?? '');
                              if (n == null || n < 0) {
                                return 'Isi angka 0 atau lebih';
                              }
                              return null;
                            },
                          ),
                        ),
                      ),
                      _dua(
                        _field(
                          'Satuan',
                          TextFormField(
                            controller: _satuan,
                            decoration: dekorasi('unit, buah, set...'),
                            validator: _wajib,
                          ),
                        ),
                        _field(
                          'Stok Minimum',
                          TextFormField(
                            controller: _stokMinimum,
                            keyboardType: TextInputType.number,
                            decoration: dekorasi('1'),
                            validator: (v) {
                              final n = int.tryParse(v ?? '');
                              if (n == null || n < 0) {
                                return 'Isi angka 0 atau lebih';
                              }
                              return null;
                            },
                          ),
                        ),
                      ),
                      _dua(
                        _field(
                          'Kondisi',
                          DropdownButtonFormField<String>(
                            initialValue: _kondisi,
                            isExpanded: true,
                            decoration: dekorasi(''),
                            items: daftarKondisi
                                .map((o) => DropdownMenuItem<String>(
                                    value: o, child: Text(o)))
                                .toList(),
                            onChanged: (v) =>
                                setState(() => _kondisi = v ?? 'Baik'),
                          ),
                        ),
                        _field('Upload Gambar', _uploadGambar()),
                      ),
                      _field(
                        'Keterangan',
                        TextFormField(
                          controller: _deskripsi,
                          maxLines: 4,
                          decoration: dekorasi('Keterangan tambahan...'),
                        ),
                      ),
                      if (_errorSimpan != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            _errorSimpan!,
                            style: TextStyle(color: Colors.red.shade700),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(height: 1, color: warnaGaris),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: warnaTulisan,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 14),
                    ),
                    child: const Text('Batal'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _menyimpan ? null : _simpan,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: warnaUtama,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 24, vertical: 14),
                    ),
                    child: Text(_menyimpan ? 'Menyimpan...' : 'Simpan'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Barang extends StatefulWidget {
  const Barang({super.key});

  @override
  State<Barang> createState() => _BarangState();
}

class _BarangState extends State<Barang> {
  final TextEditingController _cari = TextEditingController();
  final BarangApiService _api = BarangApiService.instance;
  List<Kategori> _kategoriOptions = [];
  List<ItemBarang> _daftarTampil = <ItemBarang>[];
  String? _kategori;
  String? _lokasi;
  String? _kondisi;
  bool _memuat = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _daftarTampil = dataBarang;
    _error = BarangRepository.instance.error;
    _muatKategoriFilter();
  }

  Future<void> _muatKategoriFilter() async {
    try {
      final categories = await KategoriApiService.instance.getAll();
      if (mounted) setState(() => _kategoriOptions = categories);
    } on KategoriApiException {
      // FormBarang presents the API error when a category is required.
    }
  }

  @override
  void dispose() {
    _cari.dispose();
    super.dispose();
  }

  /// Filter dijalankan di server memakai ID database pusat.
  List<ItemBarang> get _hasil => _daftarTampil;

  int? _cariIdKategori(String? nama) {
    if (nama == null) return null;
    for (final item in _kategoriOptions) {
      if (item.nama == nama) return item.id;
    }
    return null;
  }

  int? _cariIdLokasi(String? nama) {
    if (nama == null) return null;
    for (final item in BarangRepository.instance.lokasi) {
      if (item.nama == nama) return item.id;
    }
    return null;
  }

  Future<void> _terapkanFilter() async {
    final fCari = _cari.text.trim();
    final fKategori = _kategori;
    final fLokasi = _lokasi;
    final fKondisi = _kondisi;

    setState(() {
      _memuat = true;
      _error = null;
    });

    try {
      final hasil = await _api.getAll(
        q: fCari,
        kategoriId: _cariIdKategori(fKategori),
        lokasiId: _cariIdLokasi(fLokasi),
        kondisi: fKondisi?.toLowerCase(),
      );
      if (mounted) setState(() => _daftarTampil = hasil);
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Gagal memfilter barang: $e');
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  void _resetFilter() {
    setState(() {
      _cari.clear();
      _kategori = null;
      _lokasi = null;
      _kondisi = null;
      _daftarTampil = dataBarang;
      _error = null;
    });
  }

  bool get _adaFilter =>
      _cari.text.trim().isNotEmpty ||
      _kategori != null ||
      _lokasi != null ||
      _kondisi != null;

  /// Muat ulang daftar setelah CRUD tanpa membuang filter yang sedang aktif.
  Future<void> _segarkanDaftar() async {
    if (_adaFilter) {
      await _terapkanFilter();
      return;
    }
    if (!mounted) return;
    setState(() {
      _daftarTampil = dataBarang;
      _error = null;
    });
  }

  void _pesan(String teks) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));
  }

  Future<void> _tambah() async {
    final ItemBarang? hasil = await showDialog<ItemBarang>(
      context: context,
      builder: (_) => const FormBarang(),
    );
    if (hasil != null && mounted) {
      await _segarkanDaftar();
      _pesan('Barang berhasil ditambahkan');
    }
  }

  Future<void> _edit(ItemBarang lama) async {
    final ItemBarang? hasil = await showDialog<ItemBarang>(
      context: context,
      builder: (_) => FormBarang(barang: lama),
    );
    if (hasil != null && mounted) {
      await _segarkanDaftar();
      _pesan('Barang berhasil diperbarui');
    }
  }

  void _konfirmasiHapus(ItemBarang b) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text('Konfirmasi Hapus', style: TextStyle(fontSize: 20)),
        content: Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Apakah Anda yakin ingin menghapus barang '),
              TextSpan(
                text: b.nama,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const TextSpan(text: ' ? Tindakan ini tidak dapat dibatalkan.'),
            ],
          ),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await BarangRepository.instance.hapus(b.id);
                if (!mounted) return;
                await _segarkanDaftar();
                _pesan('Barang berhasil dihapus');
              } on AppException catch (e) {
                if (mounted) _pesan(e.message);
              } catch (e) {
                if (mounted) _pesan('Gagal menghapus barang: $e');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
  }

  DataRow _baris(ItemBarang b) {
    return DataRow(
      cells: [
        DataCell(
          Text(b.kode, style: const TextStyle(fontWeight: FontWeight.w500)),
        ),
        DataCell(
          Row(
            children: [
              GambarBarang(
                url: b.gambarUrl ?? '',
                bytes: b.gambarBytes,
                lebar: 44,
                tinggi: 44,
                radius: 8,
              ),
              const SizedBox(width: 10),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(b.nama,
                      style: const TextStyle(fontWeight: FontWeight.w500)),
                  Text(b.lab,
                      style: const TextStyle(fontSize: 11, color: warnaAbu)),
                ],
              ),
            ],
          ),
        ),
        DataCell(Text(b.kategori)),
        DataCell(Text(b.lokasi)),
        DataCell(
          Text('${b.stok}',
              style: const TextStyle(fontWeight: FontWeight.bold)),
        ),
        DataCell(Text(b.satuan.isEmpty ? 'unit' : b.satuan)),
        DataCell(lencanaKondisi(b.kondisi)),
        DataCell(lencanaStok(b.stok, stokMinimum: b.stokMinimum)),
        DataCell(
          Row(
            children: [
              IconButton(
                onPressed: () => showDetailBarang(context, b),
                icon: const Icon(Icons.visibility_outlined, size: 18),
                color: const Color(0xFF2563EB),
              ),
              IconButton(
                onPressed: () => _edit(b),
                icon: const Icon(Icons.edit_outlined, size: 18),
                color: const Color(0xFF16A34A),
              ),
              IconButton(
                onPressed: () => _konfirmasiHapus(b),
                icon: const Icon(Icons.delete_outline, size: 18),
                color: const Color(0xFFDC2626),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Tampilan kartu untuk layar HP (lebar < 700).
  Widget _kartuBarang(BuildContext context, ItemBarang b) {
    final String satuan = b.satuan.isEmpty ? 'unit' : b.satuan;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: warnaGaris),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: GambarBarang(
              url: b.gambarUrl ?? '',
              bytes: b.gambarBytes,
              lebar: 96,
              tinggi: 96,
              radius: 10,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  b.kode,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600),
                ),
              ),
              lencanaStok(b.stok, stokMinimum: b.stokMinimum),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            b.nama,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: warnaTulisan,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            [b.kategori, b.lab].where((e) => e.isNotEmpty).join(' · '),
            style: const TextStyle(fontSize: 12, color: warnaAbu),
          ),
          const SizedBox(height: 6),
          Text(
            'Stok ${b.stok} $satuan · ${b.kondisi}',
            style: const TextStyle(fontSize: 12, color: warnaTulisan),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => showDetailBarang(context, b),
                  child: const Text('Detail'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _edit(b),
                  child: const Text('Edit'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _konfirmasiHapus(b),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Hapus'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<ItemBarang> hasil = _hasil;

    return Scaffold(
      backgroundColor: warnaLatar,
      appBar: CustomAppBar(),
      drawer: MyDrawer(currentroute: 'barang.dart'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Data Barang Laboratorium',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                    color: warnaTulisan,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Kelola seluruh inventaris barang laboratorium',
                  style: TextStyle(fontSize: 13, color: warnaAbu),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _tambah,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Tambah Barang'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: warnaUtama,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            const SizedBox(height: 16),
            KartuFilter(
              cari: _cari,
              kategori: _kategori,
              lokasi: _lokasi,
              kondisi: _kondisi,
              kategoriOptions: _kategoriOptions.map((category) => category.nama).toList(),
              onKategori: (v) => setState(() => _kategori = v),
              onLokasi: (v) => setState(() => _lokasi = v),
              onKondisi: (v) => setState(() => _kondisi = v),
              onFilter: _terapkanFilter,
              onReset: _resetFilter,
            ),
            const SizedBox(height: 16),
            if (_error != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  border: Border.all(color: Colors.red.shade200),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _error!,
                        style: TextStyle(color: Colors.red.shade700),
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        await BarangRepository.instance.load();
                        if (mounted) {
                          setState(() => _daftarTampil = dataBarang);
                        }
                      },
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            if (_memuat) const LinearProgressIndicator(minHeight: 3),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: warnaGaris),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Daftar Barang',
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 4),
                        Text.rich(
                          TextSpan(
                            style:
                                const TextStyle(fontSize: 13, color: warnaAbu),
                            children: [
                              const TextSpan(text: 'Total: '),
                              TextSpan(
                                text: '${hasil.length}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              const TextSpan(text: ' Barang'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: warnaGaris),
                  if (hasil.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(
                        child: Column(
                          children: [
                            Icon(Icons.search_off,
                                size: 48, color: Color(0xFF94A3B8)),
                            SizedBox(height: 8),
                            Text('Tidak ada data barang ditemukan.',
                                style: TextStyle(color: warnaAbu)),
                          ],
                        ),
                      ),
                    )
                  else
                    LayoutBuilder(
                      builder: (context, c) {
                        if (c.maxWidth >= 700) {
                          return SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              dataRowMinHeight: 64,
                              dataRowMaxHeight: 72,
                              columnSpacing: 24,
                              columns: const [
                                DataColumn(label: Text('Kode')),
                                DataColumn(label: Text('Nama Barang')),
                                DataColumn(label: Text('Kategori')),
                                DataColumn(label: Text('Lokasi')),
                                DataColumn(label: Text('Stok')),
                                DataColumn(label: Text('Satuan')),
                                DataColumn(label: Text('Kondisi')),
                                DataColumn(label: Text('Status')),
                                DataColumn(label: Text('Aksi')),
                              ],
                              rows: hasil.map(_baris).toList(),
                            ),
                          );
                        }
                        return Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: hasil
                                .map((b) => _kartuBarang(context, b))
                                .toList(),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
