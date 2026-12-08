import 'package:flutter/material.dart';
// === [TAMBAHAN] Import relatif komponen navbar & sidebar ===
import '../data/lokasi_repository.dart';
import '../model/lokasi_model.dart';
import '../sidennavbar/customAppBar.dart';
import '../sidennavbar/sidebar.dart';
import 'barang.dart' show dataBarang;

// === [HAPUS] Fungsi main() & MaterialApp duplikat dibuang dari file ini ===

class LocationLab extends StatefulWidget {
  const LocationLab({super.key});

  @override
  State<LocationLab> createState() => _LocationLabState();
}

class _LocationLabState extends State<LocationLab> {
  final LokasiRepository _repository = LokasiRepository.instance;

  List<LocationModel> _locations = [];
  bool _loading = true;
  String? _error;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _loadLocations();
  }

  /// Ambil data dari SQLite lalu hitung jumlah barang per lokasi dari daftar
  /// barang yang sedang dipakai aplikasi.
  Future<void> _loadLocations() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final list = await _repository.getAll();
      for (final lokasi in list) {
        lokasi.jumlahBarang = dataBarang
            .where((barang) => barang.lokasi == lokasi.namaLokasi)
            .length;
      }
      if (!mounted) return;
      setState(() {
        _locations = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  List<LocationModel> get _filteredLocations {
    if (_searchQuery.isEmpty) return _locations;
    return _locations.where((loc) {
      final nameMatch = loc.namaLokasi.toLowerCase().contains(
        _searchQuery.toLowerCase(),
      );
      final descMatch = loc.keterangan.toLowerCase().contains(
        _searchQuery.toLowerCase(),
      );
      return nameMatch || descMatch;
    }).toList();
  }

  /// Mengembalikan pesan error, atau `null` jika berhasil.
  Future<String?> _addLocation(String nama, String keterangan) async {
    try {
      await _repository.tambah(nama: nama, keterangan: keterangan);
      await _loadLocations();
      if (!mounted) return null;
      _showSnackBar('Lokasi "${nama.trim()}" berhasil ditambahkan!', Colors.green);
      return null;
    } on LokasiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Gagal menambahkan lokasi: $e';
    }
  }

  /// Mengembalikan pesan error, atau `null` jika berhasil.
  Future<String?> _updateLocation(
    LocationModel location,
    String nama,
    String keterangan,
  ) async {
    final namaLama = location.namaLokasi;
    final namaBaru = nama.trim();
    try {
      await _repository.ubah(
        id: location.id,
        nama: namaBaru,
        keterangan: keterangan,
      );

      // Setara ON UPDATE CASCADE: ikut perbarui referensi di modul Barang.
      if (namaBaru != namaLama) {
        for (final barang in dataBarang) {
          if (barang.lokasi == namaLama) {
            barang.lokasi = namaBaru;
          }
        }
      }

      await _loadLocations();
      if (!mounted) return null;
      _showSnackBar('Data lokasi berhasil diperbarui!', Colors.blue);
      return null;
    } on LokasiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Gagal memperbarui lokasi: $e';
    }
  }

  /// Mengembalikan pesan error, atau `null` jika berhasil.
  Future<String?> _deleteLocation(LocationModel location) async {
    try {
      await _repository.hapus(location.id);
      await _loadLocations();
      if (!mounted) return null;
      _showSnackBar(
        'Lokasi "${location.namaLokasi}" telah dihapus',
        Colors.red,
      );
      return null;
    } on LokasiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Gagal menghapus lokasi: $e';
    }
  }

  void _showSnackBar(String message, Color backgroundColor) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(color: Colors.white, fontFamily: 'Poppins'),
        ),
        backgroundColor: backgroundColor,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  Widget _dialogError(String? message) {
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Text(
        message,
        style: const TextStyle(
          color: Color(0xFFDC2626),
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  void _openTambahDialog() {
    final namaController = TextEditingController();
    final ketController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool menyimpan = false;
    String? error;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          Future<void> simpan() async {
            if (!formKey.currentState!.validate()) return;
            setDialogState(() {
              menyimpan = true;
              error = null;
            });

            final hasil = await _addLocation(
              namaController.text.trim(),
              ketController.text.trim(),
            );
            if (!ctx.mounted) return;
            if (hasil == null) {
              Navigator.pop(ctx);
              return;
            }
            setDialogState(() {
              menyimpan = false;
              error = hasil;
            });
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text(
              'Tambah Lokasi',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
            content: SizedBox(
              width: 450,
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Nama Lokasi',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: namaController,
                      maxLength: 100,
                      enabled: !menyimpan,
                      validator: (val) => (val == null || val.trim().isEmpty)
                          ? 'Nama lokasi wajib diisi'
                          : null,
                      decoration: InputDecoration(
                        hintText: 'Contoh: Rak A1 - Alat Kimia',
                        counterText: '',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Keterangan',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: ketController,
                      maxLines: 3,
                      maxLength: 500,
                      enabled: !menyimpan,
                      decoration: InputDecoration(
                        hintText: 'Deskripsi singkat lokasi penyimpanan...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                    ),
                    _dialogError(error),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed:
                    menyimpan ? null : () => Navigator.pop(ctx),
                child: const Text(
                  'Batal',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3B82F6),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: menyimpan ? null : simpan,
                child: menyimpan
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Simpan',
                        style: TextStyle(color: Colors.white),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openEditDialog(LocationModel location) {
    final namaController = TextEditingController(text: location.namaLokasi);
    final ketController = TextEditingController(text: location.keterangan);
    final formKey = GlobalKey<FormState>();
    bool menyimpan = false;
    String? error;

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          Future<void> simpan() async {
            if (!formKey.currentState!.validate()) return;
            setDialogState(() {
              menyimpan = true;
              error = null;
            });

            final hasil = await _updateLocation(
              location,
              namaController.text.trim(),
              ketController.text.trim(),
            );
            if (!ctx.mounted) return;
            if (hasil == null) {
              Navigator.pop(ctx);
              return;
            }
            setDialogState(() {
              menyimpan = false;
              error = hasil;
            });
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: const Text(
              'Edit Lokasi',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
            content: SizedBox(
              width: 450,
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Nama Lokasi',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: namaController,
                      maxLength: 100,
                      enabled: !menyimpan,
                      validator: (val) => (val == null || val.trim().isEmpty)
                          ? 'Nama lokasi tidak boleh kosong'
                          : null,
                      decoration: InputDecoration(
                        counterText: '',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Keterangan',
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: ketController,
                      maxLines: 3,
                      maxLength: 500,
                      enabled: !menyimpan,
                      decoration: InputDecoration(
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                    ),
                    _dialogError(error),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed:
                    menyimpan ? null : () => Navigator.pop(ctx),
                child: const Text(
                  'Batal',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF16A34A),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: menyimpan ? null : simpan,
                child: menyimpan
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Update',
                        style: TextStyle(color: Colors.white),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _openHapusDialog(LocationModel location) {
    // Cegah penghapusan lokasi yang masih punya barang, sama seperti foreign
    // key di database.
    if (location.jumlahBarang > 0) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text(
            'Lokasi Masih Digunakan',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFFDC2626),
            ),
          ),
          content: Text(
            'Lokasi "${location.namaLokasi}" masih menyimpan '
            '${location.jumlahBarang} barang. Pindahkan atau hapus barang '
            'tersebut terlebih dahulu sebelum menghapus lokasi ini.',
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E3A8A),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'Mengerti',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
      );
      return;
    }

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text(
          'Hapus Lokasi',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Color(0xFFDC2626),
          ),
        ),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RichText(
                text: TextSpan(
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 14,
                    fontFamily: 'Poppins',
                  ),
                  children: [
                    const TextSpan(
                      text: 'Apakah Anda yakin ingin menghapus lokasi ',
                    ),
                    TextSpan(
                      text: location.namaLokasi,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const TextSpan(text: '?'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Data yang dihapus tidak dapat dikembalikan.',
                style: TextStyle(
                  color: Color(0xFFDC2626),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final error = await _deleteLocation(location);
              if (error != null && mounted) {
                _showSnackBar(error, Colors.red);
              }
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // === [PERUBAHAN] Menggunakan CustomAppBar dan MyDrawer bawaan proyek ===
      appBar: const CustomAppBar(),
      drawer: const MyDrawer(currentroute: 'lokasi.dart'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPageTitleSection(),
            const SizedBox(height: 20),
            if (_loading)
              _buildLoadingState()
            else if (_error != null)
              _buildErrorState()
            else ...[
              _buildSearchBar(),
              const SizedBox(height: 24),
              _buildLocationGrid(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 60),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: const Column(
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text(
            'Memuat data lokasi...',
            style: TextStyle(color: Color(0xFF64748B)),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          const Icon(
            Icons.error_outline,
            size: 52,
            color: Color(0xFFDC2626),
          ),
          const SizedBox(height: 12),
          const Text(
            'Gagal memuat data lokasi',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 16,
              color: Color(0xFF475569),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _error ?? '-',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadLocations,
            icon: const Icon(Icons.refresh),
            label: const Text('Coba lagi'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E3A8A),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPageTitleSection() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isSmall = constraints.maxWidth < 600;
        return Flex(
          direction: isSmall ? Axis.vertical : Axis.horizontal,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: isSmall
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Lokasi Penyimpanan',
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Kelola lokasi penyimpanan barang laboratorium (${_filteredLocations.length} lokasi)',
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 14,
                  ),
                ),
              ],
            ),
            if (isSmall) const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _openTambahDialog,
              icon: const Icon(Icons.add, color: Colors.white, size: 20),
              label: const Text(
                'Tambah Lokasi',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E3A8A),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: TextField(
        onChanged: (val) {
          setState(() {
            _searchQuery = val;
          });
        },
        decoration: const InputDecoration(
          hintText: 'Cari nama lokasi atau keterangan...',
          prefixIcon: Icon(Icons.search, color: Color(0xFF94A3B8)),
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }

  Widget _buildLocationGrid() {
    if (_filteredLocations.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: const [
            Icon(
              Icons.location_off_outlined,
              size: 60,
              color: Color(0xFF94A3B8),
            ),
            SizedBox(height: 12),
            Text(
              'Tidak ada lokasi ditemukan',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 16,
                color: Color(0xFF475569),
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Coba kata kunci lain atau tambah lokasi baru.',
              style: TextStyle(color: Color(0xFF94A3B8)),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        int crossAxisCount = 1;
        if (constraints.maxWidth >= 1100) {
          crossAxisCount = 3;
        } else if (constraints.maxWidth >= 650) {
          crossAxisCount = 2;
        }

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 18,
            mainAxisSpacing: 18,
            mainAxisExtent: 190,
          ),
          itemCount: _filteredLocations.length,
          itemBuilder: (context, index) {
            final loc = _filteredLocations[index];
            return _buildLocationCard(loc);
          },
        );
      },
    );
  }

  Widget _buildLocationCard(LocationModel location) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.location_on, color: Color(0xFF1E3A8A)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      location.namaLokasi,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: Color(0xFF1E293B),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      location.keterangan.isNotEmpty
                          ? location.keterangan
                          : 'Tidak ada keterangan',
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 12,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Spacer(),
          const Divider(color: Color(0xFFF1F5F9), height: 1),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${location.jumlahBarang} Barang',
                  style: const TextStyle(
                    color: Color(0xFF2563EB),
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.edit_outlined,
                      color: Color(0xFF16A34A),
                      size: 20,
                    ),
                    onPressed: () => _openEditDialog(location),
                    tooltip: 'Edit Lokasi',
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(6),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      color: Color(0xFFDC2626),
                      size: 20,
                    ),
                    onPressed: () => _openHapusDialog(location),
                    tooltip: 'Hapus Lokasi',
                    constraints: const BoxConstraints(),
                    padding: const EdgeInsets.all(6),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
