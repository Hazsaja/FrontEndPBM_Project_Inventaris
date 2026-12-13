# API Inventaris Lab — simlab.db

Backend PHP untuk aplikasi Flutter Inventaris Lab. Sumber data utama adalah
**`api/data/simlab.db`** (SQLite), bukan MySQL lagi.

## 1. Teknologi

- PHP 8.x dengan ekstensi `pdo_sqlite`
- Database SQLite: `api/data/simlab.db`
- Format data: JSON

## 2. Menjalankan API

Dari root proyek (folder yang berisi `api/`):

```bash
php -S 127.0.0.1:8000 -t .
```

Alamat dasar API: `http://127.0.0.1:8000/api`

Cek koneksi:

```bash
curl http://127.0.0.1:8000/api/index.php
```

Lokasi database bisa diubah lewat environment variable `DB_PATH`:

```bash
DB_PATH=/path/ke/simlab.db php -S 127.0.0.1:8000 -t .
```

### Migrasi password plaintext

Jika ada database lama yang masih menyimpan password teks biasa, jalankan:

```bash
php api/migrate-passwords.php
# atau untuk file lain:
php api/migrate-passwords.php path/ke/simlab.db
```

Script mengganti password yang belum berupa hash dengan `password_hash()` dan
melewati password yang sudah bcrypt/argon2, sehingga aman dijalankan berulang.

## 3. Menghubungkan aplikasi Flutter

Base URL default aplikasi: `http://localhost:8000/api`.

Override saat menjalankan aplikasi:

```bash
# Windows / web / iOS simulator
flutter run --dart-define=API_BASE_URL=http://localhost:8000/api

# Android emulator
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

## 4. Autentikasi

Login memeriksa password dengan `password_verify()` terhadap hash bcrypt di
tabel `users`. API mengembalikan token acak; yang disimpan di database hanya
hash SHA-256 token tersebut (tabel `tokens`). Kirim token pada request
berikutnya:

```
Authorization: Bearer <token>
```

Semua endpoint data (`auth.php` selain login, `users.php`, `barang.php`) menolak
request tanpa token yang valid dengan HTTP 401. `index.php` tetap publik
sebagai pengecekan koneksi.

| Method | URL | Fungsi |
|---|---|---|
| POST | `/api/auth.php?action=login` | Login, mengembalikan user + token |
| GET | `/api/auth.php?action=me` | Data user dari token |
| POST | `/api/auth.php?action=logout` | Hapus token aktif |
| POST | `/api/auth.php?action=update-profile` | Ubah profil sendiri |
| POST | `/api/auth.php?action=change-password` | Ubah password sendiri |

Contoh login:

```bash
curl -X POST http://127.0.0.1:8000/api/auth.php?action=login \
  -H 'Content-Type: application/json' \
  -d '{"email":"admin@simlab.com","password":"admin123"}'
