class Kategori {
  final int? id;
  final String nama;
  final String deskripsi;
  final String? createdAt;

  Kategori({
    this.id,
    required this.nama,
    required this.deskripsi,
    this.createdAt,
  });

  factory Kategori.fromJson(Map<String, dynamic> json) {
    return Kategori(
      id: (json['id'] as num?)?.toInt(),
      nama: json['nama_kategori'] as String? ?? '',
      deskripsi: json['deskripsi'] as String? ?? '',
      createdAt: json['created_at'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'nama_kategori': nama,
        'deskripsi': deskripsi,
      };
}
