import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:inventaris_v_pbm/data/app_exception.dart';
import 'package:inventaris_v_pbm/data/barang_repository.dart';
import 'package:inventaris_v_pbm/model/barang_model.dart';
import 'package:inventaris_v_pbm/sidennavbar/customAppBar.dart';
import 'package:inventaris_v_pbm/sidennavbar/sidebar.dart';

export 'package:inventaris_v_pbm/model/barang_model.dart' show ItemBarang;

const Color warnaUtama = Color(0xFF1E3A8A);
const Color warnaTulisan = Color(0xFF0F172A);
const Color warnaAbu = Color(0xFF64748B);
const Color warnaGaris = Color(0xFFE2E8F0);
const Color warnaLatar = Color(0xFFF1F5F9);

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

Lencana lencanaStok(int stok) {
  if (stok <= 0) {
    return const Lencana('Stok Habis', Color(0xFFB91C1C), Color(0xFFFEE2E2));
  } else if (stok <= 5) {
    return const Lencana('Stok Minimum', Color(0xFFC2410C), Color(0xFFFFEDD5));
  } else if (stok <= 10) {
    return const Lencana('Hampir Habis', Color(0xFFA16207), Color(0xFFFEF9C3));
  }
  return const Lencana('Aman', Color(0xFF15803D), Color(0xFFDCFCE7));
}