```

Akun demo di database: `admin@simlab.com`, `laboran@simlab.com`,
`mahasiswa@simlab.com`. Password awal akun demo sudah di-hash bcrypt.

## 5. Data user (khusus admin)

| Method | URL | Fungsi |
|---|---|---|
| GET | `/api/users.php` | Daftar user (filter `role`, `q`) |
| POST | `/api/users.php` | Tambah user |
| PUT | `/api/users.php?id=1` | Ubah user |
| PATCH | `/api/users.php?action=reset-password&id=1` | Reset password |
| DELETE | `/api/users.php?id=1` | Hapus user |

Role yang valid: `admin`, `laboran`, `mahasiswa`. Di Flutter, role `laboran`
dipetakan ke enum `aslab` dengan label "Laboran (Asisten Lab)".

Aturan tambahan:

- Hanya `admin` yang boleh mengakses `users.php`; role lain mendapat HTTP 403.
- Role **tidak dapat diubah** lewat edit. Jika body mengirim role berbeda,
  API membalas HTTP 422. Ini juga mencegah admin mengubah role dirinya sendiri.
- Mahasiswa wajib mengisi `kelas` dan `angkatan`. Untuk `admin`/`laboran`,
  kedua field selalu disimpan `NULL` (dikosongkan).
- Reset password oleh admin tidak memerlukan password lama.
- Ganti password sendiri selalu memerlukan password lama.

## 6. Data barang

Semua endpoint barang membutuhkan token login. Endpoint tetap memakai kontrak
JSON lama, tetapi tabelnya sudah dipetakan ke skema `simlab.db`:

| Field API | Kolom database |
|---|---|
| `kategori_id` | `items.id_kategori` |
| `lokasi_id` | `items.id_lokasi` |
| `keterangan` | `items.deskripsi` |
| `lab_id` | `items.id_lab` |

| Method | URL | Fungsi |
|---|---|---|
| GET | `/api/barang.php` | Daftar barang (filter `kategori_id`, `lokasi_id`, `lab_id`, `kondisi`, `q`) |
| GET | `/api/barang.php?id=1` | Detail + ketersediaan stok |
| POST | `/api/barang.php` | Tambah barang |
| PUT | `/api/barang.php?id=1` | Ubah barang |
| DELETE | `/api/barang.php?id=1` | Hapus barang |

Kondisi yang diterima: `baik`, `rusak ringan`, `rusak berat`. Nilai lama
`bagus` dan `rusak` masih diterima sebagai alias (juga pada filter `kondisi`).

### Gambar barang

Tabel `items` memiliki kolom `gambar`. POST/PUT menerima:

- `gambar`: nama file/URL lama yang dipertahankan (opsional).
- `gambar_data` + `gambar_nama`: gambar baru dalam base64 (opsional). File
  divalidasi maksimal 2 MB dan berformat PNG/JPG/WEBP, lalu disimpan ke
  `api/uploads/<timestamp>_<nama>`.

Respons menyertakan `gambar` dan `gambar_url`. Folder `api/uploads/` harus
dapat ditulis oleh server. MIME dicek dengan `fileinfo` bila tersedia.

### Master lokasi & laboratorium

| Method | URL | Fungsi |
|---|---|---|
| GET | `/api/lokasi.php` | Daftar lokasi dari tabel `locations` |
| GET | `/api/lab.php` | Daftar laboratorium dari tabel `laboratorium` |

Keduanya memerlukan token. Form Barang Flutter memakai endpoint ini agar
`lokasi_id`/`lab_id` yang dikirim ke `barang.php` benar-benar sesuai dengan
database pusat (ID di tabel `lokasi` SQLite lokal berbeda).

### Master kategori

| Method | URL | Fungsi |
|---|---|---|
| GET | `/api/kategori.php` | Daftar kategori dari tabel `categories` |
| GET | `/api/kategori.php?id=1` | Detail kategori |
| POST | `/api/kategori.php` | Tambah kategori (admin/laboran) |
| PUT | `/api/kategori.php?id=1` | Ubah kategori (admin/laboran) |
| DELETE | `/api/kategori.php?id=1` | Hapus kategori (admin/laboran) |

Endpoint ini menggantikan category-api terpisah. Semua user login boleh
membaca; hanya `admin`/`laboran` yang boleh mengubah. Body POST/PUT:
`nama_kategori` (wajib, unik) dan `deskripsi` (opsional). Kategori yang masih
dipakai barang tidak bisa dihapus (HTTP 409).

Perhitungan ketersediaan memakai tabel `peminjaman`:

- `dipesan`: status `pending`
- `dipinjam`: status `disetujui`
- `selesai`: status `dikembalikan`
- `tersedia`: `stok - dipesan - dipinjam`

## 7. Peminjaman & pengembalian

Semua endpoint membutuhkan token. Mahasiswa hanya dapat melihat/mengubah data
miliknya; `admin` dan `laboran` dapat melihat semua data dan memvalidasi.

| Method | URL | Fungsi |
|---|---|---|
| GET | `/api/peminjaman.php?action=list` | Daftar peminjaman |
| GET | `/api/peminjaman.php?action=detail&id=1` | Detail peminjaman |
| POST | `/api/peminjaman.php?action=create` | Ajukan peminjaman |
| POST | `/api/peminjaman.php?action=cancel&id=1` | Batalkan permintaan (status `pending`) |
| POST | `/api/peminjaman.php?action=approve&id=1` | Setujui peminjaman (admin/laboran) |
| POST | `/api/peminjaman.php?action=reject&id=1` | Tolak peminjaman (admin/laboran) |
| POST | `/api/peminjaman.php?action=request_return&id=1` | Ajukan pengembalian (pemilik) |
| POST | `/api/peminjaman.php?action=approve_return&id=1` | Selesaikan pengembalian (admin/laboran) |
| POST | `/api/peminjaman.php?action=reject_return&id=1` | Tolak pengembalian (admin/laboran) |
| GET | `/api/peminjaman.php?action=activity` | Log aktivitas peminjaman/pengembalian (admin/laboran) |

Body `create`: `item_id`, `jumlah`, `keperluan`, `tanggal_pinjam`,
`tanggal_kembali` (format `YYYY-MM-DD`). `approve`, `reject`, `approve_return`,
dan `reject_return` menerima `catatan` opsional.

Status di database dipetakan ke status aplikasi:

| Database | Flutter |
|---|---|
| `pending` | `menunggu` |
| `disetujui` | `dipinjam` |
| `disetujui` + `pengembalian.status = menunggu` | `menungguKembali` |
| `dikembalikan` | `selesai` |
| `ditolak` | `ditolak` |

Stok tersedia dihitung dari `items.stok - SUM(jumlah)` untuk peminjaman
berstatus `pending` atau `disetujui`.

## 8. Aturan bisnis

- Email dan NPM/NIDN unik (HTTP 409).
- User yang masih punya riwayat peminjaman tidak bisa dihapus.
- Admin tidak bisa menghapus akunnya sendiri.
- Reset password mencabut semua token user tersebut.
- Ganti password mencabut token user di perangkat lain.
- Semua query memakai prepared statement PDO.
- Password tidak pernah dikembalikan di respons API.
