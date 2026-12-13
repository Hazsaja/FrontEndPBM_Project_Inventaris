# Backend Kategori Barang SIMLAB

Backend PHP native CRUD Kategori Barang memakai PDO SQLite dan database pusat
proyek di `simlab.db`. Path default dihitung dari root project; untuk pengujian
terisolasi, `CATEGORY_SQLITE_PATH` dapat menunjuk ke salinan database. API tidak
membuat database/tabel atau melakukan seed kategori.

## Struktur

```text
backend/category-api/
  config/database.php          # PDO SQLite ke database pusat + validasi schema
  public/
    index.php                  # router HTTP dan format JSON
    .htaccess                  # routing untuk Apache/mod_rewrite
  src/CategoryRepository.php   # prepared statements dan CRUD kategori
  storage/                     # Tidak digunakan sebagai database API
  tests/category_api_test.php  # uji integrasi HTTP
```

API memakai tabel pusat `categories` dengan kolom `id`, `nama`, `deskripsi`,
`created_at`. Repository memetakan kolom `nama` ke properti JSON
`nama_kategori` agar kontrak Flutter tetap kompatibel. Tabel `items` memakai
`id_kategori` sebagai relasi ke kategori. Foreign keys SQLite diaktifkan dan
diverifikasi pada setiap koneksi API. Penghapusan kategori yang masih dipakai
`items` ditolak; perlindungan dilakukan eksplisit karena FK pusat menggunakan
`ON DELETE SET NULL`.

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

CRUD Data Barang Flutter belum disesuaikan oleh perubahan backend kategori ini.

API kategori belum memiliki autentikasi/otorisasi karena login secara eksplisit
di luar cakupan. Jangan deploy API mutasi ini ke jaringan publik tanpa
perlindungan yang disepakati.

## Pengujian

Jalankan:

```powershell
php tests/category_api_test.php
```

Script menyalin `simlab.db` ke database sementara, menjalankan CRUD dan uji
perlindungan hapus pada salinan tersebut, lalu menghapus file salinan. Database
pusat asli hanya diperiksa hash-nya dan tidak ditulis oleh tes.
