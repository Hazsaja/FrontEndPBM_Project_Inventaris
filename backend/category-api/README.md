# Backend Kategori Barang SIMLAB

Backend PHP native khusus CRUD Kategori Barang. Backend memakai PDO SQLite;
file database persisten dibuat di `storage/categories.sqlite` saat API pertama
kali dijalankan. Atur `CATEGORY_SQLITE_PATH` untuk lokasi lain. Database lokal
Flutter `inventaris_lab.db` tidak dipakai atau diubah oleh API ini.

## Struktur

```text
backend/category-api/
  config/database.php          # PDO SQLite, tabel kategori, seed awal
  public/
    index.php                  # router HTTP dan format JSON
    .htaccess                  # routing untuk Apache/mod_rewrite
  src/CategoryRepository.php   # prepared statements dan CRUD kategori
  storage/                     # SQLite runtime (diabaikan Git)
  tests/category_api_test.php  # uji integrasi HTTP
```

Tabel `kategori` mempertahankan kolom project: `id`, `nama_kategori`,
`deskripsi`, `created_at`. Tidak dibuat tabel barang atau modul aplikasi lain.
Lima kategori seed berasal dari data awal yang sudah ada di `AppDatabase` dan
dump proyek. Seed hanya dijalankan ketika tabel dibuat pertama kali, sehingga
API tidak menimpa perubahan pengguna dan kategori awal yang kemudian dihapus
tidak dibuat ulang pada request berikutnya.

## Menjalankan lokal

Diperlukan PHP 8.0+ dengan ekstensi `pdo_sqlite` dan `mbstring`.

Pastikan Apache XAMPP berjalan. Default Flutter menggunakan base URL:
`http://localhost/FrontEndPBM_Project_Inventaris/backend/category-api/public`.
Android emulator perlu diarahkan ke host komputer:

```powershell
flutter run --dart-define=CATEGORY_API_BASE_URL=http://10.0.2.2/FrontEndPBM_Project_Inventaris/backend/category-api/public
```

Perangkat Android fisik harus memakai alamat IP LAN komputer server dan berada
di jaringan yang dapat menjangkaunya. HTTP tanpa TLS hanya untuk pengembangan
lokal. Untuk deployment gunakan HTTPS, firewall yang sesuai, dan jangan
membuka server development PHP ke internet. Router PHP menghapus prefix
direktori script dari `REQUEST_URI`, sehingga endpoint dapat dipasang di bawah
path subdirektori project tanpa Apache Alias.

## Endpoint

Semua response sukses memakai `{"data": ...}`. Error memakai
`{"error":{"code":"...","message":"...","fields":{...}}}` bila ada detail
validasi.

| Method | Path | Hasil |
|---|---|---|
| GET | `/api/categories` | Daftar kategori |
| GET | `/api/categories/{id}` | Detail kategori |
| POST | `/api/categories` | Membuat kategori |
| PUT | `/api/categories/{id}` | Memperbarui kategori |
| DELETE | `/api/categories/{id}` | Menghapus kategori yang tidak digunakan |
| GET | `/health` | Health check |

Contoh body POST/PUT:

```json
{"nama_kategori":"Sensor","deskripsi":"Sensor laboratorium"}
```

Nama wajib, maksimal 100 karakter, dan unik tanpa membedakan kapitalisasi.
Deskripsi boleh kosong/null. Duplikat mengembalikan HTTP 409; validasi
mengembalikan HTTP 422; kategori tak ditemukan HTTP 404.

## Integrasi Flutter dan batas cakupan

`lib/data/kategori_api_service.dart` menangani HTTP; model `Kategori` membawa
ID dan serialisasi JSON. Halaman kategori memuat ulang data server setelah
CRUD. Form barang mengambil pilihan kategori dari service yang sama dan
menyimpan `kategoriId` serta label kategori pada model barang. Kategori yang
terhapus/tidak cocok tidak dipilih otomatis saat mengedit barang lama.

CRUD Data Barang sendiri masih berupa data in-memory, sesuai batas tugas.
Karena backend ini sengaja tidak membuat/mengubah tabel barang, pemeriksaan
penggunaan kategori di server belum dapat mencakup barang dari perangkat lain.
Halaman mencegah penghapusan bila kategori sedang dipakai oleh daftar barang
lokal yang dimuat, tetapi itu bukan jaminan lintas perangkat. Perlindungan
lintas perangkat memerlukan integrasi barang persisten yang berada di luar
cakupan ini.

API kategori belum memiliki autentikasi/otorisasi karena login secara eksplisit
di luar cakupan. Jangan deploy API mutasi ini ke jaringan publik tanpa
perlindungan yang disepakati.

## Pengujian

Jalankan:

```powershell
php tests/category_api_test.php
```

Script menggunakan database SQLite sementara dan server PHP lokal; database
runtime utama tidak disentuh.