double progresStok(int stok) {
  if (stok <= 0) return 0;
  if (stok <= 5) return 0.2;
  if (stok <= 10) return 0.45;
  return 0.7;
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

void showDetailBarang(BuildContext context, ItemBarang b) {
  final Lencana status = lencanaStok(b.stok);

  Widget sel(String label, String isi) {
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

  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text('Detail Barang', style: TextStyle(fontSize: 20)),
          IconButton(
            onPressed: () => Navigator.pop(ctx),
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
                sel('Kode Barang', b.kode),
                sel('Nama Barang', b.nama),
                sel('Kategori', b.kategori),
                sel('Lokasi', b.lokasi),
                sel('Stok', '${b.stok}'),
                sel('Kondisi', b.kondisi),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Deskripsi',
                style: TextStyle(color: warnaAbu, fontSize: 12)),
            Text(b.deskripsi.isEmpty ? 'Tidak ada deskripsi' : b.deskripsi),
            const SizedBox(height: 16),
            const Text('Status Stok',
                style: TextStyle(color: warnaAbu, fontSize: 12)),
            const SizedBox(height: 6),
            status,
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progresStok(b.stok),
                minHeight: 8,
                color: status.fg,
                backgroundColor: warnaGaris,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class KartuFilter extends StatelessWidget {
  final TextEditingController cari;
  final String? kategori;
  final String? lokasi;
  final String? kondisi;
  final ValueChanged<String?> onKategori;
  final ValueChanged<String?> onLokasi;
  final ValueChanged<String?> onKondisi;
  final VoidCallback onFilter;
  final VoidCallback onReset;

  /// Opsi tambahan; bila null memakai daftar bawaan halaman Barang.
  final List<String>? opsiKategori;
  final List<String>? opsiLokasi;

  const KartuFilter({
    super.key,
    required this.cari,
    required this.kategori,
    required this.lokasi,
    required this.kondisi,
    required this.onKategori,
    required this.onLokasi,
    required this.onKondisi,
    required this.onFilter,
    required this.onReset,
    this.opsiKategori,
    this.opsiLokasi,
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
    final String? aman = (nilai != null && opsi.contains(nilai)) ? nilai : null;
    return InputDecorator(
      decoration: dekorasi(''),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: aman,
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
      _dropdown(
          'Semua Kategori', kategori, opsiKategori ?? const <String>[], onKategori),
    );
    final Widget fLokasi = _kolom(
      'Lokasi',
      _dropdown('Semua Lokasi', lokasi, opsiLokasi ?? const <String>[], onLokasi),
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
              ElevatedButton(
                onPressed: onFilter,
                style: ElevatedButton.styleFrom(
                  backgroundColor: warnaUtama,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                ),
                child: const Text('Filter'),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: onReset,
                style: OutlinedButton.styleFrom(
                  foregroundColor: warnaTulisan,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                ),
                child: const Text('Reset'),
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

  const FormBarang({super.key, this.barang});

  @override
  State<FormBarang> createState() => _FormBarangState();
}

class _FormBarangState extends State<FormBarang> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _kode;
  late TextEditingController _nama;
  late TextEditingController _stok;
  late TextEditingController _satuan;
  late TextEditingController _deskripsi;
  int? _kategoriId;
  int? _lokasiId;
  int? _labId;
  String _kondisi = 'Baik';
  String _linkLama = '';
  Uint8List? _bytes;
  String _namaFile = '';
  bool _menyimpan = false;
  String? _errorSimpan;

  @override
  void initState() {
    super.initState();
    final b = widget.barang;
    _kode = TextEditingController(text: b?.kode ?? '');
    _nama = TextEditingController(text: b?.nama ?? '');
    _stok = TextEditingController(text: b == null ? '' : '${b.stok}');
    _satuan = TextEditingController(text: b?.satuan ?? 'unit');
    _deskripsi = TextEditingController(text: b?.deskripsi ?? '');
    _kategoriId = (b?.kategoriId ?? 0) > 0 ? b!.kategoriId : null;
    _lokasiId = (b?.lokasiId ?? 0) > 0 ? b!.lokasiId : null;
    _labId = b?.labId;
    _kondisi = b?.kondisi ?? 'Baik';
    _linkLama = b?.gambar ?? '';
    _bytes = b?.gambarBytes;
    if (BarangRepository.instance.kategori.isEmpty) {
      Future.microtask(BarangRepository.instance.fetch);
    }
  }

  @override
  void dispose() {
    _kode.dispose();
    _nama.dispose();
    _stok.dispose();
    _satuan.dispose();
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

  Widget _dropdownId(int? nilai, List<BarangOption> opsi, String pesan,
      ValueChanged<int?> onChanged) {
    return DropdownButtonFormField<int>(
      value: nilai,
      isExpanded: true,
      decoration: dekorasi(''),
      items: opsi
          .map((o) => DropdownMenuItem<int>(value: o.id, child: Text(o.nama)))
          .toList(),
      onChanged: onChanged,
      validator: (v) => v == null ? pesan : null,
    );
  }

  String? _wajib(String? v) {
    if (v == null || v.trim().isEmpty) return 'Wajib diisi';
    return null;
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _menyimpan = true;
      _errorSimpan = null;
    });

    final repo = BarangRepository.instance;
    final barang = ItemBarang(
      id: widget.barang?.id ?? 0,
      kode: _kode.text.trim(),
      nama: _nama.text.trim(),
      kategori: repo.namaKategoriDari(_kategoriId!),
      kategoriId: _kategoriId!,
      lokasi: repo.namaLokasiDari(_lokasiId!),
      lokasiId: _lokasiId!,
      lab: repo.namaLabDari(_labId),
      labId: _labId,
      stok: int.parse(_stok.text.trim()),
      satuan: _satuan.text.trim().isEmpty ? 'unit' : _satuan.text.trim(),
      kondisi: _kondisi,
      stokMinimum: widget.barang?.stokMinimum ?? 1,
      deskripsi: _deskripsi.text.trim(),
      gambar: _linkLama,
      gambarBytes: _bytes,
    );

    try {
      if (widget.barang == null) {
        await repo.tambah(barang);
      } else {
        await repo.ubah(barang);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _menyimpan = false;
        _errorSimpan = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _menyimpan = false;
        _errorSimpan = 'Gagal menyimpan barang: $e';
      });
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
                child: ListenableBuilder(
                  listenable: BarangRepository.instance,
                  builder: (context, _) {
                    final repo = BarangRepository.instance;
                    return Form(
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
                              _dropdownId(
                                  _kategoriId, repo.kategori, 'Pilih kategori',
                                  (v) => setState(() => _kategoriId = v)),
                            ),
                            _field(
                              'Lokasi',
                              _dropdownId(
                                  _lokasiId, repo.lokasi, 'Pilih lokasi',
                                  (v) => setState(() => _lokasiId = v)),
                            ),
                          ),
                          _dua(
                            _field(
                              'Laboratorium',
                              _dropdownId(
                                  _labId, repo.lab, 'Pilih laboratorium',
                                  (v) => setState(() => _labId = v)),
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
                                decoration: dekorasi('unit'),
                                validator: _wajib,
                              ),
                            ),
                            _field(
                              'Kondisi',
                              DropdownButtonFormField<String>(
                                value: _kondisi,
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
                          ),
                          _field('Upload Gambar', _uploadGambar()),
                          _field(
                            'Keterangan',
                            TextFormField(
                              controller: _deskripsi,
                              maxLines: 4,
                              decoration: dekorasi('Keterangan tambahan...'),
                            ),
                          ),
                          if (_errorSimpan != null)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFEE2E2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                _errorSimpan!,
                                style: const TextStyle(
                                    fontSize: 12.5, color: Color(0xFFB91C1C)),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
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
                    child: _menyimpan
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Simpan'),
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
  final BarangRepository _repo = BarangRepository.instance;
  final TextEditingController _cari = TextEditingController();
  String? _kategori;
  String? _lokasi;
  String? _kondisi;

  String _fCari = '';
  String? _fKategori;
  String? _fLokasi;
  String? _fKondisi;

  @override
  void initState() {
    super.initState();
    _repo.addListener(_onRepoChanged);
    Future.microtask(_repo.fetch);
  }

  void _onRepoChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _repo.removeListener(_onRepoChanged);
    _cari.dispose();
    super.dispose();
  }

  List<ItemBarang> get _hasil {
    final String q = _fCari.toLowerCase();
    return _repo.semua.where((b) {
      final cocokCari = q.isEmpty ||
          b.nama.toLowerCase().contains(q) ||
          b.kode.toLowerCase().contains(q);
      final cocokKategori = _fKategori == null || b.kategori == _fKategori;
      final cocokLokasi = _fLokasi == null || b.lokasi == _fLokasi;
      final cocokKondisi = _fKondisi == null || b.kondisi == _fKondisi;
      return cocokCari && cocokKategori && cocokLokasi && cocokKondisi;
    }).toList();
  }

  void _terapkanFilter() {
    setState(() {
      _fCari = _cari.text.trim();
      _fKategori = _kategori;
      _fLokasi = _lokasi;
      _fKondisi = _kondisi;
    });
  }

  void _resetFilter() {
    setState(() {
      _cari.clear();
      _kategori = null;
      _lokasi = null;
      _kondisi = null;
      _fCari = '';
      _fKategori = null;
      _fLokasi = null;
      _fKondisi = null;
    });
  }

  void _pesan(String teks) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(teks)));
  }

  Future<void> _tambah() async {
    final bool? tersimpan = await showDialog<bool>(
      context: context,
      builder: (_) => const FormBarang(),
    );
    if (tersimpan == true && mounted) {
      _pesan('Barang berhasil ditambahkan');
    }
  }

  Future<void> _edit(ItemBarang lama) async {
    final bool? tersimpan = await showDialog<bool>(
      context: context,
      builder: (_) => FormBarang(barang: lama),
    );
    if (tersimpan == true && mounted) {
      _pesan('Barang berhasil diperbarui');
    }
  }

  Future<void> _hapus(ItemBarang b) async {
    try {
      await _repo.hapus(b.id);
      if (!mounted) return;
      _pesan('Barang berhasil dihapus');
    } on AppException catch (e) {
      if (!mounted) return;
      _pesan(e.message);
    } catch (e) {
      if (!mounted) return;
      _pesan('Gagal menghapus barang: $e');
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
            onPressed: () {
              Navigator.pop(ctx);
              _hapus(b);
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
                url: b.gambar,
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
        DataCell(Text(b.satuan)),
        DataCell(lencanaKondisi(b.kondisi)),
        DataCell(lencanaStok(b.stok)),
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

  @override
  Widget build(BuildContext context) {
    final List<ItemBarang> hasil = _hasil;
    final bool memuat = _repo.isLoading && _repo.semua.isEmpty;
    final String? error = _repo.error;

    return Scaffold(
      backgroundColor: warnaLatar,
      appBar: CustomAppBar(),
      drawer: MyDrawer(currentroute: 'barang.dart'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(
                  child: Column(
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
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _tambah,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Tambah Barang'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: warnaUtama,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 14),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            KartuFilter(
              cari: _cari,
              kategori: _kategori,
              lokasi: _lokasi,
              kondisi: _kondisi,
              opsiKategori: _repo.namaKategori,
              opsiLokasi: _repo.namaLokasi,
              onKategori: (v) => setState(() => _kategori = v),
              onLokasi: (v) => setState(() => _lokasi = v),
              onKondisi: (v) => setState(() => _kondisi = v),
              onFilter: _terapkanFilter,
              onReset: _resetFilter,
            ),
            const SizedBox(height: 16),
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
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Daftar Barang',
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w600),
                        ),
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
                  if (memuat)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (error != null && _repo.semua.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          vertical: 32, horizontal: 16),
                      child: Center(
                        child: Column(
                          children: [
                            const Icon(Icons.cloud_off_outlined,
                                size: 48, color: Color(0xFF94A3B8)),
                            const SizedBox(height: 8),
                            Text(
                              error,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: warnaAbu),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: _repo.fetch,
                              child: const Text('Coba lagi'),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (hasil.isEmpty)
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
                    SingleChildScrollView(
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
